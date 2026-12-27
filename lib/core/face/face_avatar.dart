import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../campus/people.dart';
import '../campus/store.dart' show stableHash;
import '../motion/ambient.dart';
import '../motion/motion.dart';

/// A drawn portrait. It blinks now and then, and is not painted again in between.
class FaceAvatar extends StatefulWidget {
  const FaceAvatar(
    this.face, {
    super.key,
    this.size = 44,
    this.seed = 0,
    this.back,
    this.ring,
    this.asleep = false,
    this.radius,
  });

  FaceAvatar.of(
    Person p, {
    super.key,
    this.size = 44,
    this.back,
    this.ring,
    this.asleep = false,
    this.radius,
  }) : face = p.face,
       seed = stableHash(p.id);

  final Face face;
  final double size;

  /// Decides when the face blinks, and the colour behind it if [back] is null.
  final int seed;
  final Color? back;

  /// Coloured outline, for status.
  final Color? ring;

  /// Whether the eyes are closed.
  final bool asleep;

  /// Corner radius. Round when null.
  final double? radius;

  static const backs = [
    Color(0xFFFFD8C2),
    Color(0xFFD9D3FF),
    Color(0xFFCDE9F7),
    Color(0xFFFFE6A8),
    Color(0xFFCFEBD6),
    Color(0xFFF9CFE0),
    Color(0xFFE4E0D0),
  ];

  @override
  State<FaceAvatar> createState() => _FaceAvatarState();
}

class _FaceAvatarState extends State<FaceAvatar> {
  final _lids = ValueNotifier<double>(0);
  ValueNotifier<double>? _time;
  Timer? _next;

  /// When the blink began, in seconds of [_time].
  double _since = 0;
  double get _every => 3.4 + widget.seed % 29 / 10;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _rest();
    _time = Ambient.of(context);
    if (!context.calm && TickerMode.valuesOf(context).enabled) {
      _wait(_every * (widget.seed % 17 + 1) / 18);
    }
  }

  void _wait(double seconds) =>
      _next = Timer(Duration(milliseconds: (seconds * 1000).round()), _blink);

  void _blink() {
    // When the app comes back from the background, the faces should not all
    // blink at once.
    _since = _time!.value + (SchedulerBinding.instance.framesEnabled ? 0 : widget.seed % 23 / 10);
    _time!.addListener(_look);
  }

  void _look() {
    final t = (_time!.value - _since) / .16;
    if (t < 1) {
      _lids.value = math.sin(math.max(0, t) * math.pi);
    } else {
      _rest();
      _wait(_every);
    }
  }

  void _rest() {
    _next?.cancel();
    _time?.removeListener(_look);
    _lids.value = 0;
  }

  @override
  void dispose() {
    _rest();
    _lids.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final back = widget.back ?? FaceAvatar.backs[widget.seed % FaceAvatar.backs.length];
    final picture = ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.square(widget.size),
          painter: _FacePainter(widget.face, back, _lids, widget.asleep, widget.radius),
        ),
      ),
    );
    final ring = widget.ring;
    if (ring == null) return picture;
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: widget.radius == null ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: widget.radius == null ? null : BorderRadius.circular(widget.radius! + 4),
        border: Border.all(color: ring, width: 2.4),
      ),
      child: Padding(padding: const EdgeInsets.all(4), child: picture),
    );
  }
}

class _FacePainter extends CustomPainter {
  _FacePainter(this.face, this.back, this.lids, this.asleep, this.radius) : super(repaint: lids);
  final Face face;
  final Color back;
  final ValueNotifier<double> lids;
  final bool asleep;
  final double? radius;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = Offset.zero & size;
    canvas
      ..save()
      ..clipPath(
        radius == null
            ? (Path()..addOval(frame))
            : (Path()..addRSuperellipse(
                RSuperellipse.fromRectAndRadius(frame, Radius.circular(radius!)),
              )),
      )
      ..drawRect(frame, Paint()..color = back)
      ..scale(size.width / 100);
    paintFace(canvas, face, lids: asleep ? 1 : lids.value, fine: size.width >= 34);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FacePainter old) =>
      old.face != face || old.back != back || old.asleep != asleep || old.radius != radius;
}

