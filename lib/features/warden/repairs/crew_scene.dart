import 'dart:math' as math;

import '../../../core/core.dart';
import 'crew_painter.dart';

/// The technicians who are shown in the workshop: the first three on campus.
List<Person> crewOf(Campus c) => c.people.ofRole(Role.facilities).take(3).toList();

/// Where everybody stands in the picture of the workshop. The page also uses it
/// to find out whom a card was dropped on.
class CrewLayout {
  const CrewLayout(this.size, this.clear, this.crew);
  final Size size;
  final double clear;
  final int crew;

  double get floor => size.height - 32;
  double get person => (floor - clear - 26).clamp(84.0, 176.0);
  Offset feet(int i) => Offset(size.width * (crew == 1 ? .4 : (i + .5) / crew - .03), floor + 6);

  /// The hand of person [i] when they reach out for a card.
  Offset hand(int i) => feet(i) + Offset(person * .3, -person * .62);

  /// Where the cards of person [i] hang, and the middle of the front card.
  Rect nail(int i) => Rect.fromLTWH(
    feet(i).dx + person * .36,
    math.max(clear + 16, feet(i).dy - person * .95),
    44,
    48,
  );
  Offset sheet(int i) => nail(i).topCenter + const Offset(0, 22);

  /// The index of the person nearest to a point of the picture, or null above
  /// and below the picture.
  int? at(Offset at) => at.dy > size.height + 6 || at.dy < 0
      ? null
      : (at.dx / size.width * crew).floor().clamp(0, crew - 1);
}

/// The workshop with the crew in it. Each has a nail for the cards they were
/// given.
class CrewScene extends StatelessWidget {
  const CrewScene({super.key, required this.crew, required this.clear, this.reaching});
  final List<Person> crew;
  final double clear;

  /// The index of the person a card is being held out to, or null. They raise
  /// an arm for it.
  final int? reaching;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final l = CrewLayout(box.biggest, clear, crew.length);
      final light = IndoorLight.of(context);
      final jobs = context.watch<JobStore>();
      return Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: CustomPaint(
              painter: CrewPainter(light: light, clear: clear, floor: l.floor, crew: crew.length),
            ),
          ),
          for (final (i, p) in crew.indexed) ...[
            Positioned.fromRect(
              rect: l.nail(i),
              child: _Nail(jobs.assignedTo(p.id).where((j) => j.open).length),
            ),
            SceneFigure(
              p.face,
              key: ValueKey(p.id),
              at: l.feet(i),
              height: l.person,
              seed: stableHash(p.id),
              raise: reaching == i ? .78 : 0,
              label:
                  '${p.first}, ${Fmt.plural(jobs.assignedTo(p.id).where((j) => j.open).length, 'open card')}',
              onTap: () => context.showPerson(p),
            ),
            Positioned(
              left: l.feet(i).dx - 60,
              width: 120,
              top: l.feet(i).dy - 24,
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: Center(child: _Name(p.first, on: reaching == i)),
                ),
              ),
            ),
          ],
        ],
      );
    },
  );
}

class _Name extends StatelessWidget {
  const _Name(this.name, {required this.on});
  final String name;
  final bool on;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.15,
    child: AnimatedContainer(
      duration: context.motion(Moves.quick),
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 5),
      decoration: BoxDecoration(
        color: on ? Paper.canary.day : const Color(0xFFFFF4E2),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(name, style: T.label.size(13.5).tint(Hues.slipInk)),
    ),
  );
}

/// The cards of one person. They swing for a moment when their number changes.
class _Nail extends StatelessWidget {
  const _Nail(this.cards);
  final int cards;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    key: ValueKey(cards),
    tween: Tween(begin: 1, end: 0),
    duration: context.motion(const Duration(milliseconds: 1100)),
    builder: (_, t, child) => Transform.rotate(
      angle: math.sin(t * 13) * .24 * t * t,
      alignment: Alignment.topCenter,
      child: child,
    ),
    child: CustomPaint(painter: NailPainter(cards, IndoorLight.of(context).on(Paper.buff.day))),
  );
}
