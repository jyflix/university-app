import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';

import '../../../core/core.dart';
import 'stamp_art.dart';

/// The rubber stamp on its ink pad. Take it by the handle, carry it over the
/// slip and let go: it comes down right there. Dropped anywhere else it goes
/// back to its pad.
class StampTool extends StatefulWidget {
  const StampTool({
    super.key,
    required this.lands,
    required this.onHit,
    required this.used,
    this.onPut,
  });

  /// Whether the slip is under this point of the screen.
  final bool Function(Offset at) lands;

  /// Called when the rubber hits the paper, with the point on the screen and
  /// the angle of the print in radians.
  final void Function(Offset at, double angle) onHit;

  /// Whether the slip has its stamp. The tool cannot be taken any more then.
  final bool used;

  /// Called when the stamp is back on its pad after it was used.
  final VoidCallback? onPut;

  /// On a short screen the pad is smaller, so that more of the slip can be
  /// seen. In the hand the stamp always has its full size.
  static double scaleOf(BuildContext context) => MediaQuery.sizeOf(context).height < 700 ? .78 : 1;

  @override
  State<StampTool> createState() => StampToolState();
}

enum _Act { rest, held, down, up, home }

/// Public, so that the button on the page can use the stamp with [stampAt].
class StampToolState extends State<StampTool> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final _frame = ValueNotifier<int>(0);
  Duration _before = Duration.zero;

  _Act _act = _Act.rest;

  /// The middle of the rubber, seen from its place on the pad.
  Offset _at = Offset.zero;
  Offset _speed = Offset.zero;
  double _lift = 0;
  double _liftSpeed = 0;
  double _turn = 0;
  double _goalTurn = 0;
  double _squash = 0;
  double _since = 0;

  /// Where the button sends the stamp, seen from its place on the pad. Null
  /// when a finger holds it.
  Offset? _errand;

  static const _held = 42.0;

  /// The angle of a stamp in the hand, because nobody holds one quite straight.
  static const _hang = -.12;

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  /// Whether the stamp is away from its pad.
  bool get busy => _act != _Act.rest;

  double _small = 1;

  /// The scale of the stamp where it is now. It grows to its full size on the
  /// way from a small pad.
  double get _size => _small + (1 - _small) * math.min(1, _at.distance / 90);

  RenderBox get _box => context.findRenderObject()! as RenderBox;
  Offset _pad(Size size) => Offset(size.width - 66 * _small, size.height - 32 * _small);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _small = StampTool.scaleOf(context);
  }

  void _wake() {
    if (_ticker.isActive) return;
    _before = Duration.zero;
    unawaited(_ticker.start());
  }

  void _take(Offset _) {
    if (widget.used || _act == _Act.down) return;
    Buzz.tap(context);
    _errand = null;
    _act = _Act.held;
    _wake();
  }

  void _move(DragUpdateDetails d) {
    if (_act != _Act.held) return;
    _at += d.delta;
    // The handle trails behind the hand, and the print turns with it.
    _goalTurn = (_goalTurn + d.delta.dx * .022).clamp(-.62, .62);
  }

  void _drop(Offset speed) {
    if (_act != _Act.held) return;
    if (widget.lands(_screen)) {
      _press();
    } else {
      _speed = speed;
      _act = _Act.home;
    }
  }

  Offset get _screen => _box.localToGlobal(_pad(_box.size) + _at);

  void _press() {
    _act = _Act.down;
    _since = 0;
    _liftSpeed = 0;
  }

  /// Stamps without a finger: the stamp goes to the point [screen] on the
  /// screen and comes down there. Does nothing while it is [busy] or already
  /// used.
  void stampAt(Offset screen) {
    if (widget.used || busy) return;
    if (context.calm) {
      Buzz.thud(context);
      widget.onHit(screen, -.12);
      widget.onPut?.call();
      return;
    }
    Buzz.tap(context);
    _errand = _box.globalToLocal(screen) - _pad(_box.size);
    _since = 0;
    _act = _Act.held;
    _wake();
  }

  void _tick(Duration now) {
    final dt = math.min(.032, (now - _before).inMicroseconds / 1e6);
    _before = now;
    _since += dt;
    switch (_act) {
      case _Act.rest:
        _ticker.stop();
      case _Act.held:
        _springLift(_held, 240, 24, dt);
        if (_errand case final goal?) {
          final t = Curves.easeInOutCubic.transform((_since / .46).clamp(0, 1));
          _at = Offset(goal.dx * t, goal.dy * t - math.sin(t * math.pi) * 22);
          _goalTurn = -.16 * math.sin(t * math.pi * .7) - .06;
          if (_since > .5) {
            _errand = null;
            _press();
          }
        } else {
          _goalTurn = _hang + (_goalTurn - _hang) * math.exp(-dt * 1.7);
        }
        _turn += (_goalTurn - _turn) * (1 - math.exp(-dt * 13));
      case _Act.down:
        // Down in a tenth of a second, with weight behind it.
        _liftSpeed -= 5200 * dt;
        _lift = math.max(0, _lift + _liftSpeed * dt);
        if (_lift == 0) {
          _act = _Act.up;
          _since = 0;
          _squash = 1;
          Buzz.thud(context);
          widget.onHit(_screen, _turn);
        }
      case _Act.up:
        _squash = math.max(0, 1 - _since / .16);
        if (_since > .15) _springLift(30, 200, 22, dt);
        if (_since > .42) _act = _Act.home;
        _speed = Offset.zero;
      case _Act.home:
        _squash = 0;
        _speed += (_at * -130 - _speed * 19) * dt;
        _at += _speed * dt;
        final near = _at.distance;
        _springLift(near > 24 ? 26 : 0, 210, 25, dt);
        _goalTurn = 0;
        _turn -= _turn * (1 - math.exp(-dt * 9));
        if (near < .5 && _speed.distance < 6 && _lift < .5) {
          _at = Offset.zero;
          _lift = _turn = 0;
          _act = _Act.rest;
          Buzz.tick(context);
          if (widget.used) widget.onPut?.call();
        }
    }
    _frame.value++;
  }

  void _springLift(double goal, double stiff, double damp, double dt) {
    _liftSpeed += (stiff * (goal - _lift) - damp * _liftSpeed) * dt;
    _lift = math.max(0, _lift + _liftSpeed * dt);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.used ? 'The stamp, back on its pad' : 'The rubber stamp on its ink pad',
    child: SizedBox(
      // The handle ends just below the line above, clear of what is written there.
      height: 142 * _small,
      child: LayoutBuilder(
        builder: (context, box) {
          final pad = _pad(box.biggest);
          return EagerDrag(
            catches: (at) =>
                !widget.used &&
                const Rect.fromLTRB(-52, -118, 58, 34).contains((at - pad) / _small),
            onStart: _take,
            onMove: _move,
            onEnd: _drop,
            child: CustomPaint(size: Size.infinite, painter: _ToolPainter(this, pad, _frame)),
          );
        },
      ),
    ),
  );
}

class _ToolPainter extends CustomPainter {
  _ToolPainter(this.tool, this.pad, Listenable frame) : super(repaint: frame);
  final StampToolState tool;
  final Offset pad;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..translate(pad.dx, pad.dy)
      ..scale(tool._small);
    paintInkPad(canvas, Rect.fromCenter(center: const Offset(0, 2), width: 126, height: 64));
    canvas
      ..restore()
      ..save()
      ..translate(pad.dx + tool._at.dx, pad.dy + tool._at.dy)
      ..scale(tool._size);
    paintStamp(canvas, lift: tool._lift, turn: tool._turn, squash: tool._squash);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ToolPainter old) => old.pad != pad;
}
