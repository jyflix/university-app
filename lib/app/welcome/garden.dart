import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/services.dart';

import '../../core/core.dart';
import '../wide_frame.dart';

/// Where you choose who to be. One flower fills the screen and turns into the
/// next as you swipe. The first time, a single petal falls and grows into it.
class Garden extends StatefulWidget {
  const Garden({super.key});

  /// Centre and radius of the big flower, so the curtain can start or end on it.
  static (Offset, double) flowerSpot(BuildContext context) {
    final media = MediaQuery.of(context);
    return _Plan(media.size, media.padding, media.textScaler.scale(16) / 16).flower;
  }

  @override
  State<Garden> createState() => _GardenState();
}

/// Where everything goes on a given screen. Built from the bottom up, and the
/// flower gets whatever room is left.
class _Plan {
  _Plan(this.size, this.pad, double scale) : scale = math.min(scale, 1.2);
  final Size size;
  final EdgeInsets pad;
  final double scale;

  bool get small => size.height < 700;
  double get button => 58;
  double get buttonBottom => math.max(14, pad.bottom) + (small ? 0 : 8);
  double get stripBottom => buttonBottom + button + (small ? 4 : 12);
  double get strip => small ? 58 : 66;
  double get wordsBottom => stripBottom + strip + (small ? 4 : 12);
  double get words => (small ? 126 : 138) * scale;
  double get top => pad.top + 10 + 50 * scale;

  /// The top of the role's name, which nothing above may cross.
  double get wordsTop => size.height - wordsBottom - words;

  (Offset, double) get flower {
    final room = wordsTop - top;
    final r = math.min(size.width * .47, room * .5);
    return (Offset(size.width * .5, top + room * .5), r);
  }
}

class _GardenState extends State<Garden> with TickerProviderStateMixin {
  static const _roles = Role.values;

  late final _pages = PageController(initialPage: (context.session.last ?? Role.student).index);

  /// The opening: petal, bloom, name. Then [_enter] hands over to the garden.
  late final _story = AnimationController(vsync: this, duration: const Duration(milliseconds: 4200));
  late final _enter = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
  late bool _first = !context.session.welcomed;
  int _near = 0;
  bool _begun = false;

  double get _page => _pages.hasClients && _pages.position.haveDimensions ? _pages.page! : _pages.initialPage.toDouble();