const _skins = [
  Color(0xFFF6CFA8),
  Color(0xFFE6B384),
  Color(0xFFCB9163),
  Color(0xFFA96E45),
  Color(0xFF7F4D2F),
];
const _hairs = [Color(0xFF241A20), Color(0xFF4C332B), Color(0xFF938D99)];
const _wears = [
  Color(0xFFDB3515), Color(0xFF1F7A8C), Color(0xFF0F6B6B), Color(0xFF6A3FA0), //
  Color(0xFF2B4C9B), Color(0xFF7B8A3A), Color(0xFFC2447A), Color(0xFFF4F1EA),
];

/// The colour of the skin of [f], for painting whatever else belongs to the
/// same person.
Color skinOf(Face f) => _skins[f.skin % _skins.length];

/// The colour of the hair of [f].
Color hairOf(Face f) => _hairs[f.hairTone % _hairs.length];

/// The colour of the clothes of [f].
Color wearOf(Face f) => _wears[f.wear % _wears.length];

/// Paints a head and shoulders in a 100 by 100 box. [lids] is 0 for open eyes and
/// 1 for closed ones. [body] draws something else in place of the shoulders.
void paintFace(
  Canvas canvas,
  Face f, {
  double lids = 0,
  bool fine = true,
  void Function(Canvas canvas)? body,
}) {
  final p = Paint()..isAntiAlias = true;
  final skin = skinOf(f);
  final shadow = Color.lerp(skin, const Color(0xFF5B1F1F), .22)!;
  final hair = hairOf(f);
  final hairLight = Color.lerp(hair, const Color(0xFFFFFFFF), .12)!;
  final wear = wearOf(f);
  final wearDark = Color.lerp(wear, const Color(0xFF1C1726), .2)!;
  void fill(Color c, Path path) => canvas.drawPath(path, p..color = c);
  void dot(Color c, double x, double y, double r) =>
      canvas.drawCircle(Offset(x, y), r, p..color = c);
  void oval(Color c, double x, double y, double w, double h) =>
      canvas.drawOval(Rect.fromCenter(center: Offset(x, y), width: w, height: h), p..color = c);

  // Hair that falls behind the head.
  switch (f.hair) {
    case Hair.bob:
      fill(
        hair,
        Path()..addRRect(
          RRect.fromLTRBAndCorners(
            27,
            20,
            73,
            70,
            topLeft: const Radius.circular(24),
            topRight: const Radius.circular(24),
            bottomLeft: const Radius.circular(12),
            bottomRight: const Radius.circular(12),
          ),
        ),
      );
    case Hair.long || Hair.braid:
      fill(
        hair,
        Path()..addRRect(
          RRect.fromLTRBAndCorners(
            26,
            20,
            74,
            90,
            topLeft: const Radius.circular(25),
            topRight: const Radius.circular(25),
            bottomLeft: const Radius.circular(8),
            bottomRight: const Radius.circular(8),
          ),
        ),
      );
    case Hair.bun:
      oval(hair, 50, 18, 24, 20);
      oval(hairLight, 47, 15, 8, 4);
    default:
      break;
  }

  // Shoulders, neck.
  final shoulders = Path()
    ..moveTo(6, 104)
    ..cubicTo(8, 84, 26, 80, 39, 76)
    ..lineTo(61, 76)
    ..cubicTo(74, 80, 92, 84, 94, 104)
    ..close();
  if (body != null) {
    body(canvas);
  } else {
    fill(wear, shoulders);
    canvas
      ..save()
      ..clipPath(shoulders);
    fill(wearDark, Path()..addRect(const Rect.fromLTRB(50, 60, 100, 106)));
    canvas.restore();
  }
  fill(
    shadow,
    Path()
      ..moveTo(42, 60)
      ..lineTo(58, 60)
      ..lineTo(58, 76)
      ..quadraticBezierTo(56, 86, 50, 87)
      ..quadraticBezierTo(44, 86, 42, 76)
      ..close(),
  );

  // Head.
  dot(shadow, 32.5, 48, 4.4);
  dot(shadow, 67.5, 48, 4.4);
  final head = Path()
    ..moveTo(33, 42)
    ..cubicTo(33, 28, 41, 24, 50, 24)
    ..cubicTo(59, 24, 67, 28, 67, 42)
    ..cubicTo(67.5, 56, 62, 68, 50, 69)
    ..cubicTo(38, 68, 32.5, 56, 33, 42)
    ..close();
  fill(skin, head);
  canvas
    ..save()
    ..clipPath(head);
  fill(shadow.withValues(alpha: .28), Path()..addRect(const Rect.fromLTRB(50, 20, 70, 72)));
  if (fine) {
    dot(const Color(0xFFE5574A).withValues(alpha: .16), 39.5, 54.5, 4.6);
    dot(const Color(0xFFE5574A).withValues(alpha: .16), 60.5, 54.5, 4.6);
  }
  if (f.beard) {
    fill(
      hair,
      Path()
        ..moveTo(30, 47)
        ..cubicTo(36, 48, 37, 55, 41, 56)
        ..quadraticBezierTo(50, 53, 59, 56)
        ..cubicTo(63, 55, 64, 48, 70, 47)
        ..lineTo(70, 74)
        ..lineTo(30, 74)
        ..close(),
    );
  }
  canvas.restore();

  // Features.
  const inkEye = Color(0xFF2A1C22);
  final open = 1 - lids * .92;
  for (final x in const [42.6, 57.4]) {
    canvas.drawOval(
      Rect.fromCenter(center: Offset(x, 47.5), width: 4.4, height: math.max(.9, 5 * open)),
      p..color = inkEye,
    );
    if (fine && open > .6) dot(const Color(0xFFFFFFFF), x + .9, 46.3, .8);
  }
  final line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..isAntiAlias = true;
  if (fine) {
    line
      ..strokeWidth = 1.7
      ..color = f.hair == Hair.turban || f.hair == Hair.scarf || f.hair == Hair.cap
          ? _hairs[0]
          : hair;
    canvas
      ..drawPath(
        Path()
          ..moveTo(39, 41.6)
          ..quadraticBezierTo(42.6, 39.6, 46, 41.2),
        line,
      )
      ..drawPath(
        Path()
          ..moveTo(54, 41.2)
          ..quadraticBezierTo(57.4, 39.6, 61, 41.6),
        line,
      );
    line
      ..strokeWidth = 1.5
      ..color = shadow;
    canvas.drawPath(
      Path()
        ..moveTo(50.4, 48.5)
        ..quadraticBezierTo(52.4, 53, 49.4, 53.4),
      line,
    );
  }
  if (f.beard) {
    fill(
      hair,
      Path()
        ..moveTo(42, 57.6)
        ..quadraticBezierTo(46, 53.8, 50, 55.6)
        ..quadraticBezierTo(54, 53.8, 58, 57.6)
        ..quadraticBezierTo(50, 58.4, 42, 57.6)
        ..close(),
    );
  }
  line
    ..strokeWidth = 2
    ..color = f.beard ? const Color(0xFFF3C9B5) : const Color(0xFF8E3B34);
  canvas.drawPath(
    Path()
      ..moveTo(45, 59.4)
      ..quadraticBezierTo(50, 63.6, 55, 59.4),
    line,
  );
  if (f.bindi) dot(const Color(0xFFC21F2E), 50, 37.4, 1.7);
  if (f.glasses) {
    line
      ..strokeWidth = 1.7
      ..color = const Color(0xFF33272E);
    canvas
      ..drawRRect(RRect.fromLTRBR(36, 42.6, 48.4, 53, const Radius.circular(4.6)), line)
      ..drawRRect(RRect.fromLTRBR(51.6, 42.6, 64, 53, const Radius.circular(4.6)), line)
      ..drawLine(const Offset(48.4, 46.6), const Offset(51.6, 46.6), line);
  }

  // Hair in front.
  switch (f.hair) {
    case Hair.crop:
      fill(
        hair,
        Path()
          ..moveTo(31.6, 44)
          ..cubicTo(30, 24, 40, 18, 51, 18.6)
          ..cubicTo(62, 18, 70, 25, 68.4, 44)
          ..cubicTo(66.6, 38, 65.6, 35, 62.6, 33.4)
          ..quadraticBezierTo(50, 35.4, 37.4, 33.4)
          ..cubicTo(34.4, 35, 33.4, 38, 31.6, 44)
          ..close(),
      );
    case Hair.side:
      fill(
        hair,
        Path()
          ..moveTo(31.6, 45)
          ..cubicTo(28, 24, 40, 15, 55, 17)
          ..cubicTo(68, 18, 71, 30, 68.4, 45)
          ..cubicTo(67, 38, 65.6, 34, 62, 31)
          ..cubicTo(56, 36, 46, 37, 38, 32.6)
          ..cubicTo(35, 36, 33, 39, 31.6, 45)
          ..close(),
      );
    case Hair.curls:
      for (final (x, y, r) in const [
        (35.0, 34.0, 7.5),
        (37.0, 25.0, 8.5),
        (46.0, 20.0, 9.0),
        (56.0, 20.0, 9.0),
        (64.0, 26.0, 8.5),
        (66.0, 35.0, 7.0),
        (50.0, 26.0, 9.0),
        (43.0, 30.0, 5.0),
        (57.5, 30.0, 5.0),
      ]) {
        dot(hair, x, y, r);
      }
      dot(hairLight, 43, 19, 2.6);
    case Hair.bob || Hair.long || Hair.bun || Hair.braid:
      fill(
        hair,
        Path()
          ..moveTo(31.4, 50)
          ..cubicTo(28, 28, 38, 19, 50, 19)
          ..cubicTo(62, 19, 72, 28, 68.6, 50)
          ..cubicTo(66.6, 42, 62, 34, 51, 28.6)
          ..cubicTo(46, 33, 35, 36, 31.4, 50)
          ..close(),
      );
      if (fine) {
        line
          ..strokeWidth = 1.4
          ..color = hairLight;
        canvas.drawPath(
          Path()
            ..moveTo(37, 31)
            ..quadraticBezierTo(41, 24.6, 47.6, 23.2),
          line,
        );
      }
      if (f.hair == Hair.braid) {
        for (var i = 0; i < 5; i++) {
          oval(i.isEven ? hair : hairLight, 70 + i * .4, 60 + i * 8.5, 11 - i * .8, 10);
        }
        oval(const Color(0xFFDB3515), 71.8, 99, 7, 4);
      }
    case Hair.bald:
      fill(
        hair,
        Path()
          ..addOval(const Rect.fromLTRB(29.6, 38, 35, 52))
          ..addOval(const Rect.fromLTRB(65, 38, 70.4, 52)),
      );
    case Hair.turban:
      final cloth = Color.lerp(wear, const Color(0xFFFFFFFF), .1)!;
      fill(
        cloth,
        Path()
          ..moveTo(29, 40)
          ..cubicTo(22, 14, 40, 8, 51, 8)
          ..cubicTo(64, 8, 78, 15, 71, 40)
          ..cubicTo(66, 32, 58, 29.6, 50, 26)
          ..cubicTo(42, 29.6, 34, 32, 29, 40)
          ..close(),
      );
      line
        ..strokeWidth = 1.5
        ..color = Color.lerp(cloth, const Color(0xFF1C1726), .3)!;
      canvas
        ..drawPath(
          Path()
            ..moveTo(50, 26)
            ..cubicTo(40, 22, 32, 22, 28, 30),
          line,
        )
        ..drawPath(
          Path()
            ..moveTo(50, 26)
            ..cubicTo(60, 22, 68, 22, 72, 30),
          line,
        )
        ..drawPath(
          Path()
            ..moveTo(50, 26)
            ..cubicTo(44, 17, 36, 14, 30, 20),
          line,
        )
        ..drawPath(
          Path()
            ..moveTo(50, 26)
            ..cubicTo(56, 17, 64, 14, 70, 20),
          line,
        )
        ..drawPath(
          Path()
            ..moveTo(50, 26)
            ..cubicTo(49, 18, 48, 12, 46, 9),
          line,
        );
    case Hair.scarf:
      fill(
        wear,
        Path.combine(
          PathOperation.difference,
          Path()
            ..moveTo(26, 46)
            ..cubicTo(24, 20, 38, 14, 50, 14)
            ..cubicTo(62, 14, 76, 20, 74, 46)
            ..cubicTo(74, 66, 72, 78, 66, 86)
            ..lineTo(34, 86)
            ..cubicTo(28, 78, 26, 66, 26, 46)
            ..close(),
          Path()..addOval(const Rect.fromLTRB(35, 27, 65, 69)),
        ),
      );
    case Hair.cap:
      // A cook's cap.
      const white = Color(0xFFFFFFFF);
      const fold = Color(0xFFDAD6E2);
      for (final (x, y, r) in const [(38.0, 18.0, 10.0), (50.0, 13.0, 12.0), (62.0, 18.0, 10.0)]) {
        dot(white, x, y, r);
      }
      fill(white, Path()..addRRect(RRect.fromLTRBR(31, 20, 69, 34, const Radius.circular(4))));
      line
        ..strokeWidth = 1.3
        ..color = fold;
      canvas
        ..drawLine(const Offset(42, 14), const Offset(43, 26), line)
        ..drawLine(const Offset(58, 14), const Offset(57, 26), line)
        ..drawLine(const Offset(32, 27.4), const Offset(68, 27.4), line);
  }
}

