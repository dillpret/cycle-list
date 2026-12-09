/// Formats a note timestamp as `YYYY-MM-DD HH:MM` in local time, with no
/// seconds (VIEW-05).
String formatTimestamp(DateTime t) {
  final l = t.toLocal();
  String two(int v) => v.toString().padLeft(2, '0');
  return '${l.year}-${two(l.month)}-${two(l.day)} ${two(l.hour)}:${two(l.minute)}';
}

/// "1 item", "3 items" (ITEM-06).
String itemCountLabel(int n) => n == 1 ? '1 item' : '$n items';

/// "1 list", "3 lists".
String listCountLabel(int n) => n == 1 ? '1 list' : '$n lists';
