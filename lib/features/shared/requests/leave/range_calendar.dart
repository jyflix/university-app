import 'package:flutter/gestures.dart';

import '../../../../core/core.dart';

/// A stretch of days, from the first to the last, both included.
typedef DayRange = ({DateTime from, DateTime to});

/// Counts the days of a [DayRange].
extension DayRangeLength on DayRange {
  int get days => daysBetween(from, to) + 1;
}

/// Five weeks to draw a stretch of days across. Dragging sideways starts it and
/// may then wander down into the next week. Tapping a first and a last day
/// does the same.
class RangeCalendar extends StatefulWidget {
  const RangeCalendar({
    super.key,
    required this.today,
    required this.value,
    required this.onChanged,
    this.marks = const {},
  });
  final DateTime today;
  final DayRange? value;
  final ValueChanged<DayRange> onChanged;

  /// Days that carry a dot, such as days with classes.
  final Set<DateTime> marks;

  @override
  State<RangeCalendar> createState() => _RangeCalendarState();
}

class _RangeCalendarState extends State<RangeCalendar> {
  static const _weeks = 5;
  double get _row => MediaQuery.sizeOf(context).height < 700 ? 44 : 48;
  late final DateTime _first = DateTime(
    widget.today.year,
    widget.today.month,
    widget.today.day - widget.today.weekday + 1,
  );
  DateTime? _anchor;

  DateTime _day(int i) => DateTime(_first.year, _first.month, _first.day + i);
  int _index(DateTime d) => daysBetween(_first, d);
  bool _past(DateTime d) => d.isBefore(widget.today);

  DateTime? _at(Offset o, double width) {
    final i =
        (o.dy / _row).floor().clamp(0, _weeks - 1) * 7 + (o.dx / (width / 7)).floor().clamp(0, 6);
    final d = _day(i);
    return _past(d) ? null : d;
  }

  void _set(DateTime a, DateTime b) {
    final next = b.isBefore(a) ? (from: b, to: a) : (from: a, to: b);
    if (next == widget.value) return;
    Buzz.tick(context);
    widget.onChanged(next);
  }

  void _tap(DateTime d) {
    final v = widget.value;
    v != null && v.days == 1 && d.isAfter(v.from) ? _set(v.from, d) : _set(d, d);
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final v = widget.value;
    return Column(
      children: [
        Row(
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: Center(
                  child: Text(Fmt.weekdayShort(_day(i)), style: T.tiny.tint(h.inkSoft)),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        LayoutBuilder(
          builder: (context, box) {
            final width = box.maxWidth;
            return GestureDetector(
              // The first day is the one under the finger, not where the drag was noticed.
              dragStartBehavior: DragStartBehavior.down,
              onHorizontalDragStart: (d) {
                _anchor = _at(d.localPosition, width);
                if (_anchor case final a?) _set(a, a);
              },
              onHorizontalDragUpdate: (d) {
                if ((_anchor, _at(d.localPosition, width)) case (final a?, final b?)) _set(a, b);
              },
              child: SizedBox(
                height: _weeks * _row,
                child: Stack(
                  children: [
                    if (v != null) ..._bars(v, width / 7, h.bloom),
                    for (var i = 0; i < _weeks * 7; i++)
                      Positioned(
                        left: i % 7 * width / 7,
                        top: i ~/ 7 * _row,
                        width: width / 7,
                        height: _row,
                        child: _cell(context, _day(i), v),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  /// One bar per week. Its ends move like a drop when the range changes.
  List<Widget> _bars(DayRange v, double cell, Color color) => [
    for (var w = 0; w < _weeks; w++)
      if ((_index(v.from).clamp(w * 7, w * 7 + 7), (_index(v.to) + 1).clamp(w * 7, w * 7 + 7))
          case (final a, final b) when b > a)
        AnimatedPositioned(
          key: ValueKey(w),
          duration: context.motion(Moves.quick),
          curve: Moves.ease,
          left: (a - w * 7) * cell + 2,
          top: w * _row + 3,
          width: (b - a) * cell - 4,
          height: _row - 6,
          child: DecoratedBox(
            decoration: ShapeDecoration(color: color, shape: Corners.soft(Corners.control)),
          ),
        ),
  ];

  Widget _cell(BuildContext context, DateTime d, DayRange? v) {
    final h = context.hues;
    final past = _past(d);
    final on = v != null && !d.isBefore(v.from) && !d.isAfter(v.to);
    final today = d == widget.today;
    final ink = on ? h.onBloom : (past ? h.inkFaint.withValues(alpha: .5) : h.ink);
    return Semantics(
      button: !past,
      selected: on,
      label: '${Fmt.date(d)}${widget.marks.contains(d) ? ', classes' : ''}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: past ? null : () => _tap(d),
        child: ExcludeSemantics(
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.15,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (d.day == 1 || d == _first)
                      Text(Fmt.month(d), style: T.tiny.size(11).copyWith(height: 1).tint(ink)),
                    Text(
                      '${d.day}',
                      style: T.figureSmall.size(18).tint(today && !on ? h.bloomText : ink),
                    ),
                    if (d.day == 1) const SizedBox(height: 7),
                  ],
                ),
                if (widget.marks.contains(d) && !past)
                  Positioned(
                    bottom: d.day == 1 ? 4 : 6,
                    child: Container(
                      width: 4.5,
                      height: 4.5,
                      decoration: BoxDecoration(color: ink, shape: BoxShape.circle),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
