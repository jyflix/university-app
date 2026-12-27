import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../../core/core.dart';

/// Colours of the notebook page that the attendance flower is drawn on, for the
/// light and the dark theme.
class NotebookLook {
  const NotebookLook._(
    this.paper,
    this.grid,
    this.pencil,
    this.pencilSoft,
    this.leaf,
    this.dry,
    this.heart,
  );
  final Color paper;
  final Color grid;
  final Color pencil;
  final Color pencilSoft;
  final Color leaf;

  /// The colour that a petal fades to as it wilts.
  final Color dry;
  final Color heart;

  static const _day = NotebookLook._(
    Color(0xFFEDF1DF),
    Color(0xFF7DA58C),
    Color(0xFF26322D),
    Color(0xFF526058),
    Color(0xFF6FA271),
    Color(0xFFBCAB8C),
    Color(0xFFFFF4D2),
  );
  static const _night = NotebookLook._(
    Color(0xFF1B2B2B),
    Color(0xFF6C9C93),
    Color(0xFFF0F4E6),
    Color(0xFFB4C4B8),
    Color(0xFF3F7059),
    Color(0xFF7B705F),
    Color(0xFFFFEFC2),
  );
  static NotebookLook of(BuildContext context) => context.hues.dark ? _night : _day;
}

/// Where the flower lies on the page. The painter, the labels and the touch
/// handling all use the same numbers. A slot is one of the five places for a
/// petal, counted clockwise from the top.
@immutable
class FlowerPlan {
  const FlowerPlan(this.size, this.center, this.radius, {required this.top, required this.foot});

  /// [top] is where the headline ends, [foot] the height of the part covered at
  /// the bottom. [best] is the highest attendance of all courses, 0 to 1. The
  /// flower is so large that this longest petal fits, however it is turned.
  factory FlowerPlan.fit(
    Size size, {
    required double top,
    required double foot,
    required double best,
  }) {
    final room = size.height - top - foot, longest = _share(best);
    final r = math.min(room / _tall, size.width * .335) / longest;
    return FlowerPlan(
      size,
      Offset(size.width * .54, top + room / 2 - r * longest * (_tall / 2 - _above)),
      r,
      top: top,
      foot: foot,
    );
  }

  /// How far a flower reaches above its heart, and its whole height, measured in
  /// lengths of its longest petal.
  static const _above = .94, _tall = 1.94;

  final Size size;
  final Offset center;
  final double top;
  final double foot;

  /// Length of a petal at full attendance.
  final double radius;

  static const petals = 5;
  static const step = 2 * math.pi / petals;

  /// Rest angle of slot [i], clockwise from straight up. One petal points down
  /// and none points at the headline.
  static double angle(int i) => step * (i + .5);

  /// Length of a petal as a share of [radius]. All rates up to 40% look the same,
  /// so that the differences above are easier to see.
  static double _share(double rate) => .3 + .7 * ((rate - .4) / .6).clamp(0.0, 1.0);
  double length(double rate) => radius * _share(rate);

  /// How wilted a petal is at an attendance of [rate]: 0 from about 75% on, 1 at
  /// 60% and below.
  static double wilt(double rate) => math.pow(((.752 - rate) / .15).clamp(0.0, 1.0), .7).toDouble();

  /// Box of the label for slot [i]: two down the right margin, three down the
  /// left.
  Rect label(int i, Size box) {
    const side = Gap.page;
    final right = size.width - side - box.width;
    final first = top + 4, last = size.height - foot - box.height - 12;
    final (x, k) = switch (i) {
      0 => (right, .06),
      1 => (right, .94),
      2 => (side, 1.0),
      3 => (side, .5),
      _ => (side, 0.0),
    };
    return Offset(x, first + (last - first) * k) & box;
  }

  /// The slot at the point [at], or -1 for the heart, or null for bare paper.
  int? slotAt(Offset at) {
    final d = at - center;
    if (d.distance < radius * .26) return -1;
    if (d.distance > radius * 1.12) return null;
    final a = math.atan2(d.dx, -d.dy) % (2 * math.pi);
    return (a / step).floor() % petals;
  }
}

/// How one petal looks at this moment.
class PetalState {
  const PetalState({
    required this.rate,
    required this.before,
    required this.tone,
    required this.lift,
    required this.open,
  });

  /// The attendance that the petal shows, 0 to 1. In a forecast it is the one to
  /// come.
  final double rate;

  /// Attendance today, drawn in pencil while a forecast is shown.
  final double before;
  final Color tone;

  /// 1 when this petal is held up, 0 at rest, -1 when another one is held up.
  final double lift;