  @override
  void initState() {
    super.initState();
    _near = _pages.initialPage;
    _pages.addListener(_tick);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) WideFrame.look(context, _roles[_near]);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_begun) return;
    _begun = true;
    if (!_first) {
      context.calm ? _enter.value = 1 : _enter.forward();
    } else if (context.calm) {
      _story.value = 1;
    } else {
      _story.forward();
    }
  }

  void _tick() {
    final near = _page.round();
    if (near == _near) return;
    _near = near;
    Buzz.tick(context);
    WideFrame.look(context, _roles[near]);
    setState(() {});
  }

  @override
  void dispose() {
    _pages.dispose();
    _story.dispose();
    _enter.dispose();
    super.dispose();
  }

  void _begin() {
    if (_story.value < 1) {
      // A tap during the story skips to its last frame.
      _story.animateTo(1, duration: const Duration(milliseconds: 500), curve: Curves.easeOut);
      return;
    }
    Buzz.tap(context);
    context.session.finishWelcome();
    setState(() => _first = false);
    context.calm ? _enter.value = 1 : _enter.forward(from: 0);
  }

  void _go(int i) {
    if (context.calm) {
      _pages.jumpToPage(i);
    } else {
      final far = (i - _page).abs();
      _pages.animateToPage(i, duration: Duration(milliseconds: (460 + far * 90).clamp(460, 1100).round()), curve: Curves.easeInOutCubic);
    }
  }

  void _come() {
    final (at, r) = Garden.flowerSpot(context);
    final role = _roles[_near];
    final travel = LinkScope.maybeOf(context)?.travel;
    travel == null ? context.session.enter(role) : travel(role, from: at, radius: r);
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final plan = _Plan(media.size, media.padding, media.textScaler.scale(16) / 16);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: AnimatedBuilder(
        animation: Listenable.merge([_pages, _story, _enter]),
        builder: (context, _) {
          final page = _page;
          final i = page.floor().clamp(0, _roles.length - 1), j = math.min(i + 1, _roles.length - 1);
          final f = (page - i).clamp(0.0, 1.0);
          final a = RoleLook.of(_roles[i]), b = RoleLook.of(_roles[j]);
          final mix = Curves.easeInOut.transform(f);
          final field = Color.lerp(a.field, b.field, mix)!;
          final ink = field.computeLuminance() > .3 ? Hues.slipInk : Colors.white;
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: overlayFor(onDark: ink == Colors.white),
            child: Scaffold(
              backgroundColor: field,
              body: Stack(children: [
                Positioned.fill(child: Opacity(opacity: .5, child: PetalDrift(flower: RoleLook.of(_roles[_near]).flower, count: 7, size: 13))),
                _flower(plan, page),
                if (_first) ..._opening(plan, ink) else ..._garden(plan, page, ink, a, b, mix),
              ]),
            ),
          );
        },
      ),
    );
  }

  Widget _flower(_Plan plan, double page) {
    final (at, r) = plan.flower;
    final s = _story.value;
    // During the opening the flower stands higher and larger.
    final home = _first ? 0.0 : Curves.easeInOutCubicEmphasized.transform(_enter.value);
    final fresh = !_first && _story.value == 0;
    final centre = fresh ? at : Offset.lerp(_openingSpot(plan), at, home)!;
    final radius = fresh ? r : lerpDouble(plan.size.width * .4, r, home)!;
    final open = _first ? Curves.easeInOutCubic.transform(((s - .32) / .34).clamp(0, 1)) : 1.0;
    return Positioned(
      left: centre.dx - radius,
      top: centre.dy - radius,
      child: Semantics(
        label: '${RoleLook.of(_roles[_near]).flowerName} flower',
        child: RepaintBoundary(
          child: CustomPaint(size: Size.square(radius * 2), painter: _TurningFlower(page, open, Ambient.of(context))),
        ),
      ),
    );
  }

  Offset _openingSpot(_Plan plan) => Offset(plan.size.width * .5, plan.size.height * .34);

  // The opening ------------------------------------------------------------

  List<Widget> _opening(_Plan plan, Color ink) {
    final s = _story.value;
    double part(double from, double to, [Curve curve = Curves.easeOut]) => curve.transform(((s - from) / (to - from)).clamp(0, 1));
    final name = part(.58, .84, Moves.spring);
    final line = part(.76, .9);
    final go = part(.84, 1, Moves.spring);
    final wide = plan.size.width - Gap.page * 2;
    return [
      if (s < .36) Positioned.fill(child: CustomPaint(painter: _LonePetal(s / .34, _openingSpot(plan)))),
      Positioned.fill(child: Semantics(label: 'Continue', button: true, child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: _begin))),
      Positioned(
        left: Gap.page,
        right: Gap.page,
        bottom: plan.buttonBottom,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          IgnorePointer(
            child: Opacity(
              opacity: part(.58, .68),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(
                  width: wide,
                  child: FittedBox(
                    alignment: Alignment.centerLeft,
                    child: Text(University.short, style: T.style(80, lerpDouble(240, 790, name)!.clamp(100, 800), width: lerpDouble(75, 116, name)!.clamp(75, 125), height: .92, track: -2.2).tint(ink)),
                  ),
                ),
                const SizedBox(height: 6),
                Text('University, ${University.town}. Since ${University.founded}', style: T.lead.size(17).tint(ink)),
              ]),
            ),
          ),
          SizedBox(height: plan.small ? 14 : 24),
          IgnorePointer(
            child: Opacity(
              opacity: line,
              child: Text('Thirteen people keep this campus in bloom. You can be any of them.', style: T.body.size(18).weight(460).tint(ink.withValues(alpha: .86))),
            ),
          ),
          SizedBox(height: plan.small ? 16 : 28),
          Opacity(
            opacity: part(.84, .92),
            child: Transform.translate(
              offset: Offset(0, 40 * (1 - go)),
              child: _GardenButton(label: 'Meet them', fill: const Color(0xFFDB3515), ink: Colors.white, onTap: _begin),
            ),
          ),
        ]),
      ),
    ];
  }

  // The garden -------------------------------------------------------------

  List<Widget> _garden(_Plan plan, double page, Color ink, RoleLook a, RoleLook b, double mix) {
    final arrive = Moves.spring.transform(((_enter.value - .3) / .7).clamp(0, 1));
    final fade = ((_enter.value - .3) / .4).clamp(0.0, 1.0);
    final people = context.campus.people;
    final fill = Color.lerp(a.onField, b.onField, mix)!;
    final role = _roles[_near];
    Widget rise(double by, Widget child) => Opacity(opacity: fade, child: Transform.translate(offset: Offset(0, by * (1 - arrive)), child: child));

    return [
      // Pages carry the words, and the whole screen can be swiped.
      Positioned.fill(
        child: PageView.builder(
          controller: _pages,
          itemCount: _roles.length,
          itemBuilder: (context, i) => rise(46, _RolePage(role: _roles[i], person: people.persona(_roles[i]), off: page - i, ink: ink, plan: plan)),
        ),
      ),
      Positioned(
        left: Gap.page,
        right: Gap.page,
        top: plan.pad.top + 10,
        child: IgnorePointer(
          child: rise(
            -20,
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Who are you today?', style: T.title.size(23).tint(ink)),
                  const SizedBox(height: 1),
                  Text(University.name, style: T.body.weight(500).tint(ink.withValues(alpha: .84))),
                ]),
              ),
            ]),
          ),
        ),
      ),
      Positioned(
        left: 0,
        right: 0,
        bottom: plan.stripBottom,
        height: plan.strip,
        child: rise(60, _Strip(page: page, ink: ink, onPick: _go)),
      ),
      Positioned(
        left: Gap.page,
        right: Gap.page,
        bottom: plan.buttonBottom,
        height: plan.button,
        child: rise(
          80,
          _GardenButton(
            label: 'Enter as ${people.persona(role).first}',
            fill: fill,
            ink: RoleLook.of(role).darkOnField ? Hues.slipInk : Colors.white,
            onTap: _come,
          ),
        ),
      ),
    ];
  }
}

