import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../../../core/core.dart';
import '../roles/switch_page.dart';
import '../solid_button.dart';
import '../tones.dart';
import 'card_faces.dart';
import 'gate_mode.dart';
import 'lanyard.dart';
import 'strap_painter.dart';

/// Your campus card, hanging from the top of the screen. Push it and it
/// swings, tap it and it turns over, pull it off the clip and it becomes the
/// large code for the gate. From here you can also switch to another role.
class CardPage extends StatefulWidget {
  const CardPage({super.key});

  @override
  State<CardPage> createState() => _CardPageState();
}

/// The measurements of the hanging card on a given screen: how large it is
/// drawn, how long the strap is, and where the card comes to rest.
class _Hang {
  _Hang(Size size, EdgeInsets pad, double scale) : wide = size.width {
    final room = size.height - pad.top - pad.bottom - 96 - 164 * scale;
    final s = math.min(1.12, math.min((size.width - 84) / cardSize.width, room / cardSize.height));
    zoom = s;
    strap = pad.top + 78 + math.max(0, (room - cardSize.height * s) * .42) + slot;
  }
  final double wide;
  late final double zoom;
  late final double strap;

  static const above = Offset(0, -24);
  Size get card => cardSize * zoom;
  double get slot => cardSlot * zoom;
  double get rod => card.height - slot - 6;
  Offset get anchor => Offset(wide / 2, above.dy);
  Offset get clip => Offset(wide / 2, strap);
  Rect get rest => Offset(wide / 2 - card.width / 2, strap - slot) & card;
}

