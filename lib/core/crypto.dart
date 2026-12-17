import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

import 'models.dart';

class VaultAuthException implements Exception {
  final String message;
  VaultAuthException([this.message = '主密码不正确']);
  @override
  String toString() => message;
}

final Random _secure = Random.secure();

Uint8List randomBytes(int n) {
  final out = Uint8List(n);
  for (var i = 0; i < n; i++) {
    out[i] = _secure.nextInt(256);
  }
  return out;
}

String toHex(List<int> bytes) {
  final sb = StringBuffer();
  for (final b in bytes) {
    sb.write(b.toRadixString(16).padLeft(2, '0'));
  }
  return sb.toString();
}

Uint8List fromHex(String hex) {
  final s = hex.trim();
  if (s.isEmpty || s.length.isOdd) {
    throw const FormatException('无效的十六进制数据');
  }
  final out = Uint8List(s.length ~/ 2);
  for (var i = 0; i < out.length; i++) {
    out[i] = int.parse(s.substring(i * 2, i * 2 + 2), radix: 16);
  }
  return out;
}

/// scrypt 派生 32 字节密钥，与旧版 Node 服务 `crypto.scryptSync` 参数一致。
Uint8List deriveVaultKey(String password, VaultKdf kdf) {
  final salt = fromHex(kdf.salt);
  final derivator = Scrypt()
    ..init(ScryptParameters(kdf.N, kdf.r, kdf.p, 32, salt));
  return derivator.process(Uint8List.fromList(utf8.encode(password)));
}

/// AES-256-GCM 加密任意 JSON 对象：返回 hex 的 iv / tag / data，与旧版格式互通。
VaultCipherText vaultEncrypt(Uint8List key, Map<String, dynamic> obj) {
  final iv = randomBytes(12);
  final cipher = GCMBlockCipher(AESEngine())
    ..init(
      true,
      AEADParameters(KeyParameter(key), 128, iv, Uint8List(0)),
    );
  final plain = Uint8List.fromList(utf8.encode(jsonEncode(obj)));
  final out = cipher.process(plain);
  final ct = out.sublist(0, out.length - 16);
  final tag = out.sublist(out.length - 16);
  return VaultCipherText(iv: toHex(iv), tag: toHex(tag), data: toHex(ct));
}

Map<String, dynamic> vaultDecrypt(Uint8List key, VaultCipherText rec) {
  try {
    final iv = fromHex(rec.iv);
    final tag = fromHex(rec.tag);
    final ct = fromHex(rec.data);
    final input = Uint8List.fromList([...ct, ...tag]);
    final cipher = GCMBlockCipher(AESEngine())
      ..init(
        false,
        AEADParameters(KeyParameter(key), 128, iv, Uint8List(0)),
      );
    final out = cipher.process(input);
    final decoded = jsonDecode(utf8.decode(out));
    if (decoded is! Map) throw const FormatException('bad payload');
    return Map<String, dynamic>.from(decoded);
  } catch (_) {
    throw VaultAuthException();
  }
}

void wipeKey(Uint8List? key) {
  if (key == null) return;
  for (var i = 0; i < key.length; i++) {
    key[i] = 0;
  }
}
