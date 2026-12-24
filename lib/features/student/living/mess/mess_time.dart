import '../../../../core/core.dart';

/// Times and food of the hostel mess, in words.
extension MessTime on Meal {
  static double hourOf(DateTime d) => d.hour + d.minute / 60;

  List<String> on(DateTime day) => CanteenStore.mess[day.weekday]?[this] ?? const [];

  String get hours => '${_clock(from)} to ${_clock(to)}';
  String get opens => _clock(from);
  String get closes => _clock(to);

  bool servedAt(double hour) => hour >= from && hour < to;

  static String _clock(double h) => Fmt.time(DateTime(2000, 1, 1, h.floor(), ((h % 1) * 60).round()));
}

/// The meal on now or next, and the day it is on.
({Meal meal, DateTime day, bool today, bool now}) nextMeal(DateTime now) {
  final hour = MessTime.hourOf(now);
  final meal = Meal.around(hour);
  final today = hour < Meal.dinner.to;
  return (meal: meal, day: DateTime(now.year, now.month, now.day + (today ? 0 : 1)), today: today, now: today && meal.servedAt(hour));
}

/// `Idli, sambar and coconut chutney`
String listFood(List<String> items) {
  if (items.isEmpty) return '';
  final all = [items.first, for (final i in items.skip(1)) _names.hasMatch(i) ? i : i.toLowerCase()];
  return all.length == 1 ? all.first : '${all.take(all.length - 1).join(', ')} and ${all.last}';
}

final _names = RegExp('^(Hakka|Manchurian)');
