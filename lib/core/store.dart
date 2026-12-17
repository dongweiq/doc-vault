import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'models.dart';
import 'util.dart';
import 'vault_service.dart';

class PkgTemplate {
  final String name;
  final String desc;
  final List<(String, bool)> items;
  const PkgTemplate(this.name, this.desc, this.items);
}

const List<PkgTemplate> kTemplates = [
  PkgTemplate('新员工入职', '入职登记、建档常用材料，一次备齐', [
    ('身份证正反面复印件', true),
    ('学历、学位证书', true),
    ('离职证明', true),
    ('一寸免冠照片（电子版）', true),
    ('银行卡复印件', true),
    ('入职体检报告', true),
    ('无犯罪记录证明', false),
    ('背调授权书', false),
    ('前公司工资流水', false),
  ]),
  PkgTemplate('项目入场（驻场）', '驻场 / 外包项目常见的入场报备材料', [
    ('身份证复印件', true),
    ('毕业证复印件', true),
    ('劳动合同', true),
    ('体检报告', true),
    ('无犯罪记录证明', true),
    ('一寸照片', true),
    ('银行卡复印件', true),
    ('保密协议', true),
    ('个人简历（最新版）', false),
  ]),
  PkgTemplate('体检 / 健康证办理', '预约体检或办理健康证时带上', [
    ('身份证', true),
    ('一寸照片', true),
    ('体检表 / 预约单', true),
    ('既往病历与检查报告', false),
    ('医保卡', false),
  ]),
  PkgTemplate('证件补办 / 换领', '身份证、居住证、驾驶证等到期换领', [
    ('原证件', true),
    ('户口本 / 居住证明', true),
    ('照片回执', true),
    ('申请表', true),
    ('换领原因证明', false),
  ]),
  PkgTemplate('签证 / 出行办理', '办签证、出境游学的材料清单', [
    ('护照', true),
    ('签证申请表', true),
    ('证件照', true),
    ('行程单 / 邀请函', true),
    ('财力证明', false),
    ('保险单', false),
    ('户口本复印件', false),
  ]),
];

class ExportResult {
  final String filename;
  final String path;
  final int fileCount;
  final int total;
  final List<String> missing;
  final int size;
  const ExportResult({
    required this.filename,
    required this.path,
    required this.fileCount,
    required this.total,
    required this.missing,
    required this.size,
  });
}

class BackupResult {
  final String filename;
  final String path;
  final int size;
  final int fileCount;
  const BackupResult(this.filename, this.path, this.size, this.fileCount);
}

class AppStore extends ChangeNotifier {
  Directory? _dataDir;
  String supportDir = '';
  String exeDir = '';
  bool loading = true;
  String? initError;
  String? actionError;
  VaultDB db = VaultDB();
  late VaultService vault;

  Directory get dataDir => _dataDir!;
  String get dataDirPath => _dataDir?.path ?? '';
  String get filesDir => p.join(dataDirPath, 'files');
  String get exportsDir => p.join(dataDirPath, 'exports');
  String get dbFilePath => p.join(dataDirPath, 'db.json');
  String get vaultFilePath => p.join(dataDirPath, 'vault.json');

  /// 绿色便携模式的数据目录：放在 exe 同级的 docvault-data 下。
  /// 不能命名为 data：Flutter Windows 产物本身用 exeDir\data 存放 flutter_assets、icudtl.dat 等。
  String get portableDir => p.join(exeDir, 'docvault-data');

  bool get isPortable =>
      Platform.isWindows &&
      exeDir.isNotEmpty &&
      p.equals(p.normalize(dataDirPath), p.normalize(portableDir));

  AppSettings get settings => db.settings;
  List<DocItem> get documents => db.documents;
  List<MaterialPackage> get packages => db.packages;
  List<Reminder> get reminders => db.reminders;
  EmergencyCard get emergency => db.emergency;

  /* ------------------------------ 初始化 ------------------------------ */

