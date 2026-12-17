import 'dart:math';

final Random _rnd = Random.secure();

String uid(String prefix) {
  final t = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
  final r = List.generate(6, (_) => _rnd.nextInt(16).toRadixString(16)).join();
  return '$prefix$t$r';
}

String nowISO() => DateTime.now().toUtc().toIso8601String();

String safeName(String? name) {
  var s = (name ?? '')
      .replaceAll(RegExp(r'[\\/:*?"<>|\r\n\t]'), '_')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (s.length > 80) s = s.substring(0, 80);
  return s.isEmpty ? '未命名' : s;
}

String pad2(int n) => n.toString().padLeft(2, '0');

String fmtDate(DateTime d) => '${d.year}-${pad2(d.month)}-${pad2(d.day)}';

String todayStr() => fmtDate(DateTime.now());

String stamp([DateTime? d]) {
  final t = d ?? DateTime.now();
  return '${t.year}${pad2(t.month)}${pad2(t.day)}_${pad2(t.hour)}${pad2(t.minute)}';
}

String humanTime(DateTime d) =>
    '${d.year}-${pad2(d.month)}-${pad2(d.day)} ${pad2(d.hour)}:${pad2(d.minute)}';

/// 把 `yyyy-MM-dd` 解析成当天零点；不合法返回 null。
DateTime? parseDateOnly(String? s) {
  if (s == null || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(s)) return null;
  final p = s.split('-').map(int.parse).toList();
  final d = DateTime(p[0], p[1], p[2]);
  if (d.year != p[0] || d.month != p[1] || d.day != p[2]) return null;
  return d;
}

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// 距离某个日期还有多少天；负数表示已过期。
int daysUntil(String? dateStr) {
  final d = parseDateOnly(dateStr);
  if (d == null) return 0;
  return d.difference(_dateOnly(DateTime.now())).inDays;
}

/// 与旧版 Node 服务保持一致的循环推进逻辑：从原日期起按周期递增，直到晚于今天。
String advanceDateStr(String s, String repeat) {
  final parts = s.split('-').map(int.parse).toList();
  final today = _dateOnly(DateTime.now());
  var y = parts[0], m = parts[1] - 1, d = parts[2];
  void step() {
    if (repeat == 'weekly') {
      final dt = DateTime(y, m + 1, d + 7);
      y = dt.year;
      m = dt.month - 1;
      d = dt.day;
    } else if (repeat == 'monthly') {
      m += 1;
      if (m > 11) {
        m = 0;
        y += 1;
      }
      final last = DateTime(y, m + 2, 0).day;
      if (d > last) d = last;
    } else if (repeat == 'yearly') {
      y += 1;
      final last = DateTime(y, m + 2, 0).day;
      if (d > last) d = last;
    }
  }

  var guard = 0;
  do {
    step();
    guard++;
  } while (!DateTime(y, m + 1, d).isAfter(today) && guard < 2000);
  return '$y-${pad2(m + 1)}-${pad2(d)}';
}

String repeatLabel(String r) {
  switch (r) {
    case 'weekly':
      return '每周';
    case 'monthly':
      return '每月';
    case 'yearly':
      return '每年';
    default:
      return '不循环';
  }
}

String fmtBytes(int n) {
  if (n < 1024) return '$n B';
  if (n < 1024 * 1024) return '${(n / 1024).toStringAsFixed(1)} KB';
  if (n < 1024 * 1024 * 1024) {
    return '${(n / 1024 / 1024).toStringAsFixed(1)} MB';
  }
  return '${(n / 1024 / 1024 / 1024).toStringAsFixed(2)} GB';
}

String fileExt(String name) {
  final i = name.lastIndexOf('.');
  return i > 0 ? name.substring(i + 1).toLowerCase() : '';
}

bool isImageFile(String name) =>
    const ['png', 'jpg', 'jpeg', 'gif', 'webp', 'bmp'].contains(fileExt(name));

bool isTextFile(String name) =>
    const ['txt', 'md', 'csv', 'json', 'log'].contains(fileExt(name));

String maskNumber(String n) {
  final s = n.trim();
  if (s.length <= 6) return s;
  if (s.length <= 12) {
    return '${s.substring(0, 2)}${'*' * (s.length - 4)}${s.substring(s.length - 2)}';
  }
  return '${s.substring(0, 4)}${'*' * (s.length - 8)}${s.substring(s.length - 4)}';
}

String fmtDateTimeFromISO(String iso) {
  final d = DateTime.tryParse(iso);
  return d == null ? '' : humanTime(d.toLocal());
}

/// 根据统计强度（0-4）。
int passwordStrength(String pw) {
  if (pw.isEmpty) return 0;
  var score = 0;
  if (pw.length >= 8) score++;
  if (pw.length >= 12) score++;
  if (pw.length >= 16) score++;
  final kinds = [
    RegExp(r'[a-z]').hasMatch(pw),
    RegExp(r'[A-Z]').hasMatch(pw),
    RegExp(r'[0-9]').hasMatch(pw),
    RegExp(r'[^A-Za-z0-9]').hasMatch(pw),
  ].where((x) => x).length;
  if (kinds >= 3) score++;
  if (kinds == 4 && pw.length >= 12) score++;
  return score.clamp(0, 4);
}

String strengthLabel(int s) =>
    const ['未设置', '弱', '一般', '强', '很强'][s.clamp(0, 4)];
