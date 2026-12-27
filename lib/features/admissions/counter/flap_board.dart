import 'dart:math' as math;

import '../../../core/core.dart';

/// The board over the counter. Its digits are split leaves that fall over one
/// after the other until the right one shows, like at an old railway station.
class FlapBoard extends StatefulWidget {
  const FlapBoard(this.number, {super.key, required this.height, required this.light});
  final int number;
  final double height;
  final IndoorLight light;

  @override
  State<FlapBoard> createState() => _FlapBoardState();
}

class _FlapBoardState extends State<FlapBoard> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, value: 1);
  late int _from = widget.number;
  List<TextPainter> _digits = const [];
  double _painted = 0;

  /// Leaves that the busiest digit has to turn.
  int _turns = 0;

  static String _show(int n) => '$n'.padLeft(2, '0');

  @override
  void didUpdateWidget(FlapBoard old) {
    super.didUpdateWidget(old);
    if (old.number == widget.number) return;
    _from = old.number;
    _turns = _FlapPainter.turnsOf(_show(_from), _show(widget.number)).fold(0, math.max);
    if (context.calm) {
      _c.value = 1;
      return;
    }
    _c
      ..duration = Duration(milliseconds: 260 + 130 * _turns)
      ..forward(from: 0);
  }

  void _print() {
    if (_painted == widget.height) return;
    _forget();
    _painted = widget.height;
    _digits = [
      for (var i = 0; i < 10; i++)
        TextPainter(
          text: TextSpan(
            text: '$i',
            style: T.figureLarge
                .size(widget.height * .72)
                .weight(760)
                .tint(const Color(0xFFFFF1CF)),
          ),
          textDirection: TextDirection.ltr,
        )..layout(),
    ];
  }

  void _forget() {
    for (final d in _digits) {
      d.dispose();
    }
  }

  @override
  void dispose() {
    _forget();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _print();
    final to = _show(widget.number);
    final size = Size(
      to.length * widget.height * .66 + (to.length - 1) * widget.height * .06,
      widget.height,
    );
    return Semantics(
      liveRegion: true,
      label: 'Now serving number ${widget.number}',
      excludeSemantics: true,
      child: RepaintBoundary(
        child: CustomPaint(
          size: size,
          painter: _FlapPainter(
            _c,
            _digits,
            _show(_from).padLeft(to.length, '0'),
            to,
            math.max(1, _turns),
            widget.light,
          ),
        ),
      ),
    );
  }
}

class _FlapPainter extends CustomPainter {
  _FlapPainter(this.run, this.digits, this.from, this.to, this.turns, this.light)
    : super(repaint: run);
  final Animation<double> run;
  final List<TextPainter> digits;
  final String from;
  final String to;
  final int turns;
  final IndoorLight light;

  /// How many leaves each digit turns on the way from [from] to [to]. They only
  /// fall forwards, so a nine goes on to nought.
  static List<int> turnsOf(String from, String to) {
    final a = from.padLeft(to.length, '0');
    return [
      for (var i = 0; i < to.length; i++)
        (int.parse(to[i]) - int.parse(a[a.length - to.length + i])) % 10,
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height, w = h * .66;
    final all = turnsOf(from, to);
    for (var i = 0; i < to.length; i++) {
      final start = int.parse(from[from.length - to.length + i]);
      // Every digit turns at the same pace, so the one with the fewest leaves
      // to turn stops first.
      final way = (run.value * (turns + .6)).clamp(0.0, all[i].toDouble());
      final done = way.floor();
      canvas
        ..save()
        ..translate(i * (w + h * .06), 0);
      _digit(canvas, Size(w, h), (start + done) % 10, (start + done + 1) % 10, way - done);
      canvas.restore();
    }
  }

  void _digit(Canvas canvas, Size size, int now, int next, double fall) {
    final h = size.height;
    final up = Rect.fromLTRB(0, 0, size.width, h / 2), low = Rect.fromLTRB(0, h / 2, size.width, h);
    // Behind the falling leaf the next number is already half visible.
    _half(canvas, size, fall > 0 ? next : now, up, 1);
    _half(canvas, size, now, low, 1);
    if (fall > 0) {
      final a = Curves.easeInQuad.transform(fall) * math.pi;
      final front = a < math.pi / 2;
      canvas
        ..save()
        ..translate(0, h / 2)
        ..transform(
          (Matrix4.identity()
                ..setEntry(3, 2, .9 / h)
                ..rotateX(front ? -a : math.pi - a))
              .storage,
        )
        ..translate(0, -h / 2);
      _half(canvas, size, front ? now : next, front ? up : low, 1 - .35 * math.sin(a));
      canvas.restore();
    }
    canvas
      ..drawRect(
        Rect.fromLTRB(0, h / 2 - h * .012, size.width, h / 2 + h * .012),
        Paint()..color = const Color(0xFF0F0B16),
      )
      ..drawRect(
        Rect.fromLTRB(-h * .012, h * .44, h * .03, h * .56),
        Paint()..color = light.on(const Color(0xFFB98A3C)),
      )
      ..drawRect(
        Rect.fromLTRB(size.width - h * .03, h * .44, size.width + h * .012, h * .56),
        Paint()..color = light.on(const Color(0xFFB98A3C)),
      );
  }

  void _half(Canvas canvas, Size size, int digit, Rect part, double bright) {
    final d = digits[digit];
    canvas
      ..save()
      ..clipRect(part);
    final leaf = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(size.height * .09));
    canvas.drawRRect(
      leaf,
      Paint()
        ..color = Color.lerp(
          const Color(0xFF0F0B16),
          part.top == 0 ? const Color(0xFF342B45) : const Color(0xFF2B2339),
          bright,
        )!,
    );
    d.paint(
      canvas,
      Offset((size.width - d.width) / 2, (size.height - d.height) / 2 + size.height * .02),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FlapPainter old) =>
      old.from != from || old.to != to || old.digits != digits || old.light != light;
}
