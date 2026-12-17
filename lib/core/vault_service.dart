import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'crypto.dart';
import 'models.dart';
import 'util.dart';

class VaultExportResult {
  final String filename;
  final Uint8List bytes;
  final int count;
  const VaultExportResult(this.filename, this.bytes, this.count);
}

/// 离线密码库：文件里只存密文；密钥只在解锁期间留在内存中。
class VaultService {
  final File file;
  VaultFile? _vault;
  Uint8List? _key;
  List<VaultEntry> _entries = [];

  VaultService(this.file) {
    _loadFromDisk();
  }

  bool get exists => _vault != null;
  bool get unlocked => _key != null;
  List<VaultEntry> get entries => List.unmodifiable(_entries);

  void _loadFromDisk() {
    try {
      if (!file.existsSync()) {
        _vault = null;
        return;
      }
      final j = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      final v = VaultFile.fromJson(j);
      if (!_validShape(v)) {
        _vault = null;
        return;
      }
      _vault = v;
    } catch (_) {
      _vault = null;
    }
  }

  bool _hexCheck(dynamic s, int minLen) =>
      s is String &&
      RegExp(r'^[0-9a-fA-F]+$').hasMatch(s) &&
      s.length >= minLen;

  bool _validShape(VaultFile v) {
    if (v.version != 1) return false;
    final k = v.kdf;
    if (k.name != 'scrypt') return false;
    if (!_hexCheck(k.salt, 16)) return false;
    if (k.N < 1024 || k.N > 131072 || k.r < 1 || k.r > 16 || k.p < 1 || k.p > 8) {
      return false;
    }
    if (!_hexCheck(v.check.iv, 24) ||
        !_hexCheck(v.check.tag, 32) ||
        !_hexCheck(v.check.data, 2)) {
      return false;
    }
    for (final it in v.items) {
      if (!_hexCheck(it.cipher.iv, 24) ||
          !_hexCheck(it.cipher.tag, 32) ||
          !_hexCheck(it.cipher.data, 2)) {
        return false;
      }
    }
    return true;
  }

