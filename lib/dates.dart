// Date helpers shared by the Home and Calendar tabs.
//
// Days are stored as `YYYY-MM-DD` strings (the same shape as the HTML app),
// so most counting is plain string comparison on sorted keys.

const monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

const weekdayNames = [
  'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday',
];

String pad2(int n) => n.toString().padLeft(2, '0');

/// `2025-12-07` for 7 December 2025.
String keyOf(DateTime d) => '${d.year}-${pad2(d.month)}-${pad2(d.day)}';

/// Today's date with the time stripped.
DateTime today() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

/// "Sunday, 7 December"
String longDate(DateTime d) =>
    '${weekdayNames[d.weekday - 1]}, ${d.day} ${monthNames[d.month - 1]}';

/// 0-based quarter index for a month (1–12).
int quarterOf(int month) => (month - 1) ~/ 3;

/// "Q4 · Oct–Dec"
String quarterLabel(int qi) =>
    'Q${qi + 1} · ${monthNames[qi * 3].substring(0, 3)}–${monthNames[qi * 3 + 2].substring(0, 3)}';

class Stats {
  const Stats({required this.week, required this.month, required this.quarter});
  final int week;
  final int month;
  final int quarter;
}

/// Counts for the Mon–Sun week, calendar month and calendar quarter that
/// contain [now].
Stats computeStats(Set<String> days, DateTime now) {
  final weekStart = now.subtract(Duration(days: now.weekday - 1));
  final weekEnd = weekStart.add(const Duration(days: 6));
  final a = keyOf(weekStart), z = keyOf(weekEnd);
  final monthPrefix = keyOf(now).substring(0, 7);
  final qi = quarterOf(now.month);
  final qa = '${now.year}-${pad2(qi * 3 + 1)}';
  final qz = '${now.year}-${pad2(qi * 3 + 3)}-31';
  var w = 0, m = 0, q = 0;
  for (final k in days) {
    if (k.compareTo(a) >= 0 && k.compareTo(z) <= 0) w++;
    if (k.startsWith(monthPrefix)) m++;
    if (k.compareTo(qa) >= 0 && k.compareTo(qz) <= 0) q++;
  }
  return Stats(week: w, month: m, quarter: q);
}

/// Twelve counts, one per month of [year].
List<int> monthCounts(Set<String> days, int year) {
  final counts = List<int>.filled(12, 0);
  final prefix = '$year-';
  for (final k in days) {
    if (k.startsWith(prefix) && k.length >= 7) {
      final m = int.tryParse(k.substring(5, 7));
      if (m != null && m >= 1 && m <= 12) counts[m - 1]++;
    }
  }
  return counts;
}
