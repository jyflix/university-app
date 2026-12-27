import '../../../core/core.dart';
import 'weave.dart';

/// The week as a piece of weaving: a thread for every day, a band for every
/// class. Swipe, or use the switch, to see the week after.
class WeekPage extends StatefulWidget {
  const WeekPage({
    super.key,
    required this.classesOn,
    required this.words,
    required this.onTap,
    this.hint = 'Tap a band to open it.',
  });

  /// The classes of one day, of a section or of a teacher.
  final List<ClassSession> Function(TimetableStore table, DateTime day) classesOn;

  /// The upper and the lower line of text on a band.
  final (String, String) Function(ClassSession c) words;
  final ValueChanged<ClassSession> onTap;
  final String hint;

  @override
  State<WeekPage> createState() => _WeekPageState();
}

class _WeekPageState extends State<WeekPage> {
  /// The week shown, counted from the present one. On a Sunday it starts at 1,
  /// because that week has no more classes.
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
    final days = [
      for (var d = 0; d < 6; d++)
        widget.classesOn(table, DateTime(monday.year, monday.month, monday.day + d)),
    ];
    final all = days.expand((d) => d).toList();
    final off = all.where((c) => c.cancelled).length;
    return CampusPage(
      title: '${Fmt.dayMonth(monday)} to ${Fmt.dayMonth(saturday)}',
      lead:
          '${Fmt.plural(all.length - off, 'class', 'classes')}${off == 0 ? '' : ', $off cancelled'}. ${widget.hint}',
      children: [
        ChoiceBar<int>(
          options: {
            _first: _first == 0 ? 'This week' : 'Next week',
            _first + 1: _first == 0 ? 'Next week' : 'Week after',
          },
          value: _week,
          onChanged: _go,
        ),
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
            child: Weave(
              monday: monday,
              days: days,
              now: now,
              words: widget.words,
              onTap: widget.onTap,
            ),
          ),
        ),
      ],
    );
  }
}