  /// 0 folded away, 1 grown.
  final double open;
}

/// Paints the stem and a gulmohar with one petal per course, with pencil lines
/// to the labels. The page under it is [SquaredPaper].
class FlowerPainter extends CustomPainter {
  FlowerPainter({
    required this.plan,
    required this.look,
    required this.read,
    required this.spin,
    required this.leaders,
    required this.time,
    required Listenable moves,
    required this.labelBox,
    required this.words,
  }) : super(repaint: Listenable.merge([time, moves]));
  final FlowerPlan plan;
  final NotebookLook look;

  /// Gives the petals as they look at this moment. Called for every frame.
  final List<PetalState> Function() read;

  /// Turn of the flower, in radians.
  final double Function() spin;

  /// How far the line to petal `i` is drawn, 0 to 1. The lines disappear while the
  /// flower turns.
  final double Function(int i) leaders;
  final ValueNotifier<double> time;
  final Size labelBox;

  /// Width of the text in each label. The line to the petal starts where it ends.
  final List<double> words;

  @override
  void paint(Canvas canvas, Size size) {
    final petals = read();
    final turn = spin();
    final t = time.value;
    _stem(canvas, size, t);
    _bar(canvas);
    final order = [for (var i = 0; i < petals.length; i++) i]
      ..sort((a, b) => petals[a].lift.compareTo(petals[b].lift));
    for (final i in order) {
      _petal(canvas, petals[i], FlowerPlan.angle(i) + turn, i, t);
    }
    _heart(canvas, turn, t, petals.map((p) => p.open).reduce(math.max));
    _leaders(canvas, petals, turn);
  }

