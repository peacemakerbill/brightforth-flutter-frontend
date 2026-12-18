/// Reads a time the services send, as text or as a number of seconds or milliseconds.
DateTime? when(Object? v) {
  if (v is String) return DateTime.tryParse(v)?.toLocal();
  if (v is num) {
    final ms = v < 100000000000 ? (v * 1000).round() : v.round();
    return DateTime.fromMillisecondsSinceEpoch(ms);
  }
  return null;
}

/// How long ago something happened, in words, and a plain date once it is a week old.
String ago(Object? v) {
  final t = when(v);
  if (t == null) return '';
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return 'just now';
  if (d.inMinutes < 60) return '${d.inMinutes} min ago';
  if (d.inHours < 24) return '${d.inHours} h ago';
  if (d.inDays < 7) return '${d.inDays} d ago';
  final m = t.month.toString().padLeft(2, '0');
  final day = t.day.toString().padLeft(2, '0');
  return '${t.year}-$m-$day';
}
