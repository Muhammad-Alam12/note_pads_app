import 'package:intl/intl.dart';

String money(double v, String currency, {bool sign = false}) {
  final f = NumberFormat('#,##0.##');
  final s = f.format(v.abs());
  final prefix = sign ? (v < 0 ? '-' : '+') : (v < 0 ? '-' : '');
  return '$prefix$currency $s';
}

String shortDate(DateTime d) => DateFormat('d MMM yyyy').format(d);
String dateTime(DateTime d) => DateFormat('d MMM yyyy, h:mm a').format(d);
String monthLabel(DateTime d) => DateFormat('MMMM yyyy').format(d);

/// "Just now", "5 min ago", "Yesterday", or a date.
String relative(DateTime d, [DateTime? now]) {
  final n = now ?? DateTime.now();
  final diff = n.difference(d);
  if (diff.inMinutes < 1) return 'Just now';
  if (diff.inHours < 1) return '${diff.inMinutes} min ago';
  if (diff.inHours < 24 && n.day == d.day) return DateFormat('h:mm a').format(d);
  if (diff.inDays < 2 && n.day - d.day == 1) return 'Yesterday';
  if (d.year == n.year) return DateFormat('d MMM').format(d);
  return shortDate(d);
}

String duration(int seconds) {
  final m = seconds ~/ 60, s = seconds % 60;
  return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
}

String safeFileName(String name, String fallback) {
  final t = name.trim().replaceAll(RegExp(r'[^\w\- ]+'), '').replaceAll(' ', '_');
  return t.isEmpty ? fallback : (t.length > 40 ? t.substring(0, 40) : t);
}
