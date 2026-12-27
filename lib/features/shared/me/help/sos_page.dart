import 'dart:math' as math;

import 'package:flutter/semantics.dart';

import '../../../../core/core.dart';
import 'alert_page.dart';
import 'call_page.dart';
import 'hold_disc.dart';
import 'where.dart';

/// Help, for shaking hands: one very large button, where you are, and three
/// people to ring. Once it goes off the alert takes the place of this page.
class SosPage extends StatefulWidget {
  const SosPage({super.key});

  @override
  State<SosPage> createState() => _SosPageState();
}

class _SosPageState extends State<SosPage> with SingleTickerProviderStateMixin {
  // Three real seconds, also on phones where animations are switched off.
  late final _hold = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
    animationBehavior: AnimationBehavior.preserve,
  );
  late final _guess = whereIs(context.campus, context.me);
  late String _place = _guess.place.name;
  String? _what;

  /// The open call of this person when they have already raised one, or null.
  late final _open = context.campus.safety.openAlerts
      .where((a) => a.personId == context.me.id)
      .firstOrNull;
  bool _letGo = false;
  final _disc = GlobalKey();
  final _page = GlobalKey();

  static const _whats = ['I am hurt', 'I feel unsafe', 'Someone else is hurt', 'Fire or smoke'];

  @override
  void dispose() {
    _hold.dispose();
    super.dispose();
  }

  void _raise() {
    Buzz.thud(context);
    final a = context.campus.safety.raise(
      personId: context.me.id,
      place: _place,
      what: _what ?? 'Needs help',
    );
    // The page gets the name of the alert, so that news about this alert is not
    // announced on top of it.
    Navigator.of(context).pushReplacement(
      _InPlace(
        settings: RouteSettings(name: '${AppLink(LinkKind.alert, a.id)}'),
        builder: (_) => _Raised(a.id),
      ),
    );
  }

  void _cancelled() {
    setState(() => _letGo = true);
    SemanticsService.sendAnnouncement(
      View.of(context),
      'You let go. Nobody has been told.',
      TextDirection.ltr,
    );
  }

  Offset? _middle() {
    final disc = _disc.currentContext?.findRenderObject() as RenderBox?;
    final page = _page.currentContext?.findRenderObject() as RenderBox?;
    if (disc == null || page == null || !disc.hasSize) return null;
    return disc.localToGlobal(disc.size.center(Offset.zero), ancestor: page);
  }

  @override
  Widget build(BuildContext context) {
    if (_open case final a?) return AlertPage(id: a.id);
    return Scaffold(
      body: Stack(
        key: _page,
        fit: StackFit.expand,
        children: [
          CustomPaint(painter: FloodPainter(_hold, _middle)),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Stack(
                        children: [
                          _Fading(_hold, child: _top(context)),
                          Positioned(
                            left: Gap.page,
                            right: Gap.page,
                            top: 58,
                            child: _Fading(
                              _hold,
                              back: true,
                              child: Text('Keep holding', style: T.hero.tint(Colors.white)),
                            ),
                          ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        child: HoldDisc(
                          key: _disc,
                          hold: _hold,
                          size: math.min(box.maxWidth * .74, math.max(220, box.maxHeight * .37)),
                          onLetGo: _cancelled,
                          onDone: _raise,
                        ),
                      ),
                      _Fading(_hold, child: _Calls()),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _top(BuildContext context) {
    final h = context.hues;
    final told = context.campus.safety.helpersOf(context.me.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
          child: RoundButton(
            Icons.arrow_back_rounded,
            label: 'Back',
            onTap: () => Navigator.of(context).maybePop(),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.page),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(header: true, child: Text('Get help', style: T.hero.tint(h.ink))),
              const SizedBox(height: 6),
              Swap(
                child: Text(
                  _letGo
                      ? 'You let go. Nobody has been told.'
                      : '${Fmt.list(told.map((p) => p.first))} hear it at once.',
                  key: ValueKey(_letGo),
                  style: T.body
                      .size(16)
                      .weight(_letGo ? 640 : 440)
                      .tint(_letGo ? h.bad : h.inkSoft),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                _place == _guess.place.name ? 'Where you are. ${_guess.why}' : 'Where you are',
                style: T.label.tint(h.ink),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        _Chips(
          options: [
            _guess.place.name,
            for (final p in University.places)
              if (p != _guess.place) p.name,
          ],
          isOn: (p) => p == _place,
          onTap: (p) => setState(() => _place = p),
        ),
        const SizedBox(height: 8),
        _Chips(
          options: _whats,
          isOn: (w) => w == _what,
          onTap: (w) => setState(() => _what = _what == w ? null : w),
        ),
      ],
    );
  }
}

/// The route of a page that appears without a transition, in place of the one
/// before it, and leaves like any other page.
class _InPlace extends MaterialPageRoute<void> {
  _InPlace({required super.builder, super.settings});

  @override
  Duration get transitionDuration => Duration.zero;
  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 300);
}

/// The alert, with the red of the held button drawing back from it.
class _Raised extends StatelessWidget {
  const _Raised(this.id);
  final String id;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      AlertPage(id: id),
      IgnorePointer(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: context.motion(const Duration(milliseconds: 900)),
          curve: Curves.easeInOutCubic,
          builder: (_, t, _) => t == 1
              ? const SizedBox.shrink()
              : CustomPaint(size: Size.infinite, painter: _CurtainPainter(t)),
        ),
      ),
    ],
  );
}

/// One row of large choices that runs off the side of the screen.
class _Chips extends StatelessWidget {
  const _Chips({required this.options, required this.isOn, required this.onTap});
  final List<String> options;
  final bool Function(String) isOn;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: Gap.page),
    child: Row(
      children: [
        for (final o in options)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoicePill(o, on: isOn(o), onTap: () => onTap(o)),
          ),
      ],
    ),
  );
}

