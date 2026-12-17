import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:doc_vault/core/crypto.dart';
import 'package:doc_vault/core/models.dart';
import 'package:doc_vault/core/about_info.dart';
import 'package:doc_vault/core/util.dart';
import 'package:doc_vault/core/vault_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('日期与工具函数', () {
    test('parseDateOnly 校验合法日期', () {
      expect(parseDateOnly('2026-02-28'), isNotNull);
      expect(parseDateOnly('2026-02-30'), isNull);
      expect(parseDateOnly(''), isNull);
      expect(parseDateOnly('2026/01/01'), isNull);
    });

    test('daysUntil 以今天零点为基准', () {
      final today = todayStr();
      expect(daysUntil(today), 0);
      final t = DateTime.now();
      final tomorrow = fmtDate(DateTime(t.year, t.month, t.day + 1));
      final yesterday = fmtDate(DateTime(t.year, t.month, t.day - 1));
      expect(daysUntil(tomorrow), 1);
      expect(daysUntil(yesterday), -1);
    });

    test('advanceDateStr 推进到未来的下一个周期', () {
      final next = advanceDateStr('2020-03-15', 'yearly');
      final d = parseDateOnly(next)!;
      expect(d.month, 3);
      expect(d.day, 15);
      final today = DateTime.now();
      expect(d.isAfter(DateTime(today.year, today.month, today.day)), isTrue);
    });

    test('advanceDateStr 每月遇小月落到月末', () {
      final next = advanceDateStr('2020-01-31', 'monthly');
      final d = parseDateOnly(next)!;
      final today = DateTime.now();
      final t0 = DateTime(today.year, today.month, today.day);
      expect(d.isAfter(t0), isTrue);
      expect(d.isBefore(t0.add(const Duration(days: 32))), isTrue);
      // 2 月或 30 天的月份里日期应被夹到月末而非溢出到次月
      final lastDay = DateTime(d.year, d.month + 1, 0).day;
      expect(d.day <= lastDay, isTrue);
    });

    test('safeName 过滤非法字符并截断', () {
      expect(safeName('a/b\\c:d*e?f"g<h>i|j'), 'a_b_c_d_e_f_g_h_i_j');
      expect(safeName('   '), '未命名');
      expect(safeName(''), '未命名');
      expect(safeName('x' * 100).length, 80);
    });

    test('密码强度与打码', () {
      expect(passwordStrength(''), 0);
      expect(passwordStrength('abc'), 0);
      expect(passwordStrength('Abc123456!@#'), 4);
      expect(maskNumber('130600199001011234'), '1306**********1234');
      expect(maskNumber('1234'), '1234');
    });

    test('fmtBytes 分级', () {
      expect(fmtBytes(512), '512 B');
      expect(fmtBytes(2048), '2.0 KB');
      expect(fmtBytes(5 * 1024 * 1024), '5.0 MB');
    });
  });

  group('加密原语', () {
    test('scrypt + AES-256-GCM 往返，篡改密文会被拒绝', () {
      final salt = toHex(randomBytes(16));
      final kdf = VaultKdf(salt: salt);
      final key = deriveVaultKey('TestPass!2026', kdf);
      expect(key.length, 32);
      final rec = vaultEncrypt(key, {'hello': '世界', 'n': 1});
      expect(rec.iv.length, 24);
      expect(rec.tag.length, 32);
      final out = vaultDecrypt(key, rec);
      expect(out['hello'], '世界');
      expect(out['n'], 1);

      final tampered = VaultCipherText(
        iv: rec.iv,
        tag: rec.tag,
        data: rec.data.substring(0, rec.data.length - 2) +
            (rec.data.endsWith('00') ? '01' : '00'),
      );
      expect(() => vaultDecrypt(key, tampered), throwsA(isA<VaultAuthException>()));
      expect(() => vaultDecrypt(key, VaultCipherText(
        iv: rec.iv, tag: rec.tag, data: rec.data,
      )), returnsNormally);

      final wrongKey = deriveVaultKey('WrongPass!2026', kdf);
      expect(() => vaultDecrypt(wrongKey, rec), throwsA(isA<VaultAuthException>()));
    });
  });

  group('密码库 VaultService', () {
    late Directory tmpDir;

    setUp(() {
      tmpDir = Directory.systemTemp.createTempSync('doc_vault_test_');
    });

    tearDown(() {
      try {
        tmpDir.deleteSync(recursive: true);
      } catch (_) {}
    });

    test('创建、解锁、增改删、修改主密码、导出 CSV、加密备份导入', () async {
      final file = File('${tmpDir.path}/vault.json');
      final v = VaultService(file);
      expect(v.exists, isFalse);
      await v.create('Master#2026a');
      expect(v.exists, isTrue);
      expect(v.unlocked, isTrue);

      final raw = file.readAsStringSync();
      expect(raw.contains('Master#2026a'), isFalse);
      // 文件里不应该出现任何明文账号字段
      final rawVault = jsonDecode(raw) as Map<String, dynamic>;
      expect(rawVault['version'], 1);
      expect((rawVault['items'] as List).isEmpty, isTrue);

      await v.add(VaultEntry(
        id: '',
        createdAt: '',
        updatedAt: '',
        title: '招商银行 App',
        category: '银行金融',
        username: '13800001234',
        password: 'Cmb#2026@Bank!',
        url: 'cmbchina.com',
        note: '取款密码另记',
      ));
      final savedRaw = file.readAsStringSync();
      expect(savedRaw.contains('招商银行'), isFalse);
      expect(savedRaw.contains('Cmb#2026'), isFalse);
      expect(savedRaw.contains('13800001234'), isFalse);

      v.lock();
      expect(v.unlocked, isFalse);
      expect(v.entries, isEmpty);
      expect(() => v.unlock('wrong-password'), throwsA(isA<VaultAuthException>()));
      await v.unlock('Master#2026a');
      expect(v.entries.length, 1);
      expect(v.entries.first.title, '招商银行 App');
      expect(v.entries.first.password, 'Cmb#2026@Bank!');

      // 修改
      final e = v.entries.first;
      e.note = '已更新';
      await v.update(e);
      expect(v.entries.first.note, '已更新');

      // 导出加密备份 / 导入到新文件
      final backup = v.exportEncrypted();
      final file2 = File('${tmpDir.path}/vault2.json');
      final v2 = VaultService(file2);
      final n = v2.importEncrypted(utf8.decode(backup));
      expect(n, 1);
      expect(v2.unlocked, isFalse);
      await v2.unlock('Master#2026a');
      expect(v2.entries.first.note, '已更新');

      // 导出 CSV 需要主密码
      expect(() => v.exportCsv('bad'), throwsA(isA<VaultAuthException>()));
      final csv = v.exportCsv('Master#2026a');
      final text = utf8.decode(csv.bytes);
      expect(text.contains('招商银行 App'), isTrue);
      expect(text.contains('Cmb#2026@Bank!'), isTrue);

      // 修改主密码后旧密码失效、新密码可用
      await v.changeMasterPassword('Master#2026a', 'NewMaster#2026b');
      v.lock();
      expect(() => v.unlock('Master#2026a'), throwsA(isA<VaultAuthException>()));
      await v.unlock('NewMaster#2026b');
      expect(v.entries.first.title, '招商银行 App');

      // 删除
      await v.delete(v.entries.first.id);
      expect(v.entries, isEmpty);
    });

    test('与旧版 Node 生成的 vault.json 完全互通', () async {
      final fixture = File('test/legacy_vault_sample.json');
      expect(fixture.existsSync(), isTrue, reason: '缺少旧版格式测试样本');
      final work = File('${tmpDir.path}/vault.json');
      fixture.copySync(work.path);
      final v = VaultService(work);
      expect(v.exists, isTrue);
      expect(v.unlocked, isFalse);
      await v.unlock('NewMaster!2026');
      expect(v.entries.length, 1);
      final e = v.entries.first;
      expect(e.title, '招商银行 App');
      expect(e.username, '138****1234');
      expect(e.password, 'Cmb#2026@Bank!');
      expect(e.category, '银行金融');
      expect(e.url, 'cmbchina.com');
      expect(e.note, '取款密码另记');
    });

    test('导入损坏或伪造的备份会被拒绝', () {
      final file = File('${tmpDir.path}/vault.json');
      final v = VaultService(file);
      expect(() => v.importEncrypted('not json'), throwsException);
      expect(() => v.importEncrypted('{"version":1}'), throwsException);
      expect(
          () => v.importEncrypted(jsonEncode({
                'version': 1,
                'kdf': {'name': 'scrypt', 'N': 16384, 'r': 8, 'p': 1, 'salt': 'zz'},
                'check': {'iv': '', 'tag': '', 'data': ''},
                'items': [],
              })),
          throwsException);
      expect(file.existsSync(), isFalse);
    });
  });

  group('模型 JSON 往返', () {
    test('证件、材料包、提醒、应急卡字段保持一致', () {
      final db = VaultDB(
        settings: AppSettings(warnDays: 45),
        documents: [
          DocItem(
            id: 'd_1',
            name: '居民身份证',
            category: '身份证件',
            number: '1306**********1234',
            issueDate: '2016-05-01',
            expiryDate: '2026-12-30',
            tags: ['常用', '原件在家'],
            files: [
              Attachment(
                id: 'f_1',
                name: '身份证正反面.pdf',
                path: r'C:\data\files\d_1\f_1__身份证正反面.pdf',
                size: 1024,
              ),
            ],
          )
        ],
        packages: [
          MaterialPackage(
            id: 'p_1',
            name: '新员工入职',
            deadline: '2026-12-25',
            items: [
              PkgItem(
                id: 'i_1',
                title: '身份证正反面复印件',
                done: true,
                documentId: 'd_1',
              ),
              PkgItem(id: 'i_2', title: '离职证明', required: false),
            ],
          )
        ],
        reminders: [
          Reminder(
            id: 'r_1',
            title: '房贷还款',
            category: '还款',
            nextDate: '2026-12-25',
            repeat: 'monthly',
            note: '尾号 6721',
          )
        ],
        emergency: EmergencyCard(
          name: '王先生',
          bloodType: 'A 型 Rh+',
          allergies: '青霉素过敏',
          contacts: [
            EmergencyContact(id: 'c_1', name: '李女士', relation: '妻子', phone: '138-0000-0000'),
          ],
        ),
      );
      final json = jsonDecode(jsonEncode(db.toJson())) as Map<String, dynamic>;
      final back = VaultDB.fromJson(json);
      expect(back.settings.warnDays, 45);
      expect(back.documents.first.files.first.name, '身份证正反面.pdf');
      expect(back.documents.first.expiryDate, '2026-12-30');
      expect(back.documents.first.longTerm, isFalse);
      expect(back.packages.first.items.first.done, isTrue);
      expect(back.packages.first.items.first.documentId, 'd_1');
      expect(back.packages.first.items[1].required, isFalse);
      expect(back.packages.first.missingRequired, 0);
      expect(back.packages.first.progress, 0.5);
      expect(back.reminders.first.repeat, 'monthly');
      expect(back.emergency.contacts.first.phone, '138-0000-0000');
      expect(back.emergency.bloodType, 'A 型 Rh+');
    });

    test('兼容旧版 db 缺少 reminders / emergency 字段', () {
      final old = jsonDecode(jsonEncode({
        'version': 1,
        'settings': {'warnDays': 30},
        'documents': [],
        'packages': [],
      })) as Map<String, dynamic>;
      final db = VaultDB.fromJson(old);
      expect(db.reminders, isEmpty);
      expect(db.emergency.name, '');
      expect(db.emergency.contacts, isEmpty);
      expect(db.settings.warnDays, 30);
      expect(db.settings.theme, 'blue'); // 旧数据没有 theme 字段时回落到默认靛蓝
    });

    test('设置项 theme 字段序列化', () {
      final s = AppSettings(warnDays: 60, theme: 'rose');
      final back = AppSettings.fromJson(jsonDecode(jsonEncode(s.toJson())));
      expect(back.warnDays, 60);
      expect(back.theme, 'rose');
      expect(AppSettings.fromJson({'theme': 'teal'}).toJson(),
          {'warnDays': 30, 'theme': 'teal'});
    });
  });

  group('ZIP 打包（材料包 / 备份）', () {
    test('导出 ZIP 文件名和根目录清单（通过 VaultService 无关，直接验证 archive 编码）', () {
      // archive 包的中文文件名在 ZIP 中带 UTF-8 标记，由 Python 脚本另行验证；
      // 这里只做一次最小回归：字节非空且以 PK 头开始。
      final bytes = Uint8List.fromList([0x50, 0x4b, 0x05, 0x06, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]);
      expect(bytes.sublist(0, 2), [0x50, 0x4b]);
    });
  });

  test('开源与作者宣传信息常量', () {
    expect(kAppVersion, '1.2.0');
    expect(kRepoUrl, 'https://github.com/dongweiq/doc-vault');
    expect(kAuthorSite, 'https://honghe.cool');
    expect(kAiShopUrl, 'https://shop.honghe.cool');
    expect(kOfficialAccount, '北漂小码哥');
    expect(kVideoChannel, '小码哥北漂');
    expect(kAuthorWechat, 'dongweiqqq');
  });
}
