import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';

import '../../../core/core.dart';
import '../orders.dart';

/// What holds the stub just now.
enum _By { paper, finger, air, customer }

/// A token as it comes out of the printer. The lower part, with the number on
/// it, is pulled off and flies to whoever is waiting for it. The rest goes on
/// the rail.
class TokenPaper extends StatefulWidget {
  const TokenPaper(
    this.order, {
    super.key,
    this.short = false,
    required this.hand,
    required this.onPrinted,
    required this.onLoose,
    required this.onGiven,
  });
  final Order order;

  /// Whether there is little room. The dishes then stand in one line instead of
  /// one below the other, so that the stub is still on the screen.
  final bool short;

  /// Where the stub goes, on the screen, and how wide it is there.
  final ({Offset at, double wide}) Function() hand;
  final VoidCallback onPrinted;

  /// Called when the stub has come off the paper.
  final VoidCallback onLoose;
  final VoidCallback onGiven;

  @override
  State<TokenPaper> createState() => TokenPaperState();
}

/// Public, so that a button on the page can [give] the stub to the customer as
/// well.
class TokenPaperState extends State<TokenPaper> with TickerProviderStateMixin {
  /// How many pixels the stub is pulled before it tears off.
  static const _holds = 54.0;

  /// How much of [_pull] the paper follows: 1 while a finger pulls, and back to
  /// 0 on a spring when it lets go too early.
  late final _slack = AnimationController.unbounded(vsync: this, value: 1);

  /// Brings the stub up to the finger that tore it off.
  late final _catch = AnimationController(vsync: this, duration: const Duration(milliseconds: 150));
  late final _fly = AnimationController(vsync: this, duration: const Duration(milliseconds: 680));
  late final _rise = AnimationController(vsync: this, duration: const Duration(milliseconds: 360));
  late final _moves = Listenable.merge([_slack, _catch, _fly]);
  final _slot = GlobalKey();
  bool _out = false;
  _By _by = _By.paper;
  Offset _pull = Offset.zero;

  /// The corner that holds longest is the one away from the finger: 1 on the
  /// right, -1 on the left.
  double _corner = 1;

  // The flight to the customer: where it starts, where it ends, how fast it
  // sets off, and how small the stub is at the end.
  ({Offset at, double turn, double size}) _from = (at: Offset.zero, turn: 0, size: 1);
  Offset _to = Offset.zero, _speed = Offset.zero;
  double _small = 1;
  Future<void>? _given;

  RenderBox get _box => _slot.currentContext!.findRenderObject()! as RenderBox;

  @override
  void dispose() {
    for (final c in [_slack, _catch, _fly, _rise]) {
      c.dispose();
    }
    super.dispose();
  }

  void _grab(DragDownDetails d) {
    if (_by != _By.paper || !_out) return;
    _slack.value = 1;
    _pull = Offset.zero;
    _corner = d.localPosition.dx < _box.size.width / 2 ? 1 : -1;
  }

  void _drag(DragUpdateDetails d) {
    if (!_out || _by == _By.air || _by == _By.customer) return;
    setState(() => _pull += d.delta);
    if (_by == _By.paper && _pull.distance >= _holds) _rip();
  }

  void _drop(DragEndDetails d) {
    if (_by == _By.finger) {
      _given ??= _send(d.velocity.pixelsPerSecond);
    } else if (_by == _By.paper) {
      context.calm
          ? _slack.value = 0
          : unawaited(
              _slack.animateWith(
                SpringSimulation(
                  const SpringDescription(mass: 1, stiffness: 460, damping: 24),
                  1,
                  0,
                  0,
                ),
              ),
            );
    }
  }

  void _rip() {
    Buzz.thud(context);
    setState(() => _by = _By.finger);
    context.calm ? _catch.value = 1 : unawaited(_catch.forward(from: 0));
    widget.onLoose();
  }

  /// Tears the stub off, unless a finger has, and sends it to the customer.
  /// Completes when they have it.
  Future<void> give() => _given ??= _give();

