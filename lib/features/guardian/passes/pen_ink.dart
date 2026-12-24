import 'dart:math' as math;

import '../../../core/core.dart';
import '../eager_drag.dart';

/// What a finger wrote. Fast strokes are thin and slow ones thick, as with a
/// real pen.
class PenInk extends ChangeNotifier {
  final List<List<(Offset, double)>> _strokes = [];
  double _length = 0;
  double _wide = 3;
  Duration? _then;

  /// Signatures made since the app was opened, by the slip they are on. Slips
  /// signed earlier show a signature made up from the name.
  static final onSlip = <String, PenInk>{};

  static const _thick = 4.8, _thin = 1.5;

  bool get blank => _strokes.isEmpty;

  /// Long enough to be a name and not a slip of the thumb.
  bool get signed => _length > 70;

  void begin(Offset at) {
    _wide = 3.2;
    _then = null;
    _strokes.add([(at, _wide)]);
    notifyListeners();
  }

  void move(Offset at, Duration? when) {
    final stroke = _strokes.last;
    final step = (at - stroke.last.$1).distance;
    if (step < 1.2) return;
    final then = _then;
    final ms = when == null || then == null ? 16.0 : math.max(1, (when - then).inMicroseconds / 1000);
    _then = when;
    final goal = _thick + (_thin - _thick) * (step / ms / 1.5).clamp(0, 1);
    _wide += (goal - _wide) * .28;
    _length += step;
    stroke.add((at, _wide));
    notifyListeners();
  }

  void clear() {
    _strokes.clear();
    _length = 0;
    notifyListeners();
  }

  Rect get bounds {
    var r = Rect.fromCircle(center: _strokes.first.first.$1, radius: 1);
    for (final s in _strokes) {
      for (final (o, _) in s) {
        r = r.expandToInclude(Rect.fromCircle(center: o, radius: 2));
      }
    }
    return r;
  }

  void paint(Canvas canvas, Color color) {
    final p = Paint()
      ..strokeCap = StrokeCap.round
      ..color = color;
    for (final s in _strokes) {
      if (s.length < 3) {
        canvas.drawCircle(s.first.$1, s.first.$2 * .7, p);
        continue;
      }
      // Curves from middle to middle, in short pieces so the width can change.
      var from = s.first.$1;
      var wide = s.first.$2;
      for (var i = 1; i < s.length - 1; i++) {
        final (bend, w) = s[i];
        final to = (bend + s[i + 1].$1) / 2;
        final n = ((to - from).distance / 3).ceil().clamp(2, 9);
        var last = from;
        for (var k = 1; k <= n; k++) {
          final t = k / n;
          final o = Offset.lerp(Offset.lerp(from, bend, t), Offset.lerp(bend, to, t), t)!;
          canvas.drawLine(last, o, p..strokeWidth = wide + (w - wide) * t);
          last = o;
        }
        from = to;
        wide = w;
      }
      canvas.drawLine(from, s.last.$1, p..strokeWidth = math.max(1, wide * .7));
    }
  }
}

/// The colour ink dries to, and the brighter one it has while wet.
const dryInk = Color(0xFF1B2E8A), wetInk = Color(0xFF2B49D8);

/// The guardian's line on a slip: write on it with a finger.
class SignLine extends StatelessWidget {
  const SignLine({super.key, required this.ink, required this.dry, required this.name, required this.auto, required this.onAuto, this.enabled = true});
  final PenInk ink;

  /// 0 is wet, 1 is dry.
  final Animation<double> dry;
  final String name;

  /// The signature writes itself instead.
  final bool auto;
  final VoidCallback onAuto;
  final bool enabled;

  static const height = 118.0;

  @override
  Widget build(BuildContext context) => Semantics(
        label: auto || ink.signed ? 'Signed by $name' : 'Line for your signature. Use the button Sign for me to have it written.',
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
              decoration: BoxDecoration(color: const Color(0x80FFFFFF), borderRadius: BorderRadius.circular(5)),
              child: Stack(clipBehavior: Clip.hardEdge, children: [
                const Positioned(left: 12, right: 12, bottom: 28, child: DottedRule()),
                Positioned(left: 11, bottom: 31, child: Icon(Icons.close_rounded, size: 17, color: Hues.slipInk.withValues(alpha: .5))),
                Positioned.fill(
                  child: AnimatedBuilder(
                    animation: ink,
                    builder: (context, _) => AnimatedOpacity(
                      opacity: ink.blank && !auto ? 1 : 0,
                      duration: context.motion(Moves.quick),
                      child: Center(child: Padding(padding: const EdgeInsets.only(bottom: 12), child: Text('Sign here with your finger', style: T.body.weight(560).tint(Hues.slipInkSoft)))),
                    ),
                  ),
                ),
                if (auto)
                  Positioned(left: 38, bottom: 6, child: _Auto(name, onDone: onAuto))
                else
                  Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _InkPainter(ink, dry)))),
              ]),
            ),
          ),
        ),
      );
}

/// Starts writing as soon as it is there.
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
  Widget build(BuildContext context) => Signature(widget.name, signed: _go, size: const Size(232, 90), onDone: widget.onDone);
}

class _InkPainter extends CustomPainter {
  _InkPainter(this.ink, this.dry) : super(repaint: Listenable.merge([ink, dry]));
  final PenInk ink;
  final Animation<double> dry;

  @override
  void paint(Canvas canvas, Size size) => ink.paint(canvas, Color.lerp(wetInk, dryInk, dry.value)!);

  @override
  bool shouldRepaint(_InkPainter old) => old.ink != ink;
}

/// Finished ink, scaled to fit a smaller line.
class InkMark extends StatelessWidget {
  const InkMark(this.ink, {super.key, this.size = const Size(132, 44)});
  final PenInk ink;
  final Size size;

  @override
  Widget build(BuildContext context) => CustomPaint(size: size, painter: _MarkPainter(ink));
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.ink);
  final PenInk ink;

  @override
  void paint(Canvas canvas, Size size) {
    if (ink.blank) return;
    final from = ink.bounds;
    final k = math.min(size.width / from.width, size.height / from.height).clamp(0.0, 1.0);
    canvas
      ..save()
      ..translate(0, size.height - from.height * k)
      ..scale(k)
      ..translate(-from.left, -from.top);
    ink.paint(canvas, dryInk);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.ink != ink;
}