  /// A dashed pencil ring at the attendance every course has to keep.
  void _bar(Canvas canvas) {
    final r = plan.length(University.attendanceBar);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..color = look.pencilSoft.withValues(alpha: .75);
    const n = 44;
    final box = Rect.fromCircle(center: plan.center, radius: r);
    for (var i = 0; i < n; i++) {
      canvas.drawArc(box, i / n * 2 * math.pi, .55 / n * 2 * math.pi, false, p);
    }
    // Between two petals, on the side where the page is empty.
    final name = TextPainter(
      text: TextSpan(
        text: Fmt.percent(University.attendanceBar),
        style: T.tiny.tint(look.pencilSoft),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    name.paint(
      canvas,
      plan.center +
          Offset(
            math.sin(FlowerPlan.step) * r + 7,
            -math.cos(FlowerPlan.step) * r - name.height / 2,
          ),
    );
    name.dispose();
  }

  void _stem(Canvas canvas, Size size, double t) {
    final c = plan.center, r = plan.radius;
    final foot = Offset(c.dx + r * .62, size.height + 6);
    final stem = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * .055
      ..strokeCap = StrokeCap.round
      ..color = look.leaf;
    canvas.drawPath(
      Path()
        ..moveTo(c.dx, c.dy)
        ..quadraticBezierTo(c.dx + r * .2, c.dy + r * .8, foot.dx, foot.dy),
      stem,
    );
    // Feathered leaves, like the tree's own.
    _frond(canvas, Offset(c.dx + r * .3, c.dy + r * .86), 1.75 + math.sin(t * .5) * .02, r * 1.25);
    _frond(
      canvas,
      Offset(c.dx + r * .2, c.dy + r * .7),
      -1.95 + math.sin(t * .45 + 1) * .02,
      r * 1.05,
    );
  }

  void _frond(Canvas canvas, Offset at, double angle, double len) {
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(angle);
    final rib = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = len * .018
      ..strokeCap = StrokeCap.round
      ..color = look.leaf;
    canvas.drawPath(
      Path()
        ..moveTo(0, 0)
        ..quadraticBezierTo(len * .05, -len * .5, 0, -len),
      rib,
    );
    final leaf = Paint()..color = look.leaf.withValues(alpha: .82);
    const pairs = 9;
    for (var i = 1; i <= pairs; i++) {
      final k = i / pairs;
      final y = -len * (.12 + k * .86);
      final long = len * .2 * math.sin(math.pi * (.18 + k * .74));
      final x = len * .1 * k * (1 - k);
      for (final s in const [-1.0, 1.0]) {
        canvas
          ..save()
          ..translate(x, y)
          ..rotate(s * (1.05 - k * .35))
          ..drawOval(Rect.fromLTWH(-long * .17, -long, long * .34, long), leaf)
          ..restore();
      }
    }
    canvas.restore();
  }

  void _petal(Canvas canvas, PetalState p, double angle, int i, double t) {
    if (p.open <= .01) return;
    final up = math.max(0.0, p.lift), back = math.max(0.0, -p.lift);
    final wilt = FlowerPlan.wilt(p.rate);
    final sway = math.sin(t * .8 + i * 1.7) * .022 + math.sin(t * .31) * .015;
    final len = plan.length(p.rate) * p.open * (1 + up * .07);
    final from = plan.center + Offset(math.sin(angle), -math.cos(angle)) * up * plan.radius * .05;

    if ((p.before - p.rate).abs() > .002) {
      final ghost = _Bent(plan.center, plan.length(p.before), angle, FlowerPlan.wilt(p.before), 0);
      canvas.drawPath(
        ghost.outline(),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = look.pencilSoft.withValues(alpha: .6 * (1 - back)),
      );
    }

    final bent = _Bent(from, len, angle, wilt, sway);
    final faded = Color.lerp(p.tone, look.dry, wilt * .62)!;
    final edge = Color.lerp(faded, look.paper, back * .5)!;
    final base = Color.lerp(Color.lerp(faded, look.heart, .42), look.paper, back * .4)!;
    final shape = bent.outline();
    if (up > 0) {
      canvas.drawPath(
        shape.shift(Offset(0, 9 * up)),
        Paint()
          ..color = const Color(0xFF14201C).withValues(alpha: .24 * up)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
      );
    }
    final fill = Paint()
      ..shader = ui.Gradient.radial(
        from,
        math.max(1, len),
        [base, Color.lerp(base, edge, .8)!, edge],
        const [.12, .5, .95],
      );
    canvas
      ..drawPath(shape, fill)
      ..drawPath(
        bent.outline(half: true),
        Paint()
          ..color = Color.lerp(
            edge,
            const Color(0xFF1D1030),
            .4,
          )!.withValues(alpha: .2 * (1 - back * .5)),
      );
    final vein = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.max(.8, len * .011)
      ..color = Color.lerp(
        edge,
        const Color(0xFF1D1030),
        .5,
      )!.withValues(alpha: .42 * (1 - back * .6));
    for (final (side, to) in const [(0.0, .86), (.42, .78), (-.42, .78), (.74, .62), (-.74, .62)]) {
      canvas.drawPath(bent.vein(side, to), vein);
    }
    // A real gulmohar has one spotted petal. Here every course with an
    // attendance of 90% or more has the spots.
    if (p.before >= .9 && wilt == 0) {
      final d = Dice(17);
      final spot = Paint()..color = look.heart.withValues(alpha: .9 * (1 - back * .5));
      for (var k = 0; k < 18; k++) {
        canvas.drawCircle(
          bent.at(.34 + d.unit() * .44, (d.unit() - .5) * 1.1),
          len * (.008 + d.unit() * .013),
          spot,
        );
      }
    }
  }

  void _heart(Canvas canvas, double turn, double t, double open) {
    final c = plan.center, r = plan.radius;
    final thread = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = r * .016
      ..color = const Color(0xFF9C2416);
    final tip = Paint()..color = const Color(0xFFF2B33D);
    for (var i = 0; i < 10; i++) {
      final a = turn + (i + .5) / 10 * 2 * math.pi + math.sin(t * .7 + i) * .02;
      final reach = r * (i.isEven ? .47 : .4) * open;
      final end = c + Offset(math.sin(a), -math.cos(a)) * reach;
      final mid = c + Offset(math.sin(a + .16), -math.cos(a + .16)) * reach * .6;
      canvas
        ..drawPath(
          Path()
            ..moveTo(c.dx, c.dy)
            ..quadraticBezierTo(mid.dx, mid.dy, end.dx, end.dy),
          thread,
        )
        ..drawCircle(end, r * .026, tip);
    }
    canvas
      ..drawCircle(c, r * .245 * open, Paint()..color = const Color(0xFF9C2416))
      ..drawCircle(c, r * .22 * open, Paint()..color = look.heart);
  }

  /// Thin pencil lines from every label to its petal.
  void _leaders(Canvas canvas, List<PetalState> petals, double turn) {
    final slots = (turn / FlowerPlan.step).round();
    for (final (i, p) in petals.indexed) {
      final k = leaders(i);
      if (k <= 0) continue;
      final slot = (i + slots) % FlowerPlan.petals;
      final a = FlowerPlan.angle(i) + turn;
      final bent = _Bent(plan.center, plan.length(p.rate), a, FlowerPlan.wilt(p.rate), 0);
      final box = plan.label(slot, labelBox);
      final left = box.center.dx < plan.center.dx;
      final start = Offset(
        left ? box.left + words[i] + 7 : box.right - words[i] - 7,
        box.center.dy - 10,
      );
      final end = bent.at(.8, 0);
      final path = Path()
        ..moveTo(start.dx, start.dy)
        ..quadraticBezierTo((start.dx + end.dx) / 2, start.dy, end.dx, end.dy);
      final m = path.computeMetrics().first;
      final strength = p.lift < 0 ? 1 + p.lift * .6 : 1.0;
      final line = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = look.pencil.withValues(alpha: .72 * strength);
      canvas.drawPath(m.extractPath(0, m.length * k), line);
      if (k > .95) {
        canvas.drawCircle(end, 2.6, Paint()..color = look.pencil.withValues(alpha: strength));
      }
    }
  }

  @override
  bool shouldRepaint(FlowerPainter old) =>
      old.plan.size != plan.size ||
      old.plan.radius != plan.radius ||
      old.look != look ||
      old.labelBox != labelBox ||
      old.words != words ||
      old.time != time;
}

/// The squared paper of the notebook page.
class SquaredPaper extends CustomPainter {
  const SquaredPaper(this.look);
  final NotebookLook look;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = look.paper);
    const cell = 19.0;
    final thin = Paint()
      ..strokeWidth = 1
      ..color = look.grid.withValues(alpha: .2);
    for (var x = 11.0; x < size.width; x += cell) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), thin);
    }
    for (var y = size.height % cell; y < size.height; y += cell) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), thin);
    }
  }

  @override
  bool shouldRepaint(SquaredPaper old) => old.look != look;
}