/// Fades its child out as soon as the button is held, or with [back] fades it
/// in instead.
class _Fading extends StatelessWidget {
  const _Fading(this.hold, {this.back = false, required this.child});
  final Animation<double> hold;
  final bool back;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: hold,
    child: child,
    builder: (context, child) {
      final t = (back ? (hold.value - .19) * 12 : hold.value * 16).clamp(0.0, 1.0);
      return IgnorePointer(
        ignoring: hold.value > 0,
        child: Opacity(opacity: back ? t : 1 - t, child: child),
      );
    },
  );
}

/// Gate, clinic and warden, one tap away.
class _Calls extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final people = context.campus.people;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Gap.page - 6, 0, Gap.page - 6, 12),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (role, name) in const [
                (Role.security, 'Gate'),
                (Role.health, 'Clinic'),
                (Role.warden, 'Warden'),
              ])
                if (people.persona(role) case final p)
                  Expanded(
                    child: Press(
                      onTap: p.id == context.me.id
                          ? null
                          : () =>
                                Navigator.of(context)
                                    .push(MaterialPageRoute<void>(builder: (_) => CallPage(p))),
                      give: .94,
                      label: 'Call the ${name.toLowerCase()}, ${p.styled}',
                      child: Column(
                        children: [
                          SizedBox(
                            width: 62,
                            height: 56,
                            child: Stack(
                              children: [
                                FaceAvatar.of(p, size: 54),
                                Positioned(
                                  right: 0,
                                  bottom: 0,
                                  child: Container(
                                    width: 25,
                                    height: 25,
                                    decoration: BoxDecoration(
                                      color: h.good,
                                      shape: BoxShape.circle,
                                      border: Border.all(color: h.ground, width: 2),
                                    ),
                                    child: Icon(
                                      Icons.call_rounded,
                                      size: 13,
                                      color: Hues.on(h.good),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(name, style: T.label.tint(h.ink)),
                          Text(p.phone, style: T.tiny.tint(h.inkSoft)),
                        ],
                      ),
                    ),
                  ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 3,
            children: [
              for (final line in const ['This campus is made up.', 'In real danger, ring 112.'])
                Text(line, textAlign: TextAlign.center, style: T.small.tint(h.inkSoft)),
            ],
          ),
        ],
      ),
    );
  }
}

/// The red being pulled up like a curtain, with a curved lower edge.
class _CurtainPainter extends CustomPainter {
  _CurtainPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height * (1 - t) - 90 * t;
    final belly = 90 * math.sin(math.min(1, t * 1.6) * math.pi / 2);
    canvas.drawPath(
      Path()
        ..lineTo(size.width, 0)
        ..lineTo(size.width, y)
        ..quadraticBezierTo(size.width / 2, y + belly * 1.6, 0, y)
        ..close(),
      Paint()..color = alarmRed,
    );
  }

  @override
  bool shouldRepaint(_CurtainPainter old) => old.t != t;
}