  void _save(VaultFile v) {
    file.parent.createSync(recursive: true);
    final tmp = File('${file.path}.tmp');
    tmp.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(v.toJson()),
        encoding: utf8, flush: true);
    if (file.existsSync()) file.deleteSync();
    tmp.renameSync(file.path);
    _vault = v;
  }

  Future<void> create(String password) async {
    if (password.length < 8) throw Exception('主密码至少需要 8 位');
    if (password.length > 200) throw Exception('主密码过长');
    if (file.existsSync()) throw Exception('密码库已经存在，请直接解锁');
    final salt = toHex(randomBytes(16));
    final kdf = VaultKdf(salt: salt);
    final key = deriveVaultKey(password, kdf);
    final check = vaultEncrypt(key, {'mark': 'doc-vault-ok', 'v': 1});
    final v = VaultFile(kdf: kdf, check: check);
    _save(v);
    _key = key;
    _entries = [];
  }

  Future<void> unlock(String password) async {
    final v = _vault;
    if (v == null) throw Exception('密码库还没创建');
    final key = deriveVaultKey(password, v.kdf);
    final probe = vaultDecrypt(key, v.check);
    if (probe['mark'] != 'doc-vault-ok') {
      wipeKey(key);
      throw VaultAuthException();
    }
    wipeKey(_key);
    _key = key;
    _decryptAll();
  }

  void lock() {
    wipeKey(_key);
    _key = null;
    _entries = [];
  }

  void _decryptAll() {
    final v = _vault;
    final key = _key;
    if (v == null || key == null) return;
    final list = <VaultEntry>[];
    for (final rec in v.items) {
      try {
        final f = vaultDecrypt(key, rec.cipher);
        list.add(VaultEntry.fromFields(rec.id, rec.createdAt, rec.updatedAt, f));
      } catch (_) {
        // 跳过无法解密的记录
      }
    }
    _entries = list;
  }

  Map<String, dynamic> _cleanFields(VaultEntry e) {
    String cut(String s, int n) =>
        s.trim().length > n ? s.trim().substring(0, n) : s.trim();
    return {
      'title': cut(e.title, 80).isEmpty ? '未命名账号' : cut(e.title, 80),
      'category': cut(e.category, 20).isEmpty ? '其他' : cut(e.category, 20),
      'username': cut(e.username, 120),
      'password': e.password.length > 200 ? e.password.substring(0, 200) : e.password,
      'url': cut(e.url, 300),
      'note': cut(e.note, 500),
    };
  }

  Future<VaultEntry> add(VaultEntry draft) async {
    final v = _vault;
    final key = _key;
    if (v == null || key == null) throw Exception('密码库已锁定');
    if (draft.title.trim().isEmpty) throw Exception('请填写名称');
    final rec = VaultRecord(
      id: uid('s_'),
      createdAt: nowISO(),
      updatedAt: nowISO(),
      cipher: vaultEncrypt(key, _cleanFields(draft)),
    );
    v.items.add(rec);
    _save(v);
    _decryptAll();
    return _entries.firstWhere((e) => e.id == rec.id);
  }

  Future<void> update(VaultEntry edited) async {
    final v = _vault;
    final key = _key;
    if (v == null || key == null) throw Exception('密码库已锁定');
    if (edited.title.trim().isEmpty) throw Exception('请填写名称');
    final idx = v.items.indexWhere((x) => x.id == edited.id);
    if (idx < 0) throw Exception('账号不存在');
    final prev = v.items[idx];
    final rec = VaultRecord(
      id: prev.id,
      createdAt: prev.createdAt,
      updatedAt: nowISO(),
      cipher: vaultEncrypt(key, _cleanFields(edited)),
    );
    v.items[idx] = rec;
    _save(v);
    _decryptAll();
  }

  Future<void> delete(String id) async {
    final v = _vault;
    if (v == null || _key == null) throw Exception('密码库已锁定');
    v.items.removeWhere((x) => x.id == id);
    _save(v);
    _decryptAll();
  }

  Uint8List exportEncrypted() {
    final v = _vault;
    if (v == null) throw Exception('密码库还没创建');
    final raw = file.readAsBytesSync();
    return raw;
  }

  /// 导入加密备份 JSON：验证结构后覆盖当前库并锁定。
  int importEncrypted(String jsonText) {
    dynamic decoded;
    try {
      decoded = jsonDecode(jsonText);
    } catch (_) {
      throw Exception('备份文件不是有效的 JSON');
    }
    if (decoded is! Map) throw Exception('不是有效的密码库备份文件');
    VaultFile v;
    try {
      v = VaultFile.fromJson(Map<String, dynamic>.from(decoded));
    } catch (_) {
      throw Exception('不是有效的密码库备份文件');
    }
    if (!_validShape(v)) throw Exception('不是有效的密码库备份文件');
    wipeKey(_key);
    _key = null;
    _entries = [];
    _save(v);
    return v.items.length;
  }

  Future<void> changeMasterPassword(String oldPw, String newPw) async {
    final v = _vault;
    if (v == null) throw Exception('密码库还没创建');
    if (newPw.length < 8) throw Exception('新主密码至少需要 8 位');
    final oldKey = deriveVaultKey(oldPw, v.kdf);
    try {
      final probe = vaultDecrypt(oldKey, v.check);
      if (probe['mark'] != 'doc-vault-ok') throw VaultAuthException();
    } catch (_) {
      wipeKey(oldKey);
      throw VaultAuthException('当前主密码不正确');
    }
    final salt = toHex(randomBytes(16));
    final kdf = VaultKdf(salt: salt);
    final newKey = deriveVaultKey(newPw, kdf);
    final next = VaultFile(
      kdf: kdf,
      check: vaultEncrypt(newKey, {'mark': 'doc-vault-ok', 'v': 1}),
      createdAt: v.createdAt,
    );
    for (final rec in v.items) {
      try {
        final f = vaultDecrypt(oldKey, rec.cipher);
        next.items.add(VaultRecord(
          id: rec.id,
          createdAt: rec.createdAt,
          updatedAt: rec.updatedAt,
          cipher: vaultEncrypt(newKey, f),
        ));
      } catch (_) {
        // 跳过损坏条目
      }
    }
    _save(next);
    wipeKey(oldKey);
    wipeKey(_key);
    _key = newKey;
    _decryptAll();
  }

  VaultExportResult exportCsv(String password) {
    final v = _vault;
    if (v == null) throw Exception('密码库还没创建');
    final key = deriveVaultKey(password, v.kdf);
    try {
      final probe = vaultDecrypt(key, v.check);
      if (probe['mark'] != 'doc-vault-ok') throw VaultAuthException();
    } catch (_) {
      wipeKey(key);
      throw VaultAuthException('主密码不正确');
    }
    String cell(dynamic s) => '"${(s ?? '').toString().replaceAll('"', '""')}"';
    final rows = <String>[
      ['名称', '类别', '账号', '密码', '网址', '备注', '更新时间'].map(cell).join(',')
    ];
    for (final rec in v.items) {
      try {
        final f = vaultDecrypt(key, rec.cipher);
        rows.add([
          f['title'],
          f['category'],
          f['username'],
          f['password'],
          f['url'],
          f['note'],
          rec.updatedAt,
        ].map(cell).join(','));
      } catch (_) {}
    }
    wipeKey(key);
    final csv = Uint8List.fromList(utf8.encode('\ufeff${rows.join('\r\n')}'));
    return VaultExportResult('密码库_明文_${stamp()}.csv', csv, rows.length - 1);
  }
}