/// The name of a role, who plays it, and what they do.
class _RolePage extends StatelessWidget {
  const _RolePage({required this.role, required this.person, required this.off, required this.ink, required this.plan});
  final Role role;
  final Person person;

  /// How far this page is from the middle, in pages.
  final double off;
  final Color ink;
  final _Plan plan;

  @override
  Widget build(BuildContext context) {
    final near = (1 - off.abs()).clamp(0.0, 1.0);
    final look = RoleLook.of(role);
    final (at, r) = plan.flower;
    return Stack(children: [
      Positioned(
        right: math.max(12, plan.size.width - at.dx - r * 1.02),
        // Hangs near the lower petals, clear of the name below.
        bottom: plan.size.height - math.min(at.dy + r * .84, plan.wordsTop - 12),
        child: Transform.rotate(
          alignment: Alignment.topLeft,
          angle: .07 - off * .9,
          child: _Label(look),
        ),
      ),
      Positioned(
        left: Gap.page,
        right: Gap.page,
        bottom: plan.wordsBottom,
        height: plan.words,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.end, children: [
          Expanded(
            child: Align(
              alignment: Alignment.bottomLeft,
              child: FittedBox(
                alignment: Alignment.bottomLeft,
                fit: BoxFit.scaleDown,
                child: Text(role.label, maxLines: 1, style: T.style(58, lerpDouble(260, 780, near)!, width: lerpDouble(75, 114, near)!, height: 1, track: -1.6).tint(ink)),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            FaceAvatar.of(person, size: 48),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(person.styled, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.lead.size(18).tint(ink)),
                const SizedBox(height: 1),
                // Always two lines tall, so every name sits at the same height.
                Text('${role.line}\n', maxLines: 2, overflow: TextOverflow.ellipsis, style: T.body.size(16).weight(480).tint(ink.withValues(alpha: .86))),
              ]),
            ),
          ]),
        ]),
      ),
    ]);
  }
}

/// A herbarium label pinned beside the flower.
class _Label extends StatelessWidget {
  const _Label(this.look);
  final RoleLook look;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 176),
        child: Slip(
          paper: Paper.white,
          lift: .7,
          padding: const EdgeInsets.fromLTRB(11, 7, 12, 9),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(look.flowerName, style: T.label.weight(700)),
            Text(look.why, style: T.tiny.tint(Hues.slipInkSoft)),
          ]),
        ),
      );
}