class _CardPageState extends State<CardPage> with TickerProviderStateMixin {
  final _body = Lanyard();
  late final Ticker _ticker = createTicker(_tick);
  late final _gate = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
    reverseDuration: const Duration(milliseconds: 460),
  );
  Duration _last = Duration.zero;
  _Hang? _hang;
  bool _off = false;
  bool _learned = false;
  int _notch = 0;
  Duration? _since;
  Duration? _until;

  /// The card at the moment it left the clip: its outline, its tilt in radians,
  /// and whether it showed its back.
  (Rect, double, bool) _leftFrom = (Rect.zero, 0, false);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final media = MediaQuery.of(context);
    final hang = _Hang(media.size, media.padding, math.min(1.2, media.textScaler.scale(16) / 16));
    if (_hang != null && hang.strap == _hang!.strap && hang.wide == _hang!.wide) return;
    final first = _hang == null;
    _hang = hang;
    _settle(swing: first && !context.calm ? -.62 : 0);
  }

  void _settle({double swing = 0}) {
    final h = _hang!;
    _body.hang(anchor: h.anchor, strap: h.strap - h.anchor.dy, rod: h.rod, swing: swing);
    if (!context.calm) _wake();
  }

  void _wake() {
    if (_ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  void _tick(Duration at) {
    _body.advance((at - _last).inMicroseconds / 1e6);
    _last = at;
    if (_body.resting) _ticker.stop();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _gate.dispose();
    _body.dispose();
    super.dispose();
  }

  void _grab(DragStartDetails d) {
    _body.grab(d.localPosition);
    _notch = 0;
    _since = _until = d.sourceTimeStamp;
    Buzz.tick(context);
    _wake();
    if (!_learned) setState(() => _learned = true);
  }

  void _drag(DragUpdateDetails d) {
    if (!_body.held) return;
    _body.drag(d.localPosition);
    _until = d.sourceTimeStamp;
    // The phone ticks as the strap stretches, before the clip gives.
    final notch = (_body.strain * 5).floor();
    if (notch > _notch) Buzz.tick(context);
    _notch = notch;
    if (_body.strain >= 1) _unclip();
  }

  void _release(DragEndDetails d) {
    if (!_body.held) return;
    _body.release();
    // A quick flick turns the card. A longer push only makes it swing.
    final v = d.velocity.pixelsPerSecond;
    final quick = _since != null && (_until! - _since!).inMilliseconds < 220;
    if (quick && v.dx.abs() > 500 && v.dx.abs() > v.dy.abs() * 1.4) _turn(v.dx > 0 ? 1 : -1);
  }

  void _turn([int way = 1]) {
    Buzz.tap(context);
    if (context.calm) {
      _body.turnTo(back: !_body.endsOnBack);
    } else {
      _body.flip(way);
      _wake();
    }
    setState(() => _learned = true);
  }

  void _unclip() {
    if (_off) return;
    final h = _hang!;
    Buzz.thud(context);
    _leftFrom = (
      Rect.fromLTWH(
        _body.clip.dx - h.card.width / 2,
        _body.clip.dy - h.slot,
        h.card.width,
        h.card.height,
      ),
      _body.lean,
      _body.showsBack,
    );
    _body.release();
    setState(() => _off = true);
    context.calm ? _gate.value = 1 : _gate.forward(from: 0);
  }

  Future<void> _clipOn() async {
    _leftFrom = (_hang!.rest, 0, _body.endsOnBack);
    context.calm ? _gate.value = 0 : await _gate.reverse().orCancel.catchError((_) {});
    if (!mounted) return;
    Buzz.tap(context);
    setState(() => _off = false);
    _settle(swing: .05);
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final me = context.me;
    final look = RoleLook.of(me.role);
    final wall = roleWall(context, me.role);
    final ink = Hues.on(wall);
    final hang = _hang!;
    return PopScope(
      canPop: !_off,
      onPopInvokedWithResult: (gone, _) {
        if (!gone && _gate.isCompleted) _clipOn();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: overlayFor(onDark: !_off && ink == Colors.white),
        child: Scaffold(
          backgroundColor: wall,
          body: Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _WallPainter(
                    look.flower,
                    Color.lerp(
                      wall,
                      ink == Colors.white ? Colors.black : Colors.white,
                      h.dark ? .16 : .1,
                    )!,
                  ),
                ),
              ),
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: StrapPainter(
                      _body,
                      card: hang.card,
                      slot: hang.slot,
                      ribbon: h.dark
                          ? look.bloomNight
                          : (ink == Colors.white
                                ? const Color(0xFFFFF4E2)
                                : const Color(0xFF2B2236)),
                      print: h.dark ? wall : (ink == Colors.white ? look.bloomText : look.onField),
                      shade: Color.lerp(wall, const Color(0xFF120A1E), h.dark ? .5 : .24)!,
                      flower: look.flower,
                      showCard: !_off,
                    ),
                  ),
                ),
              ),
              if (!_off) Positioned.fill(child: _hanging(me, wall)),
              Positioned.fill(
                child: IgnorePointer(
                  child: RepaintBoundary(
                    child: CustomPaint(painter: ClipPainter(_body, onCard: !_off)),
                  ),
                ),
              ),
              _controls(ink, wall),
              if (_off) _sheet(me),
            ],
          ),
        ),
      ),
    );
  }

  Widget _hanging(Person me, Color wall) {
    final hang = _hang!;
    final front = CardFront(me), back = CardBack(me, people: context.campus.people);
    final flower = RoleLook.of(me.role).flower;
    return AnimatedBuilder(
      animation: _body,
      builder: (context, _) {
        final yaw = _body.yaw;
        final behind = _body.showsBack;
        final facing = behind
            ? yaw - math.pi * (yaw / math.pi).round()
            : yaw - math.pi * 2 * (yaw / math.pi / 2).round();
        final m = Matrix4.translationValues(_body.clip.dx, _body.clip.dy, 0)
          ..multiply(Matrix4.identity()..setEntry(3, 2, .0009))
          ..rotateZ(_body.lean)
          ..rotateY(behind ? yaw + math.pi : yaw)
          ..scaleByDouble(hang.zoom, hang.zoom, 1, 1)
          ..translateByDouble(-cardSize.width / 2, -cardSlot, 0, 1);
        return Align(
          alignment: Alignment.topLeft,
          child: Transform(
            transform: m,
            child: Semantics(
              button: true,
              label: behind
                  ? 'Back of your card. ${me.cardNo}'
                  : 'Your campus card. ${me.styled}, ${me.title}, ${me.cardNo}',
              hint: 'Turns it over',
              onTap: _turn,
              child: SizedBox.fromSize(
                size: cardSize,
                child: CustomPaint(
                  foregroundPainter: CardSheen(facing * .8 + _body.lean, flower, wall),
                  child: RepaintBoundary(child: behind ? back : front),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _controls(Color ink, Color wall) {
    final media = MediaQuery.of(context);
    final h = context.hues;
    final hidden = _off;
    return Positioned.fill(
      child: IgnorePointer(
        ignoring: hidden,
        child: Stack(
          children: [
            // The whole wall takes the drag, so a finger never loses the card.
            Positioned.fill(
              child: ExcludeSemantics(
                child: _CardTouch(
                  card: _cardPath,
                  onTap: _turn,
                  onStart: _grab,
                  onUpdate: _drag,
                  onEnd: _release,
                  onCancel: _body.release,
                ),
              ),
            ),
            Positioned(
              left: 14,
              top: media.padding.top + 6,
              child: RoundButton(
                Icons.arrow_back_rounded,
                label: 'Back',
                onTap: () => Navigator.of(context).maybePop(),
                fill: ink.withValues(alpha: .14),
                ink: ink,
              ),
            ),
            Positioned(
              right: 14,
              top: media.padding.top + 6,
              child: RoundButton(
                Icons.tune_rounded,
                label: 'Settings',
                onTap: () => context.openLink(const AppLink(LinkKind.settings)),
                fill: ink.withValues(alpha: .14),
                ink: ink,
              ),
            ),
            Positioned(
              left: Gap.page,
              right: Gap.page,
              bottom: math.max(16, media.padding.bottom),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // The hint fades while the card is pulled down over it.
                  AnimatedBuilder(
                    animation: _body,
                    builder: (context, hint) =>
                        Opacity(opacity: (1 - _body.strain * 5).clamp(0, 1), child: hint),
                    child: Swap(
                      alignment: Alignment.center,
                      child: Text(
                        _learned
                            ? 'Pull it off the clip to show it at the gate'
                            : 'Push it, or tap to turn it over',
                        key: ValueKey(_learned),
                        textAlign: TextAlign.center,
                        style: T.body.weight(520).tint(ink),
                      ),
                    ),
                  ),
                  const SizedBox(height: 13),
                  SolidButton(
                    'Show at the gate',
                    icon: Icons.qr_code_rounded,
                    onTap: _unclip,
                    fill: h.dark ? h.bloom : const Color(0xFFFFF4E2),
                    ink: h.dark ? h.onBloom : Hues.slipInk,
                  ),
                  const SizedBox(height: 4),
                  Press(
                    onTap: () => context.push(const SwitchPage()),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.switch_account_rounded, size: 20, color: ink),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Switch role',
                              style: T.style(16.5, 660, width: 102, height: 1.2).tint(ink),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Outline of the card where it hangs now, for hit testing.
  Path _cardPath() {
    final hang = _hang!;
    final m = Matrix4.translationValues(_body.clip.dx, _body.clip.dy, 0)..rotateZ(_body.lean);
    return (Path()..addRect(
          Rect.fromLTWH(
            -hang.card.width / 2,
            -hang.slot - 34,
            hang.card.width,
            hang.card.height + 34,
          ),
        ))
        .transform(m.storage);
  }

  /// The loose card growing into the page for the gate.
  Widget _sheet(Person me) {
    final size = MediaQuery.sizeOf(context);
    final gate = GateMode(me, onDone: _clipOn);
    final face = _leftFrom.$3 ? CardBack(me, people: context.campus.people) : CardFront(me);
    return AnimatedBuilder(
      animation: _gate,
      builder: (context, _) {
        final (from, lean, _) = _leftFrom;
        final t = _gate.status == AnimationStatus.reverse
            ? Curves.easeInOutCubic.transform(_gate.value)
            : Moves.calm.transform(_gate.value);
        final r = Rect.lerp(from, Offset.zero & size, t)!;
        final gone = (_gate.value / .26).clamp(0.0, 1.0);
        final show = ((_gate.value - .2) / .36).clamp(0.0, 1.0);
        return Positioned.fromRect(
          rect: r,
          child: Transform.rotate(
            angle: lean * (1 - t),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(lerpDouble(26, 0, t)!),
              child: ColoredBox(
                color: Colors.white,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (gone < 1)
                      Opacity(
                        opacity: 1 - gone,
                        child: FittedBox(
                          fit: BoxFit.fitWidth,
                          alignment: Alignment.topCenter,
                          child: face,
                        ),
                      ),
                    if (show > 0)
                      Opacity(
                        opacity: show,
                        child: FittedBox(
                          fit: BoxFit.cover,
                          child: SizedBox.fromSize(size: size, child: gate),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Takes touches that begin on the card and lets everything else through.
class _CardTouch extends StatelessWidget {
  const _CardTouch({
    required this.card,
    required this.onTap,
    required this.onStart,
    required this.onUpdate,
    required this.onEnd,
    required this.onCancel,
  });
  final Path Function() card;
  final VoidCallback onTap;
  final GestureDragStartCallback onStart;
  final GestureDragUpdateCallback onUpdate;
  final GestureDragEndCallback onEnd;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.deferToChild,
    dragStartBehavior: DragStartBehavior.down,
    onTap: onTap,
    onPanStart: onStart,
    onPanUpdate: onUpdate,
    onPanEnd: onEnd,
    onPanCancel: onCancel,
    child: CustomPaint(size: Size.infinite, painter: _HitPainter(card)),
  );
}

class _HitPainter extends CustomPainter {
  _HitPainter(this.card);
  final Path Function() card;

  @override
  void paint(Canvas canvas, Size size) {}

  @override
  bool hitTest(Offset position) => card().contains(position);

  @override
  bool shouldRepaint(_HitPainter old) => false;
}

/// One huge flower pressed into the wall, a shade away from its colour.
class _WallPainter extends CustomPainter {
  _WallPainter(this.flower, this.color);
  final BlossomSpec flower;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    blossomOutline(
      flower,
      size.width * .78,
      spin: .04,
    ).shift(Offset(size.width * .08, size.height * .86)),
    Paint()..color = color,
  );

  @override
  bool shouldRepaint(_WallPainter old) => old.flower != flower || old.color != color;
}
