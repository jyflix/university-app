import 'campus/store.dart';

final _gaps = RegExp(r'[\s\-.,/]+');

/// Whether a search for [typed] finds [text]: every word typed must be the
/// beginning of a word in the text. `ira` finds Ira Sen, but not Chirag.
bool finds(String typed, String text) {
  final there = text.toLowerCase().split(_gaps);
  return typed.toLowerCase().split(_gaps).every((w) => there.any((t) => t.startsWith(w)));
}

/// Short, consistent ways to write money, times and dates.
abstract final class Fmt {
  static const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _fullDays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];
  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  /// Indian grouping: 1250000 is `12,50,000`.
  static String count(int n) {
    final neg = n < 0;
    var s = n.abs().toString();
    if (s.length > 3) {
      final tail = s.substring(s.length - 3);
      var head = s.substring(0, s.length - 3);
      final parts = <String>[];
      while (head.length > 2) {
        parts.insert(0, head.substring(head.length - 2));
        head = head.substring(0, head.length - 2);
      }
      if (head.isNotEmpty) parts.insert(0, head);
      s = '${parts.join(',')},$tail';
    }
    return neg ? '−$s' : s;
  }

  static String rupees(int n) => '${n < 0 ? '−' : ''}₹${count(n.abs())}';

  /// `₹4.2 lakh`, `₹85k`, `₹640`.
  static String rupeesShort(int n) {
    if (n >= 10000000) return '₹${_trim(n / 10000000)} crore';
    if (n >= 100000) return '₹${_trim(n / 100000)} lakh';
    if (n >= 10000) return '₹${_trim(n / 1000)}k';
    return rupees(n);
  }

  static String _trim(double v) {
    final s = v.toStringAsFixed(v >= 100 ? 0 : 1);
    return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
  }

  static String percent(double share) => '${(share * 100).round()}%';

  /// `2:05 pm`, never broken over two lines.
  static String time(DateTime d) => '${timeShort(d)}\u00A0${d.hour < 12 ? 'am' : 'pm'}';

  /// `2:05`
  static String timeShort(DateTime d) {
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    return '$h:${d.minute.toString().padLeft(2, '0')}';
  }

  /// `Sat 18 Jul`
  static String date(DateTime d) => '${_days[d.weekday - 1]} ${d.day} ${_months[d.month - 1]}';

  /// `18 Jul`
  static String dayMonth(DateTime d) => '${d.day} ${_months[d.month - 1]}';
  static String month(DateTime d) => _months[d.month - 1];
  static String weekday(DateTime d) => _fullDays[d.weekday - 1];
  static String weekdayShort(DateTime d) => _days[d.weekday - 1];

  /// `Today`, `Tomorrow`, `Yesterday`, a weekday within the week, or a date.
  static String day(DateTime d, DateTime now) {
    return switch (daysBetween(now, d)) {
      0 => 'Today',
      1 => 'Tomorrow',
      -1 => 'Yesterday',
      > 1 && < 7 => weekday(d),
      _ => date(d),
    };
  }

  /// Like [day], for inside a sentence: `today`, `Friday`, `Sat 18 Jul`.
  static String dayIn(DateTime d, DateTime now) {
    final s = day(d, now);
    return s == 'Today' || s == 'Tomorrow' || s == 'Yesterday' ? s.toLowerCase() : s;
  }

  /// Like [day], for after a noun: `today`, `on Friday`, `on Sat 18 Jul`.
  static String onDay(DateTime d, DateTime now) {
    final s = dayIn(d, now);
    return s == s.toLowerCase() ? s : 'on $s';
  }

  /// `Tomorrow, 4:00 pm`
  static String dayTime(DateTime d, DateTime now) => '${day(d, now)}, ${time(d)}';

  /// Like [dayTime], for inside a sentence: `today at 4:00 pm`.
  static String dayTimeIn(DateTime d, DateTime now) => '${dayIn(d, now)} at ${time(d)}';

  /// Like [dayTimeIn], without the word today: `at 4:00 pm`,
  /// `tomorrow at 9:00 am`.
  static String at(DateTime d, DateTime now) =>
      sameDay(d, now) ? 'at ${time(d)}' : dayTimeIn(d, now);

  /// Like [at], for the time by which somebody has to be back: `by 4:00 pm`,
  /// `tomorrow at 9:00 am`.
  static String by(DateTime d, DateTime now) =>
      sameDay(d, now) ? 'by ${time(d)}' : dayTimeIn(d, now);

  /// `just now`, `12 min ago`, `3 h ago`, `yesterday`, `18 Jul`
  static String ago(DateTime d, DateTime now) {
    final m = now.difference(d).inMinutes;
    if (m < 1) return 'just now';
    if (m < 60) return '$m min ago';
    if (m < 60 * 12 || sameDay(d, now)) return '${m ~/ 60} h ago';
    final days = daysBetween(d, now);
    if (days == 1) return 'yesterday';
    if (days < 7) return '$days days ago';
    return dayMonth(d);
  }

  /// Minutes from [now] to [d], rounded up.
  static int minutesTo(DateTime d, DateTime now) => (d.difference(now).inSeconds / 60).ceil();

  /// `in 25 min`, `in 3 h`, `tomorrow`, `in 4 days`.
  static String until(DateTime d, DateTime now) {
    final m = minutesTo(d, now);
    if (m <= 0) return 'now';
    if (m < 60) return 'in $m min';
    if (sameDay(d, now)) return 'in ${m ~/ 60} h${m % 60 >= 10 ? ' ${m % 60} min' : ''}';
    final days = daysBetween(now, d);
    return days == 1 ? 'tomorrow' : 'in $days days';
  }

  /// `1 h 20 min`, `45 min`
  static String span(Duration d) {
    final m = d.inMinutes.abs();
    if (m < 60) return '$m min';
    final h = m ~/ 60;
    return m % 60 == 0 ? '$h h' : '$h h ${m % 60} min';
  }

  /// A title inside a sentence: `New ID card` is a `new ID card`, but an
  /// `LED tube` and `Wi-Fi` stay as they are.
  static String inside(String s) => s.isEmpty || s.startsWith(RegExp('[A-Z][^ ]*[A-Z]'))
      ? s
      : s[0].toLowerCase() + s.substring(1);

  /// `Ira, Kartik and Meera`
  static String list(Iterable<String> all) =>
      all.length < 2 ? all.join() : '${all.take(all.length - 1).join(', ')} and ${all.last}';

  /// `1 book`, `3 books`
  static String plural(int n, String one, [String? many]) =>
      '$n ${n == 1 ? one : many ?? '${one}s'}';

  static String greeting(double hour) => switch (hour) {
    < 4 => 'Up late',
    < 12 => 'Good morning',
    < 17 => 'Good afternoon',
    _ => 'Good evening',
  };
}