/// All thirteen flowers in a row. The middle one is the one you are on.
class _Strip extends StatelessWidget {
  const _Strip({required this.page, required this.ink, required this.onPick});
  final double page;
  final Color ink;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        const step = 48.0;
        final mid = box.maxWidth / 2;
        return Stack(clipBehavior: Clip.none, children: [
          for (final (i, role) in Role.values.indexed)
            if (((i - page) * step).abs() < mid + step)
              () {
                final near = (1 - (i - page).abs()).clamp(0.0, 1.0);
                final size = lerpDouble(28, 50, Curves.easeOut.transform(near))!;
                return Positioned(
                  left: mid + (i - page) * step - step / 2 + (i - page).clamp(-1.0, 1.0) * 9,
                  top: 0,
                  bottom: 0,
                  width: step,
                  child: Press(
                    onTap: () => onPick(i),
                    give: .82,
                    label: role.label,
                    selected: near > .5,
                    child: Center(
                      child: OverflowBox(
                        maxWidth: 60,
                        maxHeight: 60,
                        child: Transform.rotate(angle: (i - page) * .8, child: Blossom(RoleLook.of(role).flower, size: size)),
                      ),
                    ),
                  ),
                );
              }(),
        ]);
      });
}

class _GardenButton extends StatelessWidget {
  const _GardenButton({required this.label, required this.fill, required this.ink, required this.onTap});
  final String label;
  final Color fill;
  final Color ink;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Press.builder(
        onTap: onTap,
        label: label,
        builder: (context, pressed) => ExcludeSemantics(
          child: DecoratedBox(
            decoration: ShapeDecoration(color: fill, shape: Corners.soft(24)),
            child: SizedBox(
              height: 58,
              width: double.infinity,
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Swap(up: 10, alignment: Alignment.center, child: Text(label, key: ValueKey(label), style: T.style(19, 680 + 80 * pressed, width: 104 + 16 * pressed, height: 1.1).tint(ink))),
                const SizedBox(width: 10),
                Transform.translate(offset: Offset(6 * pressed, 0), child: Icon(Icons.arrow_forward_rounded, color: ink, size: 22)),
              ]),
            ),
          ),
        ),
      );
}

/// Folds up as one role's flower and opens as the next one's.
class _TurningFlower extends CustomPainter {
  _TurningFlower(this.page, this.open, this.time) : super(repaint: time);
  final double page;
  final double open;
  final ValueNotifier<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    if (open <= 0) return;
    final i = page.floor().clamp(0, Role.values.length - 1), j = math.min(i + 1, Role.values.length - 1);
    final f = (page - i).clamp(0.0, 1.0);
    final fold = math.pow(math.sin(math.pi * f), 1.3).toDouble();
    final morph = Curves.easeInOut.transform(((f - .28) / .44).clamp(0, 1));
    final breeze = math.sin(time.value * .6) * .006 + math.sin(time.value * .37 + 1) * .004;
    canvas.translate(size.width / 2, size.height / 2);
    paintBlossom(
      canvas,
      size.width / 2 * (1 - .46 * fold),
      RoleLook.of(Role.values[i]).flower,
      next: morph == 0 ? null : RoleLook.of(Role.values[j]).flower,
      morph: morph,
      open: open * (1 - .62 * fold),
      // A quarter turn a page, so the lopsided aparajita stands upright.
      spin: page * .25 + breeze,
    );
  }

  @override
  bool shouldRepaint(_TurningFlower old) => old.page != page || old.open != open;
}

/// The petal that starts it all: it rocks its way down and lands where the
/// flower will be.
class _LonePetal extends CustomPainter {
  _LonePetal(this.t, this.land);
  final double t;
  final Offset land;

  @override
  void paint(Canvas canvas, Size size) {
    final k = t.clamp(0.0, 1.0);
    final fall = Curves.easeInOutSine.transform(k);
    final rock = math.sin(k * 11) * (1 - k * .75);
    final at = Offset(land.dx + rock * size.width * .24, lerpDouble(-60, land.dy, fall)!);
    final grown = k > .94 ? 1 - (k - .94) / .06 * .5 : 1.0;
    final shape = petalPath(Flowers.gulmohar, 58).shift(const Offset(0, 29));
    canvas
      ..translate(at.dx, at.dy)
      ..rotate(-rock * .9 + .5)
      ..scale(grown, grown * (.55 + .45 * math.cos(k * 9)).abs().clamp(.3, 1))
      ..drawPath(shape, Paint()..color = const Color(0xFFE5391C));
  }

  @override
  bool shouldRepaint(_LonePetal old) => old.t != t;
}
