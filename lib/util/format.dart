/// Small formatting helpers shared by the browser, previews and dialogs.
library;

String formatBytes(int? bytes, {int fractionDigits = 1}) {
  if (bytes == null) return '—';
  if (bytes <= 0) return '0 B';
  const units = ['B', 'KB', 'MB', 'GB', 'TB', 'PB'];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  final digits = unit == 0 ? 0 : fractionDigits;
  final text = value.toStringAsFixed(digits);
  // Drop a trailing ".0" so sizes read like "2 GB" rather than "2.0 GB".
  final trimmed = text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
  return '$trimmed ${units[unit]}';
}

String formatDate(DateTime? time) {
  if (time == null) return '—';
  final local = time.toLocal();
  final now = DateTime.now();
  final sameDay =
      local.year == now.year && local.month == now.month && local.day == now.day;
  final hh = local.hour.toString().padLeft(2, '0');
  final mm = local.minute.toString().padLeft(2, '0');
  if (sameDay) return '今天 $hh:$mm';
  if (local.year == now.year) return '${local.month}月${local.day}日';
  return '${local.year}/${local.month}/${local.day}';
}

String formatDateTime(DateTime? time) {
  if (time == null) return '—';
  final l = time.toLocal();
  final hh = l.hour.toString().padLeft(2, '0');
  final mm = l.minute.toString().padLeft(2, '0');
  return '${l.year}/${l.month.toString().padLeft(2, '0')}/'
      '${l.day.toString().padLeft(2, '0')} $hh:$mm';
}

/// Share-relative paths use forward slashes; '' is the share root.
String joinRemote(String dir, String name) {
  if (dir.isEmpty) return name;
  if (dir.endsWith('/')) return '$dir$name';
  return '$dir/$name';
}

String parentOf(String path) {
  final index = path.lastIndexOf('/');
  if (index < 0) return '';
  return path.substring(0, index);
}

String baseNameOf(String path) {
  if (path.isEmpty) return '';
  final index = path.lastIndexOf('/');
  return index < 0 ? path : path.substring(index + 1);
}

List<String> segmentsOf(String path) =>
    path.isEmpty ? const [] : path.split('/');

/// Strip characters that SMB servers or the local filesystem reject.
String sanitizeName(String name) =>
    name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();

/// UTF-8 lengths are not needed for display, so a light character count beats
/// font measurement here.
String shortLabel(String value, int maxChars) {
  if (value.length <= maxChars) return value;
  return '${value.substring(0, maxChars)}…';
}
