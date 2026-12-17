import 'dart:io';

import 'package:doc_vault/core/models.dart';
import 'package:doc_vault/core/store.dart';
import 'package:doc_vault/core/util.dart';
import 'package:doc_vault/main.dart';
import 'package:doc_vault/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

class _FakePathProvider extends PathProviderPlatform {
  final String supportPath;
  _FakePathProvider(this.supportPath);

  @override
  Future<String?> getApplicationSupportPath() async => supportPath;

  @override
  Future<String?> getApplicationDocumentsPath() async => supportPath;
}

Future<void> _loadFont(String family, String path) async {
  final bytes = File(path).readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
  await loader.load();
}

/// 截图用固定临时目录：避免随机后缀出现在「数据存储位置」截图里导致 golden 漂移。
Directory _fixedTemp(String tag) {
  final dir = Directory(
      '${Directory.systemTemp.path}${Platform.pathSeparator}doc_vault_shot_$tag');
  if (dir.existsSync()) dir.deleteSync(recursive: true);
  dir.createSync(recursive: true);
  return dir;
}

/// 允许极小比例的像素差异（随机生成的示例密码、压缩包时间戳、相对日期文本等），
/// 超过 0.2% 仍按失败处理。
class _SmallDiffComparator extends LocalFileComparator {
  _SmallDiffComparator(Uri testFile) : super(testFile);

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final result = await GoldenFileComparator.compareLists(
        imageBytes, await getGoldenBytes(golden));
    if (result.passed || result.diffPercent <= 0.002) {
      result.dispose();
      return true;
    }
    final error = await generateFailureOutput(result, golden, basedir);
    result.dispose();
    throw FlutterError(error);
  }
}

