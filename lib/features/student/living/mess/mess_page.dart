import 'package:flutter/physics.dart';
import 'package:flutter/semantics.dart';

import '../../../../core/core.dart';
import 'mess_time.dart';
import 'mess_tray.dart';

/// The meals of the hostel mess for seven days from today. The days lie side by
/// side and follow the finger. Today's meals can be skipped.
class MessPage extends StatefulWidget {
  const MessPage({super.key});

  @override
  State<MessPage> createState() => _MessPageState();
}

class _MessPageState extends State<MessPage> with SingleTickerProviderStateMixin {
  static const _days = 7;

  /// Which day is in view: 0 is today, and 1.5 is halfway between tomorrow and the
  /// day after.
  late final _at = AnimationController.unbounded(vsync: this);
  late final DateTime _first = dateOnly(context.campus.clock.now);
  int _from = 0;

  /// The day that is closest to the middle.
  late final _nearest = ValueNotifier(0);

  @override
  void initState() {
    super.initState();
    _at.addListener(() {
      final near = _at.value.round().clamp(0, _days - 1);
      if (near == _nearest.value) return;
      _nearest.value = near;
      Buzz.tick(context);
    });
  }

  @override
  void dispose() {
    _at.dispose();
    _nearest.dispose();
    super.dispose();
  }

  void _go(int day, [double speed = 0]) {
    final to = day.clamp(0, _days - 1).toDouble();
    if (context.calm) {
      _at.value = to;
    } else {
      _at.animateWith(
        SpringSimulation(
          SpringDescription.withDampingRatio(mass: 1, stiffness: 210, ratio: .92),
          _at.value,
          to,
          speed,
          snapToEnd: true,
        ),
      );
    }
  }

  void _drag(double dx, double width) {
    final past = _at.value < 0 || _at.value > _days - 1;
    _at.value -= dx / width * (past ? .3 : 1);
  }

  void _release(double velocity, double width) {
    final speed = -velocity / width;
    // One day at a time, however hard the flick.
    final goal = (_at.value + speed * .22).round().clamp(_from - 1, _from + 1);
    _go(goal, speed);
  }

  DateTime _day(int i) => DateTime(_first.year, _first.month, _first.day + i);

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    return ValueListenableBuilder(
      valueListenable: _nearest,
      builder: (context, day, _) => CampusPage(
        title: Fmt.day(_day(day), now),
        lead: 'The mess at ${University.hostel}. Swipe for another day.',
        children: [
          DayStrip(
            first: _first,
            value: _day(day),
            count: _days,
            onChanged: (d) => _go(daysBetween(_first, d)),
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, box) {
              // The days are two page margins apart.
              final step = box.maxWidth + Gap.page * 2;
              return Semantics(
                container: true,
                explicitChildNodes: true,
                customSemanticsActions: {
                  if (day < _days - 1)
                    const CustomSemanticsAction(label: 'Next day'): () => _go(day + 1),
                  if (day > 0) const CustomSemanticsAction(label: 'Day before'): () => _go(day - 1),
                },
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onHorizontalDragStart: (_) {
                    _at.stop();
                    _from = _at.value.round().clamp(0, _days - 1);
                  },
                  onHorizontalDragUpdate: (d) => _drag(d.delta.dx, step),
                  onHorizontalDragEnd: (d) => _release(d.velocity.pixelsPerSecond.dx, step),
                  onHorizontalDragCancel: () => _go(_at.value.round()),
                  child: AnimatedBuilder(
                    animation: _at,
                    builder: (context, _) => Stack(
                      clipBehavior: Clip.none,
                      children: [
                        for (var i = 0; i < _days; i++)
                          if ((i - _at.value).abs() < 1 || i == day) _placed(i, day, step, now),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  /// Day [i] in its place. The nearest day sets the height of the page, and the
  /// others do not count for it.
  Widget _placed(int i, int near, double step, DateTime now) {
    final page = Transform.translate(
      key: ValueKey(i),
      offset: Offset((i - _at.value) * step, 0),
      child: _Day(_day(i), now),
    );
    return i == near
        ? page
        : Positioned(
            key: ValueKey('near $i'),
            top: 0,
            left: 0,
            right: 0,
            child: ExcludeSemantics(child: page),
          );
  }
}

class _Day extends StatelessWidget {
  const _Day(this.day, this.now);
  final DateTime day;
  final DateTime now;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final m in Meal.values) ...[
        if (m != Meal.breakfast) Divider(height: 1, thickness: 1, color: context.hues.line),
        _MealRow(m, day, now),
      ],
    ],
  );
}

class _MealRow extends StatelessWidget {
  const _MealRow(this.meal, this.day, this.now);
  final Meal meal;
  final DateTime day;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final canteen = context.watch<CanteenStore>();
    final me = context.me;
    final hour = MessTime.hourOf(now);
    final today = sameDay(day, now);
    final over = today && hour >= meal.to;
    final on = today && meal.servedAt(hour);
    final coming = today ? canteen.coming(meal, me.id) : null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Opacity(
            opacity: over ? .45 : 1,
            child: MessTray(meal.on(day), width: 132, skipped: coming == false),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: meal.label,
                        style: T.lead.size(18).weight(700).tint(over ? h.inkSoft : h.ink),
                      ),
                      TextSpan(
                        text: on ? '  until ${meal.closes}' : '  ${meal.opens}',
                        style: T.small.weight(on ? 650 : 500).tint(on ? h.bloomText : h.inkSoft),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Text(listFood(meal.on(day)), style: T.body.tint(over ? h.inkSoft : h.ink)),
                if (today) ...[
                  const SizedBox(height: 5),
                  Text(
                    over ? 'Served' : '${canteen.headcount(meal)} are coming',
                    style: T.small.tint(h.inkSoft),
                  ),
                ],
                if (today && !over) ...[
                  const SizedBox(height: 8),
                  ChoiceWrap<bool>(
                    options: const {true: 'I’ll eat', false: 'Skip it'},
                    isOn: (yes) => coming == yes,
                    onTap: (yes) => canteen.rsvp(meal, me.id, yes: yes),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
