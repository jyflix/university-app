import '../../../../core/core.dart';
import 'weave.dart';

/// The week as a piece of weaving: a thread for every day, a band for every
/// class. Swipe, or use the switch, to see the week after.
class WeekPage extends StatefulWidget {
  const WeekPage({super.key});

  @override
  State<WeekPage> createState() => _WeekPageState();
}

class _WeekPageState extends State<WeekPage> {
  /// Weeks from now. On a Sunday this week is over already.
  late int _week = _first;
  late final int _first = context.campus.clock.now.weekday == DateTime.sunday ? 1 : 0;
  double _drag = 0;

  void _go(int week) {
    if (week == _week || week < _first || week > _first + 1) return;
    Buzz.tap(context);
    setState(() => _week = week);
  }

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final monday = DateTime(now.year, now.month, now.day - now.weekday + 1 + _week * 7);
    final saturday = DateTime(monday.year, monday.month, monday.day + 5);
    final table = context.watch<TimetableStore>();
    final days = [for (var d = 0; d < 6; d++) table.sectionDay(context.me.section!, DateTime(monday.year, monday.month, monday.day + d))];
    final all = days.expand((d) => d).toList();
    final off = all.where((c) => c.cancelled).length;
    return CampusPage(title: '${Fmt.dayMonth(monday)} to ${Fmt.dayMonth(saturday)}', children: [
      ChoiceBar<int>(options: {_first: _first == 0 ? 'This week' : 'Next week', _first + 1: _first == 0 ? 'Next week' : 'Week after'}, value: _week, onChanged: _go),
      const SizedBox(height: 18),
      GestureDetector(
        onHorizontalDragStart: (_) => _drag = 0,
        onHorizontalDragUpdate: (d) => setState(() => _drag += d.delta.dx * .5),
        onHorizontalDragEnd: (d) {
          final go = _drag.abs() > 40 || d.primaryVelocity!.abs() > 500;
          final by = _drag < 0 ? 1 : -1;
          setState(() => _drag = 0);
          if (go) _go(_week + by);
        },
        onHorizontalDragCancel: () => setState(() => _drag = 0),
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: _drag),
          duration: _drag == 0 ? context.motion(Moves.brisk) : Duration.zero,
          curve: Moves.ease,
          builder: (_, x, child) => Transform.translate(offset: Offset(x, 0), child: child),
          child: Weave(key: ValueKey(_week), monday: monday, days: days, now: now),
        ),
      ),
      const SizedBox(height: 16),
      Text(
        '${Fmt.plural(all.length - off, 'class', 'classes')}${off == 0 ? '' : ', $off cancelled'}. Tap a band to open it.',
        style: T.small.tint(context.hues.inkSoft),
      ),
    ]);
  }
}
