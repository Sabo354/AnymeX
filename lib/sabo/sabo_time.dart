/// "heute", "gestern", "vor 5 Tagen", "vor 3 Monaten" … from whatever a
/// source delivered (epoch seconds / ms / µs, ISO date, dd-MM-yyyy).
/// Unknown formats come back unchanged.
String saboRelative(String? raw) {
  if (raw == null) return '';
  final t = raw.trim();
  if (t.isEmpty) return '';
  DateTime? d;
  final n = int.tryParse(t);
  if (n != null) {
    if (t.length <= 10) {
      d = DateTime.fromMillisecondsSinceEpoch(n * 1000);
    } else if (t.length <= 13) {
      d = DateTime.fromMillisecondsSinceEpoch(n);
    } else {
      d = DateTime.fromMicrosecondsSinceEpoch(n);
    }
  } else {
    d = DateTime.tryParse(t);
    if (d == null) {
      final m = RegExp(r'^(\d{1,2})[-./](\d{1,2})[-./](\d{4})$').firstMatch(t);
      if (m != null) {
        d = DateTime(
          int.parse(m.group(3)!),
          int.parse(m.group(2)!),
          int.parse(m.group(1)!),
        );
      }
    }
  }
  if (d == null || d.year < 1990) return t;
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(d.year, d.month, d.day);
  final days = today.difference(day).inDays;
  if (days < 0) return 'demnächst';
  if (days == 0) return 'heute';
  if (days == 1) return 'gestern';
  if (days < 60) return 'vor $days Tagen';
  final months = (days / 30.44).floor();
  if (months < 24) return 'vor $months Monaten';
  return 'vor ${(days / 365.25).floor()} Jahren';
}