  Future<void> init() async {
    loading = true;
    initError = null;
    notifyListeners();
    try {
      final support = await getApplicationSupportDirectory();
      supportDir = support.path;
      if (Platform.isWindows) {
        exeDir = File(Platform.resolvedExecutable).parent.path;
      }

      String? chosen;
      if (Platform.isWindows && exeDir.isNotEmpty) {
        final portable = Directory(portableDir);
        if (portable.existsSync()) chosen = portable.path;
      }
      chosen ??= _readCustomDir();

      if (chosen != null && chosen.trim().isNotEmpty) {
        try {
          Directory(chosen).createSync(recursive: true);
        } catch (_) {
          chosen = null;
        }
      }
      chosen ??= p.join(support.path, 'data');

      _dataDir = Directory(chosen)..createSync(recursive: true);
      Directory(filesDir).createSync(recursive: true);
      Directory(exportsDir).createSync(recursive: true);

      _loadDb();
      vault = VaultService(File(vaultFilePath));
    } catch (e) {
      initError = '$e';
    }
    loading = false;
    notifyListeners();
  }

  String? _readCustomDir() {
    try {
      final cfg = File(p.join(supportDir, 'config.json'));
      if (!cfg.existsSync()) return null;
      final j = jsonDecode(cfg.readAsStringSync());
      if (j is Map && j['dataDir'] is String) {
        final s = (j['dataDir'] as String).trim();
        return s.isEmpty ? null : s;
      }
    } catch (_) {}
    return null;
  }

  Future<void> _writeCustomDir(String? dir) async {
    try {
      final cfg = File(p.join(supportDir, 'config.json'));
      cfg.parent.createSync(recursive: true);
      if (dir == null) {
        if (cfg.existsSync()) cfg.deleteSync();
      } else {
        cfg.writeAsStringSync(
          const JsonEncoder.withIndent('  ').convert({'dataDir': dir}),
          encoding: utf8,
          flush: true,
        );
      }
    } catch (_) {}
  }

  void _loadDb() {
    try {
      final f = File(dbFilePath);
      if (f.existsSync()) {
        final j = jsonDecode(f.readAsStringSync());
        db = j is Map
            ? VaultDB.fromJson(Map<String, dynamic>.from(j))
            : VaultDB();
      } else {
        db = VaultDB();
      }
    } catch (_) {
      db = VaultDB();
    }
  }

