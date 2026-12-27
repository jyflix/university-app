import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';

import '../../../../core/core.dart';
import '../solid_button.dart';
import '../tones.dart';

/// A call to somebody on campus. It is only acted out: nobody is really rung,
/// and the page says so.
class CallPage extends StatefulWidget {
  const CallPage(this.person, {super.key});
  final Person person;

  @override
  State<CallPage> createState() => _CallPageState();
}

class _CallPageState extends State<CallPage> {
  late final Timer _pickup;
  bool _on = false;

  @override
  void initState() {
    super.initState();
    _pickup = Timer(const Duration(milliseconds: 3200), () {
      if (!mounted) return;
      Buzz.tap(context);
      setState(() => _on = true);
    });
  }

  @override
  void dispose() {
    _pickup.cancel();
    super.dispose();
  }

  /// Leaves a note in the inbox of the other person when the call ends before
  /// they have answered.
  void _hungUp() {
    if (_on) return;
    final me = context.campus.people.byId(context.read<Session>().me.id);
    context.campus.inbox.send(
      to: widget.person.id,
      glyph: InboxGlyph.notice,
      title: '${me.styled} tried to call you',
      body: 'They hung up before you could answer.',
      link: AppLink(LinkKind.write, me.id),
    );
  }

  String get _words => switch (widget.person.role) {
    Role.security => 'Banyan Gate. Tell me where you are.',
    Role.health => 'Neem House, the doctor speaking. What happened?',
    Role.warden => 'Kaveri House. Yes, tell me.',
    Role.cafeteria => 'Kitchen. Quickly, something is on the stove.',
    Role.transport => 'I have stopped the bus. Go on.',
    Role.guardian => 'Hello? Is everything all right?',
    Role.student => 'Hi, one second, I am stepping out of class.',
    _ => 'Hello, ${widget.person.first} speaking.',
  };

  @override
  Widget build(BuildContext context) {
    final p = widget.person;
    final look = RoleLook.of(p.role);
    final fill = roleField(context, p.role);
    final ink = Hues.on(fill);
    final media = MediaQuery.of(context);
    return PopScope(
      onPopInvokedWithResult: (gone, _) => gone ? _hungUp() : null,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: overlayFor(onDark: ink == Colors.white),
        child: Scaffold(
          backgroundColor: fill,
          body: Padding(
            padding: EdgeInsets.fromLTRB(
              Gap.page,
              media.padding.top + 24,
              Gap.page,
              math.max(20, media.padding.bottom),
            ),
            child: Column(
              children: [
                Text(p.styled, textAlign: TextAlign.center, style: T.hero.tint(ink)),
                const SizedBox(height: 5),
                Text(p.title, textAlign: TextAlign.center, style: T.body.tint(ink)),
                const SizedBox(height: 5),
                Text(p.phone, style: T.figure.tint(ink)),
                Expanded(
                  child: Center(
                    child: FittedBox(
                      child: SizedBox.square(
                        dimension: 320,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            if (!_on)
                              Positioned.fill(
                                child: RepaintBoundary(
                                  child: CustomPaint(
                                    painter: _RingPainter(ink, Ambient.of(context)),
                                  ),
                                ),
                              ),
                            TweenAnimationBuilder<double>(
                              tween: Tween(end: _on ? 1 : .34),
                              duration: context.motion(const Duration(milliseconds: 900)),
                              curve: Moves.spring,
                              builder: (_, open, _) =>
                                  Blossom(look.flower, size: 306, open: open, sway: true),
                            ),
                            FaceAvatar.of(p, size: 132, back: fill),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Semantics(
                  liveRegion: true,
                  child: Swap(
                    alignment: Alignment.center,
                    child: Text(
                      _on ? '“$_words”' : 'Ringing',
                      key: ValueKey(_on),
                      textAlign: TextAlign.center,
                      style: T.title.size(22).tint(ink),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'The call is only played on this phone.\nNobody is really rung.',
                  textAlign: TextAlign.center,
                  style: T.small.tint(ink),
                ),
                const SizedBox(height: 20),
                SolidButton(
                  'Hang up',
                  icon: Icons.call_end_rounded,
                  fill: const Color(0xFFB92B20),
                  ink: Colors.white,
                  onTap: () => Navigator.of(context).maybePop(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Rings running out from the face while it rings.
class _RingPainter extends CustomPainter {
  _RingPainter(this.color, this.time) : super(repaint: time);
  final Color color;
  final ValueNotifier<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..style = PaintingStyle.stroke;
    for (var i = 0; i < 3; i++) {
      final t = (time.value * .55 + i / 3) % 1;
      canvas.drawCircle(
        size.center(Offset.zero),
        66 + (size.width / 2 - 66) * t,
        p
          ..strokeWidth = 5 * (1 - t) + 1
          ..color = color.withValues(alpha: .5 * (1 - t)),
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.color != color;
}
