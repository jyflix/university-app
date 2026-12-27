import 'dart:math' as math;

import '../../../core/core.dart';

/// What a finger wrote. Fast strokes are thin and slow ones thick, as with a
/// real pen.
class PenInk extends ChangeNotifier {
  final Handwriting strokes = [];
  double _length = 0;
  double _wide = 3;
  Duration? _then;

  static const _thick = 4.8, _thin = 1.5;

  bool get blank => strokes.isEmpty;

  /// Whether enough was written to count as a signature and not as a slip of
  /// the thumb.
  bool get signed => _length > 70;

  void begin(Offset at) {
    _wide = 3.2;
    _then = null;
    strokes.add([(at.dx, at.dy, _wide)]);
    notifyListeners();
  }

  void move(Offset at, Duration? when) {
    final stroke = strokes.last;
    final step = (at - Offset(stroke.last.$1, stroke.last.$2)).distance;
    if (step < 1.2) return;
    final then = _then;
    final ms = when == null || then == null
        ? 16.0
        : math.max(1, (when - then).inMicroseconds / 1000);
    _then = when;
    final goal = _thick + (_thin - _thick) * (step / ms / 1.5).clamp(0, 1);
    _wide += (goal - _wide) * .28;
    _length += step;
    stroke.add((at.dx, at.dy, _wide));
    notifyListeners();
  }

  void clear() {
    strokes.clear();
    _length = 0;
    notifyListeners();
  }
}

/// The guardian's line on a slip: write on it with a finger.
class SignLine extends StatelessWidget {
  const SignLine({
    super.key,
    required this.ink,
    required this.dry,
    required this.name,
    required this.auto,
    required this.onAuto,
    this.enabled = true,
  });
  final PenInk ink;

  /// 0 is wet, 1 is dry.
  final Animation<double> dry;
  final String name;

  /// Whether the name is written for the guardian, who does not sign by hand.
  final bool auto;
  final VoidCallback onAuto;
  final bool enabled;

  static const height = 118.0;

  @override
  Widget build(BuildContext context) => Semantics(
    label: auto || ink.signed
        ? 'Signed by $name'
        : 'Line for your signature. Use the button Sign for me to have it written.',
    child: EagerDrag(
      catches: (_) => enabled && !auto,
      onStart: (at) {
        Buzz.tick(context);
        ink.begin(at);
      },
      onMove: (d) => ink.move(d.localPosition, d.sourceTimeStamp),
      child: SizedBox(
        height: height,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0x80FFFFFF),
            borderRadius: BorderRadius.circular(5),
          ),
          child: Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              const Positioned(left: 12, right: 12, bottom: 28, child: DottedRule()),
              Positioned(
                left: 11,
                bottom: 31,
                child: Icon(
                  Icons.close_rounded,
                  size: 17,
                  color: Hues.slipInk.withValues(alpha: .5),
                ),
              ),
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: ink,
                  builder: (context, _) => AnimatedOpacity(
                    opacity: ink.blank && !auto ? 1 : 0,
                    duration: context.motion(Moves.quick),
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(
                          'Sign here with your finger',
                          style: T.body.weight(560).tint(Hues.slipInkSoft),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (auto)
                Positioned(left: 38, bottom: 6, child: _Auto(name, onDone: onAuto))
              else
                Positioned.fill(
                  child: RepaintBoundary(child: CustomPaint(painter: _InkPainter(ink, dry))),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The name, written stroke by stroke as soon as this appears.
class _Auto extends StatefulWidget {
  const _Auto(this.name, {required this.onDone});
  final String name;
  final VoidCallback onDone;

  @override
  State<_Auto> createState() => _AutoState();
}

class _AutoState extends State<_Auto> {
  bool _go = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _go = true);
    });
  }

  @override
  Widget build(BuildContext context) =>
      Signature(widget.name, signed: _go, size: const Size(232, 90), onDone: widget.onDone);
}

class _InkPainter extends CustomPainter {
  _InkPainter(this.ink, this.dry) : super(repaint: Listenable.merge([ink, dry]));
  final PenInk ink;
  final Animation<double> dry;

  @override
  void paint(Canvas canvas, Size size) =>
      paintInk(canvas, ink.strokes, Color.lerp(wetInk, dryInk, dry.value)!);

  @override
  bool shouldRepaint(_InkPainter old) => old.ink != ink;
}
