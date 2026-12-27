import '../../../../core/core.dart';

/// The opening hours of the hostel mess, in words, and what it serves. Hours are
/// numbers: 7.5 is half past seven.
extension MessTime on Meal {
  static double hourOf(DateTime d) => d.hour + d.minute / 60;

  List<String> on(DateTime day) => CanteenStore.mess[day.weekday]?[this] ?? const [];

  String get hours => '${_clock(from)} to ${_clock(to)}';
  String get opens => _clock(from);
  String get closes => _clock(to);

  bool servedAt(double hour) => hour >= from && hour < to;

  static String _clock(double h) =>
      Fmt.time(DateTime(2000, 1, 1, h.floor(), ((h % 1) * 60).round()));
}

/// The meal that is being served or comes next, and the day it is on. `now` is
/// true while it is served. After dinner it is tomorrow's breakfast, and `today`
/// is false.
({Meal meal, DateTime day, bool today, bool now}) nextMeal(DateTime now) {
  final hour = MessTime.hourOf(now);
  final meal = Meal.around(hour);
  final today = hour < Meal.dinner.to;
  return (
    meal: meal,
    day: DateTime(now.year, now.month, now.day + (today ? 0 : 1)),
    today: today,
    now: today && meal.servedAt(hour),
  );
}