/// Overlapping avatars with a count for the rest.
class FaceStack extends StatelessWidget {
  const FaceStack(
    this.people, {
    super.key,
    this.size = 30,
    this.max = 4,
    this.more = 0,
    required this.edge,
  });
  final List<Person> people;
  final double size;
  final int max;

  /// How many people there are beyond the ones listed.
  final int more;

  /// Colour of the surface behind, drawn between faces.
  final Color edge;

  @override
  Widget build(BuildContext context) {
    final shown = people.take(max).toList();
    final rest = people.length - shown.length + more;
    final step = size * .72;
    final n = shown.length + (rest > 0 ? 1 : 0);
    return SizedBox(
      height: size + 4,
      width: n == 0 ? 0 : step * (n - 1) + size + 4 + (rest > 99 ? 8 : 0),
      child: Stack(
        children: [
          for (final (i, p) in shown.indexed)
            Positioned(
              left: i * step,
              child: DecoratedBox(
                decoration: BoxDecoration(shape: BoxShape.circle, color: edge),
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: FaceAvatar.of(p, size: size),
                ),
              ),
            ),
          if (rest > 0)
            Positioned(
              left: shown.length * step,
              child: Container(
                height: size + 4,
                constraints: BoxConstraints(minWidth: size + 4),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                  color: edge.computeLuminance() < .1
                      ? const Color(0xFF4A4060)
                      : const Color(0xFF1C1726),
                  borderRadius: BorderRadius.circular(size),
                  border: Border.all(color: edge, width: 2),
                ),
                child: Text(
                  '+$rest',
                  style: TextStyle(
                    fontFamily: 'Anek',
                    fontSize: size * .4,
                    color: const Color(0xFFFFFFFF),
                    fontVariations: const [FontVariation('wght', 650)],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