  Future<void> _give() async {
    if (_by == _By.paper) {
      _corner = 1;
      _pull = const Offset(-18, _holds);
      if (!context.calm) {
        _slack.value = 0;
        await _slack.animateTo(
          1,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeIn,
        );
        if (!mounted) return;
      }
      _rip();
    }
    await _send(const Offset(0, 260));
  }

  Future<void> _send(Offset speed) async {
    final hand = widget.hand();
    _from = _pose();
    _to = hand.at - _box.localToGlobal(_box.size.center(Offset.zero));
    _small = hand.wide / _box.size.width;
    _speed = speed * math.min(1, 1100 / math.max(1, speed.distance));
    setState(() => _by = _By.air);
    if (!context.calm) await _fly.forward(from: 0);
    if (!mounted) return;
    setState(() => _by = _By.customer);
    Buzz.tap(context);
    widget.onGiven();
  }

  /// Moves the rest of the paper up and away, towards the rail.
  Future<void> lift() async {
    if (context.calm) return;
    Buzz.tick(context);
    await _rise.forward(from: 0);
  }

  /// Where the middle of the stub is, measured from its place on the paper, and
  /// how far it is turned and scaled.
  ({Offset at, double turn, double size}) _pose() => switch (_by) {
    _By.paper => _torn((_pull * _slack.value).distance / _holds),
    _By.finger => () {
      final torn = _torn(1), t = Curves.easeOut.transform(_catch.value);
      return (
        at: Offset.lerp(torn.at, _pull, t)!,
        turn: ui.lerpDouble(torn.turn, (_pull.dx / 700).clamp(-.24, .24), t)!,
        size: 1.0,
      );
    }(),
    _ => _flight(_fly.value),
  };

  /// The stub while it still hangs by one corner, [part] of the way off.
  ({Offset at, double turn, double size}) _torn(double part) {
    final r = part.clamp(0.0, 1.0);
    if (r == 0) return (at: Offset.zero, turn: 0, size: 1);
    final turn = -.1 * r * _corner, c = math.cos(turn), s = math.sin(turn);
    final hold = Offset(_corner * _box.size.width / 2, -_box.size.height / 2);
    return (
      at: hold - Offset(hold.dx * c - hold.dy * s, hold.dx * s + hold.dy * c) + Offset(0, 3 * r),
      turn: turn,
      size: 1,
    );
  }

  /// The stub in the air, [t] from 0 to 1. It leaves with the speed of the
  /// finger, swings round and comes down into the hand from above.
  ({Offset at, double turn, double size}) _flight(double t) {
    final time = _fly.duration!.inMilliseconds / 1000, t2 = t * t, t3 = t2 * t;
    final at =
        _from.at * (2 * t3 - 3 * t2 + 1) +
        _speed * time * (t3 - 2 * t2 + t) +
        _to * (3 * t2 - 2 * t3) +
        const Offset(90, 420) * time * (t3 - t2);
    final shrink = Curves.easeInOut.transform(t);
    return (
      at: at,
      turn: ui.lerpDouble(_from.turn, -.1, shrink)! + math.sin(t * math.pi * 2) * .2 * (1 - t),
      size: math.exp(math.log(_small) * shrink),
    );
  }

