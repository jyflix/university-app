import 'dart:math' as math;

import '../../../../core/core.dart';

/// One flower for everybody on campus. It is a bud until they say they are
/// safe, then it opens.
class SafeField extends StatefulWidget {
  const SafeField({super.key, required this.safe, required this.me});
  final Set<String> safe;
  final String me;

  @override
  State<SafeField> createState() => _SafeFieldState();
}

class _SafeFieldState extends State<SafeField> {
  late final List<Person> _people = context.campus.people.all.toList();

  /// When the flower of each person opens, by their id, in seconds of [Ambient].
  final Map<String, double> _since = {};

  @override
  Widget build(BuildContext context) {
    final time = Ambient.of(context);
    final first = _since.isEmpty;
    var n = 0;
    for (final p in _people) {
      if (!widget.safe.contains(p.id) || _since.containsKey(p.id)) continue;
      // Those who are safe already open in a quick ripple, your own flower
      // first. Later ones open as they come in.
      _since[p.id] = time.value + (first && p.id != widget.me ? .35 + n++ * .035 : n++ * .12);
    }
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _FieldPainter(
            _people,
            _since,
            widget.me,
            time,
            _since.length,
            still: context.calm,
          ),
        ),
      ),
    );
  }
}

class _FieldPainter extends CustomPainter {
  _FieldPainter(this.people, this.since, this.me, this.time, this.count, {required this.still})
    : super(repaint: time);
  final List<Person> people;
  final Map<String, double> since;
  final String me;
  final ValueNotifier<double> time;
  final int count;
  final bool still;

  @override
  void paint(Canvas canvas, Size size) {
    // The grid that gives the largest flowers.
    var across = 1;
    var cell = 0.0;
    for (var n = 4; n < 30; n++) {
      final c = math.min(size.width / n, size.height / (people.length / n).ceil());
      if (c > cell) (across, cell) = (n, c);
    }
    final left = (size.width - across * cell) / 2;
    final down = (people.length / across).ceil();
    final top = (size.height - down * cell) / 2;
    final bud = Paint()..color = Colors.white.withValues(alpha: .26);
    final petal = Paint();
    for (final (i, p) in people.indexed) {
      final row = i ~/ across;
      final c = Offset(left + (i % across + .5) * cell, top + (row + .5) * cell);
      final at = since[p.id];
      final t = at == null ? 0.0 : (still ? 1.0 : ((time.value - at) / .55).clamp(0.0, 1.0));
      if (t == 0) {
        canvas.drawCircle(c, cell * .1, bud);
        continue;
      }
      final spec = RoleLook.of(p.role).flower;
      final r = cell * (p.id == me ? .54 : .43) * Curves.easeOutBack.transform(t);
      petal.color = spec.edge;
      canvas
        ..save()
        ..translate(c.dx, c.dy)
        ..rotate(i * 1.3 + (1 - t) * 1.4);
      for (var k = 0; k < 5; k++) {
        final a = k * 2 * math.pi / 5;
        canvas.drawCircle(Offset(math.cos(a), math.sin(a)) * r * .56, r * .44, petal);
      }
      canvas
        ..drawCircle(Offset.zero, r * .26, petal..color = const Color(0xFFFFE9A8))
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_FieldPainter old) => old.count != count || old.still != still;
}