  Future<void> saveDB() async {
    try {
      final tmp = File('$dbFilePath.tmp');
      tmp.writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert(db.toJson()),
        encoding: utf8,
        flush: true,
      );
      final main = File(dbFilePath);
      if (main.existsSync()) main.deleteSync();
      tmp.renameSync(dbFilePath);
    } catch (e) {
      actionError = '保存数据失败：$e';
    }
  }

  /* ------------------------------ 设置 ------------------------------ */

  Future<void> setWarnDays(int days) async {
    db.settings.warnDays = days.clamp(1, 365);
    await saveDB();
    notifyListeners();
  }

  Future<void> setTheme(String key) async {
    db.settings.theme = key;
    await saveDB();
    notifyListeners();
  }

  int get totalDocs => db.documents.length;

  List<DocItem> get expiringDocs {
    final warn = settings.warnDays;
    final list = db.documents.where((d) {
      final left = d.daysLeft;
      return left != null && left >= 0 && left <= warn;
    }).toList()
      ..sort((a, b) => (a.daysLeft ?? 0).compareTo(b.daysLeft ?? 0));
    return list;
  }

  List<DocItem> get expiredDocs {
    final list = db.documents.where((d) {
      final left = d.daysLeft;
      return left != null && left < 0;
    }).toList()
      ..sort((a, b) => (a.daysLeft ?? 0).compareTo(b.daysLeft ?? 0));
    return list;
  }

  /* ------------------------------ 证件 ------------------------------ */

  Future<void> addDocument(DocItem d) async {
    db.documents.insert(0, d);
    await saveDB();
    notifyListeners();
  }

  Future<void> updateDocument(DocItem d) async {
    d.updatedAt = nowISO();
    await saveDB();
    notifyListeners();
  }

  Future<void> deleteDocument(String id) async {
    db.documents.removeWhere((d) => d.id == id);
    await _deleteDir(p.join(filesDir, id));
    await saveDB();
    notifyListeners();
  }

  Future<Attachment> attachFileToDoc(DocItem doc, String sourcePath,
      {String? displayName}) async {
    final src = File(sourcePath);
    if (!src.existsSync()) throw Exception('找不到源文件：$sourcePath');
    final size = src.lengthSync();
    if (size > 80 * 1024 * 1024) throw Exception('单个文件最大 80MB');
    final fid = uid('f_');
    final fname = safeName(displayName ?? p.basename(sourcePath));
    final dir = Directory(p.join(filesDir, doc.id))..createSync(recursive: true);
    final dest = p.join(dir.path, '${fid}__$fname');
    src.copySync(dest);
    final att = Attachment(
      id: fid,
      name: fname,
      path: dest,
      linked: false,
      size: size,
    );
    doc.files.add(att);
    doc.updatedAt = nowISO();
    await saveDB();
    notifyListeners();
    return att;
  }

  Future<Attachment> linkFileToDoc(DocItem doc, String absPath,
      {String? displayName}) async {
    final normalized = p.normalize(p.absolute(absPath.replaceAll('"', '').trim()));
    final src = File(normalized);
    if (!src.existsSync()) throw Exception('路径不存在或不是文件，请检查后重试');
    final att = Attachment(
      id: uid('f_'),
      name: safeName(displayName ?? p.basename(normalized)),
      path: normalized,
      linked: true,
      size: src.lengthSync(),
    );
    doc.files.add(att);
    doc.updatedAt = nowISO();
    await saveDB();
    notifyListeners();
    return att;
  }

  Future<void> deleteDocAttachment(DocItem doc, Attachment att) async {
    doc.files.removeWhere((f) => f.id == att.id);
    if (!att.linked) {
      try {
        final f = File(att.path);
        if (f.existsSync()) f.deleteSync();
      } catch (_) {}
    }
    doc.updatedAt = nowISO();
    await saveDB();
    notifyListeners();
  }

  /* ------------------------------ 材料包 ------------------------------ */

  MaterialPackage newPackageFromTemplate(PkgTemplate? tpl) {
    final items = <PkgItem>[];
    if (tpl != null) {
      for (final (title, required) in tpl.items) {
        items.add(PkgItem(id: uid('i_'), title: title, required: required));
      }
    }
    return MaterialPackage(
      id: uid('p_'),
      name: tpl?.name ?? '未命名材料包',
      description: tpl?.desc ?? '',
      items: items,
    );
  }

  MaterialPackage? findPackage(String id) {
    for (final pkg in db.packages) {
      if (pkg.id == id) return pkg;
    }
    return null;
  }

  DocItem? findDocument(String? id) {
    if (id == null) return null;
    for (final d in db.documents) {
      if (d.id == id) return d;
    }
    return null;
  }

  Future<void> addPackage(MaterialPackage pkg) async {
    db.packages.insert(0, pkg);
    await saveDB();
    notifyListeners();
  }

  Future<void> savePackage(MaterialPackage pkg) async {
    pkg.updatedAt = nowISO();
    await saveDB();
    notifyListeners();
  }

  Future<void> deletePackage(MaterialPackage pkg) async {
    db.packages.removeWhere((x) => x.id == pkg.id);
    await _deleteDir(p.join(filesDir, pkg.id));
    await saveDB();
    notifyListeners();
  }

  Future<void> addPackageItem(MaterialPackage pkg, String title,
      {bool required = true}) async {
    final t = title.trim();
    if (t.isEmpty) return;
    pkg.items.add(PkgItem(id: uid('i_'), title: t, required: required));
    await savePackage(pkg);
  }

  Future<void> removePackageItem(MaterialPackage pkg, PkgItem item) async {
    pkg.items.removeWhere((i) => i.id == item.id);
    await _deleteDir(p.join(filesDir, pkg.id, item.id));
    await savePackage(pkg);
  }

  Future<Attachment> attachFileToPackageItem(
      MaterialPackage pkg, PkgItem item, String sourcePath,
      {String? displayName}) async {
    final src = File(sourcePath);
    if (!src.existsSync()) throw Exception('找不到源文件：$sourcePath');
    final size = src.lengthSync();
    if (size > 80 * 1024 * 1024) throw Exception('单个文件最大 80MB');
    final fid = uid('f_');
    final fname = safeName(displayName ?? p.basename(sourcePath));
    final dir = Directory(p.join(filesDir, pkg.id, item.id))
      ..createSync(recursive: true);
    final dest = p.join(dir.path, '${fid}__$fname');
    src.copySync(dest);
    final att = Attachment(
      id: fid,
      name: fname,
      path: dest,
      size: size,
    );
    item.files.add(att);
    await savePackage(pkg);
    return att;
  }

  Future<void> deletePackageItemAttachment(
      MaterialPackage pkg, PkgItem item, Attachment att) async {
    item.files.removeWhere((f) => f.id == att.id);
    try {
      final f = File(att.path);
      if (f.existsSync()) f.deleteSync();
    } catch (_) {}
    await savePackage(pkg);
  }

  /// 与旧版 Node 服务一致：按材料项分文件夹，根目录附 材料清单.txt。
  Future<ExportResult> exportPackage(MaterialPackage pkg) async {
    final now = DateTime.now();
    final entries = <ArchiveFile>[];
    final missing = <String>[];
    final lines = <String>[];
    lines.add('材料包：${pkg.name}');
    if (pkg.deadline.isNotEmpty) lines.add('截止日期：${pkg.deadline}');
    if (pkg.description.isNotEmpty) lines.add('说明：${pkg.description}');
    lines.add('打包时间：${humanTime(now)}');
    lines.add('');
    lines.add('材料清单：');

    var fileCount = 0;
    var idx = 0;
    for (final it in pkg.items) {
      idx++;
      final no = idx.toString().padLeft(2, '0');
      final status = it.done ? '已备' : (it.required ? '缺失' : '未备(选交)');
      lines.add('$no. [$status] ${it.title}${it.required ? '（必交）' : '（选交）'}');
      if (!it.done && it.required) missing.add(it.title);
      final folder = '${no}_${safeName(it.title)}';
      final used = <String>{};

      void addFile(String fp, String fname) {
        final f = File(fp);
        if (!f.existsSync()) return;
        final st = f.statSync();
        if (st.type != FileSystemEntityType.file) return;
        var n = safeName(fname);
        if (used.contains(n)) {
          final ext = p.extension(n);
          final base = n.substring(0, n.length - ext.length);
          var k = 2;
          while (used.contains('$base($k)$ext')) {
            k++;
          }
          n = '$base($k)$ext';
        }
        used.add(n);
        final bytes = f.readAsBytesSync();
        entries.add(ArchiveFile('$folder/$n', bytes.length, bytes));
        fileCount++;
      }

      for (final f in it.files) {
        addFile(f.path, f.name);
      }
      if (it.documentId != null) {
        final doc = findDocument(it.documentId);
        if (doc != null) {
          for (final f in doc.files) {
            addFile(f.path, f.name);
          }
        }
      }
    }
    if (pkg.items.isEmpty) lines.add('（材料包中还没有材料项）');
    lines.add('');
    lines.add('共 ${pkg.items.length} 项，已备 ${pkg.items.where((i) => i.done).length} 项'
        '${missing.isNotEmpty ? '，缺失必交 ${missing.length} 项' : '，没有缺失的必交材料'}');

    final manifest = Uint8List.fromList(
        utf8.encode('\ufeff${lines.join('\r\n')}'));
    entries.insert(0, ArchiveFile('材料清单.txt', manifest.length, manifest));

    final archive = Archive();
    for (final e in entries) {
      archive.addFile(e);
    }
    final bytes = Uint8List.fromList(
        ZipEncoder().encode(archive, level: Deflate.BEST_SPEED)!);
    final filename = '${safeName(pkg.name)}_材料包_${stamp(now)}.zip';
    final out = File(p.join(exportsDir, filename));
    out.parent.createSync(recursive: true);
    out.writeAsBytesSync(bytes, flush: true);
    return ExportResult(
      filename: filename,
      path: out.path,
      fileCount: fileCount,
      total: entries.length,
      missing: missing,
      size: bytes.length,
    );
  }

  /* ------------------------------ 提醒事项 ------------------------------ */

  Future<void> addReminder(Reminder r) async {
    db.reminders.add(r);
    await saveDB();
    notifyListeners();
  }

  Future<void> updateReminder(Reminder r) async {
    r.updatedAt = nowISO();
    await saveDB();
    notifyListeners();
  }

  Future<void> deleteReminder(String id) async {
    db.reminders.removeWhere((r) => r.id == id);
    await saveDB();
    notifyListeners();
  }

  /// 完成本次：不循环的直接移除；循环的推进到下一个日期。
  Future<void> completeReminder(Reminder r) async {
    if (r.repeat.isEmpty || r.repeat == 'none') {
      db.reminders.removeWhere((x) => x.id == r.id);
    } else {
      r.nextDate = advanceDateStr(r.nextDate, r.repeat);
      r.updatedAt = nowISO();
    }
    await saveDB();
    notifyListeners();
  }

  /* ------------------------------ 应急卡 ------------------------------ */

  Future<void> saveEmergency(EmergencyCard card) async {
    card.updatedAt = nowISO();
    db.emergency = card;
    await saveDB();
    notifyListeners();
  }

  /* ------------------------------ 备份与恢复 ------------------------------ */

  Uint8List _buildBackupBytes() {
    final archive = Archive();
    final dbBytes =
        Uint8List.fromList(utf8.encode(const JsonEncoder.withIndent('  ').convert(db.toJson())));
    archive.addFile(ArchiveFile('db.json', dbBytes.length, dbBytes));
    final vf = File(vaultFilePath);
    if (vf.existsSync()) {
      final vb = vf.readAsBytesSync();
      archive.addFile(ArchiveFile('vault.json', vb.length, vb));
    }
    final filesDirObj = Directory(filesDir);
    if (filesDirObj.existsSync()) {
      final list = filesDirObj.listSync(recursive: true, followLinks: false);
      for (final ent in list) {
        if (ent is File) {
          final rel = p.relative(ent.path, from: filesDir).replaceAll('\\', '/');
          final b = ent.readAsBytesSync();
          archive.addFile(ArchiveFile('files/$rel', b.length, b));
        }
      }
    }
    final bytes = Uint8List.fromList(
        ZipEncoder().encode(archive, level: Deflate.BEST_SPEED)!);
    return bytes;
  }

  BackupResult exportBackupToExports() {
    final bytes = _buildBackupBytes();
    final filename = '备份_${stamp()}.zip';
    final out = File(p.join(exportsDir, filename));
    out.parent.createSync(recursive: true);
    out.writeAsBytesSync(bytes, flush: true);
    var count = 0;
    try {
      final filesDirObj = Directory(filesDir);
      if (filesDirObj.existsSync()) {
        count = filesDirObj
            .listSync(recursive: true, followLinks: false)
            .whereType<File>()
            .length;
      }
    } catch (_) {}
    return BackupResult(filename, out.path, bytes.length, count);
  }

  Uint8List buildBackupBytes() => _buildBackupBytes();

  /// 从备份 ZIP 恢复：先完整校验，再覆盖 db.json / vault.json / files。
  Future<String> restoreBackupBytes(Uint8List bytes) async {
    Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes);
    } catch (_) {
      throw Exception('备份文件损坏，无法解压');
    }
    final Map<String, List<int>> data = {};
    for (final file in archive) {
      if (!file.isFile) continue;
      final rawName = file.name.replaceAll('\\', '/');
      final name = rawName.replaceFirst(RegExp(r'^/+'), '');
      final unsafe = name.split('/').any((seg) => seg == '..' || seg.isEmpty);
      if (unsafe) throw Exception('备份文件包含不安全的路径');
      if (name == 'db.json' || name == 'vault.json' || name.startsWith('files/')) {
        final content = file.content;
        data[name] = content is Uint8List ? content : List<int>.from(content as List);
      }
    }
    final dbJson = data['db.json'];
    if (dbJson == null) throw Exception('备份里缺少 db.json，不是有效的备份文件');
    Map<String, dynamic> parsed;
    try {
      final j = jsonDecode(utf8.decode(dbJson));
      if (j is! Map) throw const FormatException();
      parsed = Map<String, dynamic>.from(j);
    } catch (_) {
      throw Exception('备份里的 db.json 已损坏');
    }
    final nextDb = VaultDB.fromJson(parsed);

    // 校验通过，开始落盘
    db = nextDb;
    await saveDB();
    if (data['vault.json'] != null) {
      File(vaultFilePath).writeAsBytesSync(data['vault.json']!, flush: true);
    }
    await _deleteDir(filesDir);
    Directory(filesDir).createSync(recursive: true);
    var fileCount = 0;
    data.forEach((name, content) {
      if (!name.startsWith('files/')) return;
      final destPath = p.joinAll([filesDir, ...name.substring('files/'.length).split('/')]);
      final f = File(destPath);
      f.parent.createSync(recursive: true);
      f.writeAsBytesSync(content, flush: true);
      fileCount++;
    });
    vault = VaultService(File(vaultFilePath));
    notifyListeners();
    return '已恢复 ${nextDb.documents.length} 件证件、${nextDb.packages.length} 个材料包、$fileCount 个附件';
  }

  /// 从旧版 Node 版 doc-vault 的 data 目录导入（复制 db.json / vault.json / files）。
  Future<String> importLegacyDataDir(String sourceDir) async {
    final src = Directory(sourceDir);
    final srcDb = File(p.join(sourceDir, 'db.json'));
    if (!src.existsSync() || !srcDb.existsSync()) {
      throw Exception('所选目录里没有 db.json，不是旧版的 data 目录');
    }
    Map<String, dynamic> parsed;
    try {
      final j = jsonDecode(srcDb.readAsStringSync());
      if (j is! Map) throw const FormatException();
      parsed = Map<String, dynamic>.from(j);
    } catch (_) {
      throw Exception('旧版 db.json 无法读取或格式错误');
    }
    final nextDb = VaultDB.fromJson(parsed);
    db = nextDb;
    await saveDB();
    final srcVault = File(p.join(sourceDir, 'vault.json'));
    if (srcVault.existsSync()) {
      srcVault.copySync(vaultFilePath);
    }
    final srcFiles = Directory(p.join(sourceDir, 'files'));
    await _deleteDir(filesDir);
    Directory(filesDir).createSync(recursive: true);
    var copied = 0;
    if (srcFiles.existsSync()) {
      for (final ent in srcFiles.listSync(recursive: true, followLinks: false)) {
        if (ent is File) {
          final rel = p.relative(ent.path, from: srcFiles.path);
          final dest = File(p.join(filesDir, rel));
          dest.parent.createSync(recursive: true);
          ent.copySync(dest.path);
          copied++;
        }
      }
    }
    vault = VaultService(File(vaultFilePath));
    notifyListeners();
    return '已导入 ${nextDb.documents.length} 件证件、${nextDb.packages.length} 个材料包、$copied 个附件';
  }

  /// 切换数据目录：把现有数据复制过去并记住设置。
  Future<void> changeDataDir(String targetPath) async {
    final target = Directory(targetPath)..createSync(recursive: true);
    final same = p.equals(p.normalize(target.path), p.normalize(dataDirPath));
    if (!same) {
      final dbFile = File(dbFilePath);
      if (dbFile.existsSync()) {
        dbFile.copySync(p.join(target.path, 'db.json'));
      }
      final vf = File(vaultFilePath);
      if (vf.existsSync()) vf.copySync(p.join(target.path, 'vault.json'));
      Directory(p.join(target.path, 'files')).createSync(recursive: true);
      final srcFiles = Directory(filesDir);
      if (srcFiles.existsSync()) {
        for (final ent in srcFiles.listSync(recursive: true, followLinks: false)) {
          if (ent is File) {
            final rel = p.relative(ent.path, from: filesDir);
            final dest = File(p.join(target.path, 'files', rel));
            dest.parent.createSync(recursive: true);
            ent.copySync(dest.path);
          }
        }
      }
      Directory(p.join(target.path, 'exports')).createSync(recursive: true);
    }
    _dataDir = target;
    await _writeCustomDir(target.path);
    _loadDb();
    vault = VaultService(File(vaultFilePath));
    notifyListeners();
  }

  Future<void> useDefaultDataDir() async {
    final def = p.join(supportDir, 'data');
    await changeDataDir(def);
    await _writeCustomDir(null);
  }

  int computeDataBytes() {
    try {
      var total = 0;
      for (final f in Directory(dataDirPath).listSync(recursive: true, followLinks: false)) {
        if (f is File) total += f.lengthSync();
      }
      return total;
    } catch (_) {
      return 0;
    }
  }

  /* ------------------------------ 密码库包装 ------------------------------ */

  Future<void> vaultCreate(String password) async {
    await vault.create(password);
    notifyListeners();
  }

  Future<void> vaultUnlock(String password) async {
    await vault.unlock(password);
    notifyListeners();
  }

  void vaultLock() {
    vault.lock();
    notifyListeners();
  }

  Future<void> vaultAdd(VaultEntry draft) async {
    await vault.add(draft);
    notifyListeners();
  }

  Future<void> vaultUpdate(VaultEntry edited) async {
    await vault.update(edited);
    notifyListeners();
  }

  Future<void> vaultDelete(String id) async {
    await vault.delete(id);
    notifyListeners();
  }

  Future<void> vaultChangePassword(String oldPw, String newPw) async {
    await vault.changeMasterPassword(oldPw, newPw);
    notifyListeners();
  }

  Uint8List vaultExportEncrypted() => vault.exportEncrypted();

  int vaultImport(String jsonText) {
    final n = vault.importEncrypted(jsonText);
    notifyListeners();
    return n;
  }

  VaultExportResult vaultExportCsv(String password) => vault.exportCsv(password);

  /* ------------------------------ 工具 ------------------------------ */

  Future<void> _deleteDir(String path) async {
    try {
      final d = Directory(path);
      if (d.existsSync()) d.deleteSync(recursive: true);
    } catch (_) {}
  }
}