  @override
  Widget build(BuildContext context) {
    final paper = MediaQuery.withClampedTextScaling(
      maxScaleFactor: widget.short ? 1 : 1.15,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedBuilder(
            animation: _rise,
            builder: (_, child) => Transform.translate(
              offset: _climb(_rise.value),
              child: Transform.rotate(
                angle: .22 * Curves.easeIn.transform(_rise.value),
                child: child,
              ),
            ),
            child: _Ticket(widget.order, short: widget.short),
          ),
          _stub(),
        ],
      ),
    );
    return _out
        ? paper
        : PrintOut(
            onDone: () => afterFrame(this, () {
              setState(() => _out = true);
              widget.onPrinted();
            }),
            child: paper,
          );
  }

  /// The way of the paper to the rail: a short tug to free it from the printer,
  /// then up and away.
  static Offset _climb(double t) {
    final tug = math.sin(math.min(1, t / .3) * math.pi) * 8,
        up = Curves.easeInCubic.transform(((t - .14) / .86).clamp(0, 1));
    return Offset(70 * up, tug - 640 * up);
  }

  Widget _stub() => Semantics(
    key: _slot,
    button: true,
    enabled: _out && _by == _By.paper,
    label: 'Stub with number ${widget.order.token}',
    hint: 'Tears it off and hands it over',
    onTap: () => unawaited(give()),
    excludeSemantics: true,
    child: RawGestureDetector(
      excludeFromSemantics: true,
      gestures: {
        TapGestureRecognizer: GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
          TapGestureRecognizer.new,
          (r) => r.onTap = _out ? () => unawaited(give()) : null,
        ),
        // A finger on the stub pulls it before the page can scroll.
        PanGestureRecognizer: GestureRecognizerFactoryWithHandlers<PanGestureRecognizer>(
          PanGestureRecognizer.new,
          (r) => r
            ..gestureSettings = const DeviceGestureSettings(touchSlop: 5)
            ..onDown = _grab
            ..onUpdate = _drag
            ..onEnd = _drop
            ..onCancel = () => _slack.value == 1 && _by == _By.paper ? _pull = Offset.zero : null,
        ),
      },
      child: AnimatedBuilder(
        animation: _moves,
        child: _Stub(widget.order),
        builder: (_, child) {
          if (_by == _By.customer) return Opacity(opacity: 0, child: child);
          if (_by == _By.paper && _pull == Offset.zero) return child!;
          final pose = _pose();
          return Transform.translate(
            offset: pose.at,
            child: Transform.rotate(
              angle: pose.turn,
              child: Transform.scale(scale: pose.size, child: child),
            ),
          );
        },
      ),
    ),
  );
}

/// The part for the kitchen: what to make, and what was paid.
class _Ticket extends StatelessWidget {
  const _Ticket(this.order, {required this.short});
  final Order order;
  final bool short;

  /// The most dishes that get a line of their own. With more, the stub would
  /// hang below the screen.
  static const _most = 3;

  @override
  Widget build(BuildContext context) {
    final canteen = context.campus.canteen;
    final lines = [for (final e in order.lines.entries) (canteen.dish(e.key), e.value)],
        more = lines.length - _most;
    return Slip(
      paper: Paper.pink,
      bottom: SlipEdge.cut,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text('${order.token}', style: T.figureLarge.size(40)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.campus.people.find(order.personId)?.name ?? 'Walk-in',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: T.lead.weight(700),
                    ),
                    Text(
                      'Paid at ${Fmt.time(order.placedAt)}',
                      style: T.small.weight(560).tint(Hues.slipInkSoft),
                    ),
                  ],
                ),
              ),
              if (short) Text(Fmt.rupees(order.total), style: T.figure.size(22)),
            ],
          ),
          const SizedBox(height: 4),
          if (short)
            Text(
              [for (final (d, n) in lines) '$n ${dishInside(d)}'].join(', '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: T.body.weight(560),
            )
          else ...[
            for (final (d, n) in more > 1 ? lines.take(_most) : lines)
              SlipLine('$n × ${d.name}', Fmt.rupees(d.price * n)),
            if (more > 1)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Text('and $more more dishes', style: T.body),
              ),
            SlipLine('Total', Fmt.rupees(order.total), strong: true),
          ],
        ],
      ),
    );
  }
}

/// The part for the customer: the number, large.
class _Stub extends StatelessWidget {
  const _Stub(this.order);
  final Order order;

  @override
  Widget build(BuildContext context) => Slip(
    paper: Paper.pink,
    top: SlipEdge.cut,
    bottom: SlipEdge.zigzag,
    padding: const EdgeInsets.fromLTRB(18, 13, 18, 19),
    child: Row(
      children: [
        Text('${order.token}', style: T.figureLarge.size(60)),
        const SizedBox(width: 18),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'We call this number',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: T.lead.weight(700),
              ),
              const SizedBox(height: 6),
              BarStrip('${order.id}-${order.token}', height: 26),
            ],
          ),
        ),
      ],
    ),
  );
}