/// The shape of a petal that bends down under its own weight as it wilts.
class _Bent {
  _Bent(Offset from, double len, double angle, double wilt, double sway)
    : _wilt = wilt,
      _len = len {
    var hang = (math.pi - angle) % (2 * math.pi);
    if (hang > math.pi) hang -= 2 * math.pi;
    // A petal that already hangs down can only curl.
    final pull = hang.abs() < .2 ? .5 : hang.sign * math.min(1.35, hang.abs());
    _spine = [from];
    _turns = [];
    for (var i = 0; i <= _n; i++) {
      final t = i / _n;
      final a = angle + sway * t + wilt * pull * t * t * 1.15;
      _turns.add(a);
      if (i < _n) _spine.add(_spine.last + Offset(math.sin(a), -math.cos(a)) * len / _n.toDouble());
    }
  }

  static const _n = 14;
  final double _wilt;
  final double _len;
  late final List<Offset> _spine;
  late final List<double> _turns;

  static const _belly = .7, _b = .46;
  static const _a = _b * _belly / (1 - _belly);
  static final _peak = math.pow(_belly, _a) * math.pow(1 - _belly, _b);

  double _half(double t) {
    final k = (t / .5).clamp(0.0, 1.0);
    final neck = .35 + .65 * k * k * (3 - 2 * k);
    return math.pow(t, _a) * math.pow(1 - t, _b) / _peak * neck * _len * (.45 - .11 * _wilt);
  }

  /// The point [t] of the way from the heart to the tip, and [side] of the way
  /// from the middle to the edge: -1 is one edge, 1 the other.
  Offset at(double t, double side) {
    final f = t.clamp(0.0, 1.0) * _n;
    final i = math.min(f.floor(), _n - 1), k = f - i;
    final p = Offset.lerp(_spine[i], _spine[i + 1], k)!;
    final a = _turns[i] + (_turns[i + 1] - _turns[i]) * k;
    final ruffle = t > .4 && side.abs() > .9
        ? (.05 + _wilt * .07) * (t - .4) * (1 - t * .6) * math.sin(t * 31 + side * 1.9) * _len
        : 0.0;
    final w = side * _half(t) + side.sign * ruffle;
    return p + Offset(math.cos(a), math.sin(a)) * w;
  }

  Path outline({bool half = false}) {
    const steps = 26;
    final path = Path()..moveTo(_spine.first.dx, _spine.first.dy);
    double out(int i) => 1 - math.pow(1 - i / steps, 1.9).toDouble();
    for (var i = 1; i <= steps; i++) {
      final p = at(out(i), half ? 0 : -1);
      path.lineTo(p.dx, p.dy);
    }
    for (var i = steps - 1; i > 0; i--) {
      final p = at(out(i), 1);
      path.lineTo(p.dx, p.dy);
    }
    return path..close();
  }

  Path vein(double side, double to) {
    final start = at(.2, side * .5);
    final path = Path()..moveTo(start.dx, start.dy);
    for (var i = 1; i <= 8; i++) {
      final k = i / 8;
      final p = at(.2 + (to - .2) * k, side * (.5 + .5 * k));
      path.lineTo(p.dx, p.dy);
    }
    return path;
  }
}