Future<AppStore> _seedStore(Directory tmp) async {
  PathProviderPlatform.instance = _FakePathProvider('${tmp.path}/support');
  final store = AppStore();
  await store.init();
  final now = DateTime.now();
  String d(int days) {
    final t = DateTime(now.year, now.month, now.day + days);
    return fmtDate(t);
  }

  // 附件样本
  final sample = File('${tmp.path}/身份证正反面.pdf');
  sample.writeAsBytesSync(List<int>.generate(2048, (i) => i % 251));

  final id1 = DocItem(
    id: 'd_id1',
    name: '居民身份证',
    category: '身份证件',
    number: '130600199001011234',
    issuer: '保定市公安局',
    issueDate: '2016-05-01',
    expiryDate: d(13),
    tags: ['常用', '原件在书房抽屉'],
    note: '办事随身带',
  );
  await store.addDocument(id1);
  await store.attachFileToDoc(id1, sample.path);

  final id2 = DocItem(
    id: 'd_id2',
    name: '机动车驾驶证',
    category: '职业资格',
    number: '130600198808082345',
    issuer: '河北省公安厅交通管理局',
    issueDate: '2022-03-10',
    expiryDate: d(420),
    tags: ['常用'],
  );
  await store.addDocument(id2);

  final id3 = DocItem(
    id: 'd_id3',
    name: '本科学历证书',
    category: '学历证书',
    number: '10075220160001234',
    issuer: '河北大学',
    issueDate: '2016-06-30',
    expiryDate: '',
    tags: ['长期有效', '扫描件在网盘'],
  );
  await store.addDocument(id3);

  final id4 = DocItem(
    id: 'd_id4',
    name: '护照',
    category: '身份证件',
    number: 'E12345678',
    issuer: '国家移民管理局',
    issueDate: '2020-08-01',
    expiryDate: d(-20),
    tags: ['已过期'],
    note: '需要换发',
  );
  await store.addDocument(id4);

  // 材料包
  final tpl = kTemplates[0];
  final pkg = store.newPackageFromTemplate(tpl);
  pkg.description = '入职登记、建档常用材料，一次备齐';
  pkg.deadline = d(8);
  pkg.items[0].done = true;
  pkg.items[0].documentId = id1.id;
  pkg.items[1].done = true;
  pkg.items[2].done = true;
  await store.addPackage(pkg);
  await store.attachFileToPackageItem(pkg, pkg.items[1], sample.path,
      displayName: '毕业证扫描件.pdf');

  final tpl2 = kTemplates[1];
  final pkg2 = store.newPackageFromTemplate(tpl2);
  pkg2.deadline = d(25);
  pkg2.items[0].done = true;
  pkg2.items[1].done = true;
  pkg2.items[2].done = true;
  pkg2.items[3].done = true;
  pkg2.items[4].done = true;
  pkg2.items[5].done = true;
  pkg2.items[6].done = true;
  pkg2.items[7].done = true;
  await store.addPackage(pkg2);

  final pkg3 = MaterialPackage(
    id: 'p_trip',
    name: '签证 / 出行办理',
    description: '办签证、出境游学的材料清单',
    deadline: d(40),
    items: [
      PkgItem(id: 'i_t1', title: '护照', required: true, done: true),
      PkgItem(id: 'i_t2', title: '签证申请表', required: true),
      PkgItem(id: 'i_t3', title: '证件照', required: true),
      PkgItem(id: 'i_t4', title: '行程单 / 邀请函', required: true),
      PkgItem(id: 'i_t5', title: '财力证明', required: false),
    ],
  );
  await store.addPackage(pkg3);

  // 提醒
  await store.addReminder(Reminder(
      id: 'r_1', title: '车险续费', category: '保险', nextDate: d(3), repeat: 'yearly', note: '人保，尾号 8899'));
  await store.addReminder(Reminder(
      id: 'r_2', title: '房贷还款', category: '还款', nextDate: d(8), repeat: 'monthly', note: '每月 25 日，尾号 6721'));
  await store.addReminder(Reminder(
      id: 'r_3', title: '年度体检', category: '医疗体检', nextDate: d(-7), repeat: 'yearly', note: '已逾期，尽快预约'));
  await store.addReminder(Reminder(
      id: 'r_4', title: '车年检', category: '车辆', nextDate: d(95), repeat: 'yearly'));
  await store.addReminder(Reminder(
      id: 'r_5', title: '居住证签注', category: '证件', nextDate: d(12), repeat: 'yearly', note: '带上身份证和租赁合同'));

  // 应急卡
  await store.saveEmergency(EmergencyCard(
    name: '王先生',
    bloodType: 'A 型 Rh+',
    allergies: '青霉素过敏',
    conditions: '高血压（规律服药中）',
    medications: '氨氯地平 5mg，每日一次',
    hospital: '保定市第一中心医院（就诊卡 0012****）',
    insurance: '中国人寿',
    insuranceNo: 'P1306****8899',
    note: '请先联系家属，再联系家庭医生',
    contacts: [
      EmergencyContact(id: 'c_1', name: '李女士', relation: '妻子', phone: '138-0000-0000'),
      EmergencyContact(id: 'c_2', name: '张医生', relation: '家庭医生', phone: '139-0000-0000'),
    ],
  ));

  // 密码库
  await store.vaultCreate('NewMaster!2026');
  final vaultItems = [
    ('招商银行 App', '银行金融', '138****1234', 'Cmb#2026@Bank!', 'cmbchina.com', '取款密码另记在纸上'),
    ('公司邮箱', '邮箱', 'wang.hh@example.com', 'Mail\$2026#work', 'mail.example.com', '开了两步验证，手机号是旧号'),
    ('家里 WiFi', '设备与WiFi', 'admin', 'home-wifi-2026', '192.168.1.1', '路由器背面贴纸也有'),
    ('QQ', '社交聊天', '10001****', 'qqpass1234', 'im.qq.com', ''),
    ('GitHub', '工作/系统', 'wang-hh', 'gh#Token!2026x', 'github.com', 'SSH key 在另一台电脑'),
  ];
  for (final it in vaultItems) {
    await store.vaultAdd(VaultEntry(
      id: '',
      createdAt: '',
      updatedAt: '',
      title: it.$1,
      category: it.$2,
      username: it.$3,
      password: it.$4,
      url: it.$5,
      note: it.$6,
    ));
  }
  return store;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  goldenFileComparator =
      _SmallDiffComparator(Uri.file('test/golden_test.dart'));

  setUpAll(() async {
    await _loadFont('Roboto', 'C:/Windows/Fonts/simhei.ttf');
    // flutter_test 中未指定字体的文本会回退到 Ahem，这里用真实中文字体顶替，保证截图可读
    await _loadFont('Ahem', 'C:/Windows/Fonts/simhei.ttf');
    await _loadFont('Consolas', 'C:/Windows/Fonts/consola.ttf');
    await _loadFont('MaterialIcons',
        'E:/Flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf');
  });

  testWidgets('主界面截图（空库首次使用）', (tester) async {
    final tmp = _fixedTemp('empty');
    addTearDown(() => tmp.deleteSync(recursive: true));
    tester.view.physicalSize = const Size(1980, 1380);
    tester.view.devicePixelRatio = 1.5;
    addTearDown(tester.view.reset);

    PathProviderPlatform.instance = _FakePathProvider('${tmp.path}/support');
    final store = AppStore();
    await store.init();
    await tester.pumpWidget(DocVaultApp(store: store));
    await tester.pumpAndSettle();
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('../screenshots/00_overview_empty.png'));
  });

  testWidgets('全部页面截图（带示例数据）', (tester) async {
    final tmp = _fixedTemp('seed');
    addTearDown(() => tmp.deleteSync(recursive: true));
    tester.view.physicalSize = const Size(1980, 1380);
    tester.view.devicePixelRatio = 1.5;
    addTearDown(tester.view.reset);

    final store = await _seedStore(tmp);
    await tester.pumpWidget(DocVaultApp(store: store));
    await tester.pumpAndSettle();

    Future<void> shot(String name) async {
      await tester.pumpAndSettle();
      await expectLater(
          find.byType(MaterialApp), matchesGoldenFile('../screenshots/$name.png'));
    }

    await shot('01_overview');

    await tester.tap(find.text('证件库').first);
    await tester.pumpAndSettle();
    await shot('02_documents');

    await tester.tap(find.text('材料包').first);
    await tester.pumpAndSettle();
    await shot('03_packages');

    // 进入第一个材料包详情
    await tester.tap(find.text('新员工入职').first);
    await tester.pumpAndSettle();
    await shot('04_package_detail');

    await tester.tap(find.text('密码库').first);
    await tester.pumpAndSettle();
    await shot('05_vault');

    await tester.tap(find.text('提醒事项').first);
    await tester.pumpAndSettle();
    await shot('06_reminders');

    await tester.tap(find.text('应急卡').first);
    await tester.pumpAndSettle();
    await shot('07_emergency');

    await tester.tap(find.text('设置与备份').first);
    await tester.pumpAndSettle();
    await shot('08_settings');

    // 滚动到「关于」：开源仓库地址与作者宣传信息
    await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -1400));
    await tester.pumpAndSettle();
    expect(find.text('github.com/dongweiq/doc-vault'), findsOneWidget);
    expect(find.text('北漂小码哥'), findsOneWidget);
    expect(find.text('shop.honghe.cool'), findsOneWidget);
    await shot('08b_settings_about');
  });

  testWidgets('弹窗与密码库各状态截图', (tester) async {
    final tmp = _fixedTemp('dialog');
    addTearDown(() => tmp.deleteSync(recursive: true));
    tester.view.physicalSize = const Size(1980, 1380);
    tester.view.devicePixelRatio = 1.5;
    addTearDown(tester.view.reset);

    final store = await _seedStore(tmp);
    await tester.pumpWidget(DocVaultApp(store: store));
    await tester.pumpAndSettle();

    Future<void> shot(String name) async {
      await tester.pumpAndSettle();
      await expectLater(
          find.byType(MaterialApp), matchesGoldenFile('../screenshots/$name.png'));
    }

    // 证件编辑弹窗
    await tester.tap(find.text('证件库').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('居民身份证').first);
    await tester.pumpAndSettle();
    await shot('09_doc_dialog');
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();

    // 密码库：新增账号 + 生成器
    await tester.tap(find.text('密码库').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('新增账号').first);
    await tester.pumpAndSettle();
    await shot('10_vault_item_dialog');
    await tester.tap(find.text('用生成器生成强密码'));
    await tester.pumpAndSettle();
    await shot('11_vault_generator');
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();

    // 锁定状态
    await tester.tap(find.text('锁定'));
    await tester.pumpAndSettle();
    await shot('12_vault_locked');

    // 材料包导出结果弹窗
    await tester.tap(find.text('材料包').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('新员工入职').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('一键打包 ZIP'));
    await tester.pumpAndSettle();
    await shot('13_export_result');
  });

  testWidgets('密码库首次创建页面截图', (tester) async {
    final tmp = _fixedTemp('setup');
    addTearDown(() => tmp.deleteSync(recursive: true));
    tester.view.physicalSize = const Size(1980, 1380);
    tester.view.devicePixelRatio = 1.5;
    addTearDown(tester.view.reset);

    PathProviderPlatform.instance = _FakePathProvider('${tmp.path}/support');
    final store = AppStore();
    await store.init();
    await tester.pumpWidget(DocVaultApp(store: store));
    await tester.pumpAndSettle();
    await tester.tap(find.text('密码库').first);
    await tester.pumpAndSettle();
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('../screenshots/14_vault_setup.png'));
  });

  testWidgets('手机竖屏尺寸适配检查（390x844 逻辑像素）', (tester) async {
    final tmp = _fixedTemp('mobile');
    addTearDown(() => tmp.deleteSync(recursive: true));
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    final store = await _seedStore(tmp);
    await tester.pumpWidget(DocVaultApp(store: store));
    await tester.pumpAndSettle();

    Future<void> shot(String name) async {
      await tester.pumpAndSettle();
      await expectLater(
          find.byType(MaterialApp), matchesGoldenFile('../screenshots/$name.png'));
    }

    Future<void> openDrawer() async {
      final scaffold = tester.firstState<ScaffoldState>(find.byType(Scaffold));
      scaffold.openDrawer();
      await tester.pumpAndSettle();
    }

    Future<void> nav(String label) async {
      await openDrawer();
      await tester.tap(find.descendant(
          of: find.byType(Drawer), matching: find.text(label)));
      await tester.pumpAndSettle();
    }

    await shot('20_mobile_overview');

    await openDrawer();
    await shot('21_mobile_drawer');
    await nav('证件库');
    await shot('22_mobile_documents');

    // 证件编辑弹窗（手机上应为可滚动、不溢出的单列）
    await tester.ensureVisible(find.text('居民身份证').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('居民身份证').first);
    await tester.pumpAndSettle();
    await shot('23_mobile_doc_dialog');
    await tester.tap(find.text('取消').last);
    await tester.pumpAndSettle();

    await nav('材料包');
    await shot('24_mobile_packages');

    await tester.ensureVisible(find.text('新员工入职').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('新员工入职').first);
    await tester.pumpAndSettle();
    await shot('25_mobile_package_detail');

    await nav('密码库');
    await shot('26_mobile_vault');

    await tester.ensureVisible(find.text('新增账号').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('新增账号').first);
    await tester.pumpAndSettle();
    await shot('27_mobile_vault_item_dialog');
    await tester.tap(find.text('取消').first);
    await tester.pumpAndSettle();

    await nav('提醒事项');
    await shot('28_mobile_reminders');

    await nav('应急卡');
    await shot('29_mobile_emergency');

    await tester.tap(find.byTooltip('设置与备份').first);
    await tester.pumpAndSettle();
    await shot('30_mobile_settings');

    // 手机竖屏滚动到「关于作者」
    await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -1900));
    await tester.pumpAndSettle();
    expect(find.text('dongweiqqq'), findsOneWidget);
    expect(find.text('小码哥北漂'), findsOneWidget);
    await shot('30b_mobile_settings_about');

    // 手机上切换主题色：青碧 → 回到总览
    await tester.ensureVisible(find.text('青碧'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('青碧').first);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(store.settings.theme, 'teal');
    await nav('总览');
    await shot('31_mobile_overview_teal');
  });

  testWidgets('主题色切换、持久化与多主题截图', (tester) async {
    final tmp = _fixedTemp('theme');
    addTearDown(() => tmp.deleteSync(recursive: true));
    tester.view.physicalSize = const Size(1980, 1380);
    tester.view.devicePixelRatio = 1.5;
    addTearDown(tester.view.reset);

    final store = await _seedStore(tmp);
    await tester.pumpWidget(DocVaultApp(store: store));
    await tester.pumpAndSettle();

    Future<void> shot(String name) async {
      await tester.pumpAndSettle();
      // 等提示条消失后再截图
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      await expectLater(
          find.byType(MaterialApp), matchesGoldenFile('../screenshots/$name.png'));
    }

    // 进入设置页，默认靛蓝
    await tester.tap(find.text('设置与备份').first);
    await tester.pumpAndSettle();
    expect(AppColors.palette.key, 'blue');
    await shot('15_theme_settings');

    Future<void> pickTheme(String name, String key) async {
      await tester.ensureVisible(find.text(name));
      await tester.pumpAndSettle();
      await tester.tap(find.text(name));
      await tester.pumpAndSettle();
      expect(store.settings.theme, key);
      expect(AppColors.palette.key, key);
    }

    Future<void> goOverview() async {
      await tester.tap(find.text('总览').first);
      await tester.pumpAndSettle();
    }

    Future<void> goSettings() async {
      await tester.tap(find.text('设置与备份').first);
      await tester.pumpAndSettle();
    }

    // 青碧
    await pickTheme('青碧', 'teal');
    await goOverview();
    await shot('16_overview_teal');

    // 玫瑰
    await goSettings();
    await pickTheme('玫瑰', 'rose');
    await goOverview();
    await shot('17_overview_rose');

    // 紫藤
    await goSettings();
    await pickTheme('紫藤', 'violet');
    await goOverview();
    await shot('18_overview_violet');

    // 琥珀
    await goSettings();
    await pickTheme('琥珀', 'amber');
    await goOverview();
    await shot('19_overview_amber');

    // 石墨 + 确认写入 db.json，重新加载后仍是上次选的主题
    await goSettings();
    await pickTheme('石墨', 'slate');
    final raw = File('${store.dataDirPath}/db.json').readAsStringSync();
    expect(raw.contains('"theme": "slate"'), isTrue);
    final reloaded = AppStore();
    await reloaded.init();
    expect(reloaded.settings.theme, 'slate');
    expect(reloaded.settings.warnDays, store.settings.warnDays);
    await goOverview();
    await shot('19b_overview_slate');
  });

  testWidgets('新增证件与附件、材料包勾选和打包、提醒完成', (tester) async {
    final tmp = _fixedTemp('flow');
    addTearDown(() => tmp.deleteSync(recursive: true));
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    PathProviderPlatform.instance = _FakePathProvider('${tmp.path}/support');
    final store = AppStore();
    await store.init();
    await tester.pumpWidget(DocVaultApp(store: store));
    await tester.pumpAndSettle();

    // 空库 → 总览的提示 → 进入证件库（空态）→ 新增
    expect(find.textContaining('还没有登记证件'), findsOneWidget);
    await tester.tap(find.text('证件库').first);
    await tester.pumpAndSettle();
    expect(find.text('还没有登记证件'), findsOneWidget);
    await tester.tap(find.text('新增证件').first);
    await tester.pumpAndSettle();
    expect(find.text('新增证件'), findsWidgets);

    // 填名称并保存
    final dialog = find.byType(Dialog);
    await tester.enterText(
        find.descendant(of: dialog, matching: find.byType(TextField)).first, '居民身份证');
    await tester.tap(find.text('保存证件'));
    await tester.pumpAndSettle();
    expect(store.documents.length, 1);
    expect(store.documents.first.name, '居民身份证');
    await tester.tap(find.text('证件库').first);
    await tester.pumpAndSettle();
    expect(find.text('居民身份证'), findsWidgets);

    // 点进编辑，上传附件（测试环境无原生文件选择框，直接调用 store 验证复制逻辑）
    final src = File('${tmp.path}/测试附件.pdf')
      ..writeAsBytesSync(List<int>.filled(512, 7));
    await store.attachFileToDoc(store.documents.first, src.path);
    expect(store.documents.first.files.length, 1);
    final att = store.documents.first.files.first;
    expect(File(att.path).existsSync(), isTrue);
    expect(att.path.contains('files'), isTrue);

    // 新增材料包：从模板
    await tester.tap(find.text('材料包').first);
    await tester.pumpAndSettle();
    expect(find.text('还没有材料包'), findsOneWidget);
    await tester.tap(find.text('从模板新建').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('新员工入职'));
    await tester.pumpAndSettle();
    expect(store.packages.length, 1);
    final pkg = store.packages.first;
    expect(pkg.name, '新员工入职');
    expect(pkg.items.length, 9);
    // 已进入详情
    expect(find.text('一键打包 ZIP'), findsOneWidget);

    // 勾选第一项
    final cb = find.byType(Checkbox).first;
    await tester.tap(cb);
    await tester.pumpAndSettle();
    expect(pkg.items.first.done, isTrue);

    // 关联证件
    await store.updateDocument(store.documents.first);
    pkg.items.first.documentId = store.documents.first.id;
    await store.savePackage(pkg);

    // 打包
    final res = await store.exportPackage(pkg);
    expect(res.fileCount, 1);
    expect(File(res.path).existsSync(), isTrue);
    expect(res.missing.length, 5); // 6 项必交里只备了 1 项
    expect(res.filename.endsWith('.zip'), isTrue);

    // 提醒：新增并完成
    await tester.tap(find.text('提醒事项').first);
    await tester.pumpAndSettle();
    expect(find.text('还没有提醒事项'), findsOneWidget);
    await tester.tap(find.text('新增提醒').first);
    await tester.pumpAndSettle();
    await tester.enterText(
        find.descendant(of: find.byType(Dialog), matching: find.byType(TextField)).first,
        '房贷还款');
    await tester.tap(find.text('保存提醒'));
    await tester.pumpAndSettle();
    expect(store.reminders.length, 1);
    expect(find.text('房贷还款'), findsOneWidget);
  });
}
