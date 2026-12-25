import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/services.dart';

import '../../core/core.dart';
import '../wide_frame.dart';
import 'garden_parts.dart';
import 'garden_plan.dart';
import 'opening.dart';

/// Where you choose who to be. One flower fills the screen and turns into the
/// next as you swipe. The first time, a single petal falls and grows into it.
class Garden extends StatefulWidget {
  const Garden({super.key});

  /// Centre and radius of the big flower, so the curtain can start or end on it.
  static (Offset, double) flowerSpot(BuildContext context) => GardenPlan.of(context).flower;

  @override
  State<Garden> createState() => _GardenState();
}

class _GardenState extends State<Garden> with TickerProviderStateMixin {
  static const _roles = Role.values;

  /// The opening is on screen and has not been answered yet.
  late bool _first = !context.session.welcomed;

  /// The opening makes room for the garden.
  bool _unrolling = false;

  late final _pages = PageController(initialPage: _first ? 0 : (context.session.last ?? Role.student).index);
  late final _story = AnimationController(vsync: this, duration: Duration(milliseconds: Story.length.round()));
  late final _enter = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  /// The flower draws itself together before it opens into the app.
  late final _breath = AnimationController(vsync: this, duration: Moves.quick);

  /// The curtain carries the flower from here on.
  bool _gone = false;
  int _near = 0;
  bool _begun = false;

  /// The app has just been opened here. Otherwise the curtain brings the big
  /// flower, and lands it in its place.
  bool _woken = false;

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
    _woken = Ambient.of(context).value < Ambient.restingTime + .5;
    final way = _first ? _story : _enter;
    context.calm ? way.value = 1 : way.forward();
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
    _breath.dispose();
    super.dispose();
  }

  /// A tap beside the button skips to the end of the story, and then goes on.
  void _skip() => _story.value < 1 ? _finish(const Duration(milliseconds: 500)) : _begin();

  void _finish(Duration within) => unawaited(_story.animateTo(1, duration: within, curve: Curves.easeOut).orCancel.catchError((_) {}));

  Future<void> _begin() async {
    if (_story.value < 1) _finish(Moves.quick);
    Buzz.tap(context);
    context.session.finishWelcome();
    setState(() {
      _first = false;
      _unrolling = !context.calm;
    });
    if (!_unrolling) {
      _enter.value = 1;
      return;
    }
    _enter.duration = const Duration(milliseconds: 1500);
    await _enter.forward(from: 0).orCancel.catchError((_) {});
    if (mounted) setState(() => _unrolling = false);
  }

  void _go(int i) {
    if (context.calm) {
      _pages.jumpToPage(i);
    } else {
      final far = (i - _page).abs();
      _pages.animateToPage(i, duration: Duration(milliseconds: (460 + far * 90).clamp(460, 1100).round()), curve: Curves.easeInOutCubic);
    }
  }

  Future<void> _come() async {
    if (_breath.isAnimating) return;
    final role = _roles[_near];
    final travel = LinkScope.maybeOf(context)?.travel;
    if (!context.calm) await _breath.forward(from: 0).orCancel.catchError((_) {});
    if (!mounted) return;
    final (at, r) = Garden.flowerSpot(context);
    if (travel == null) return context.session.enter(role);
    setState(() => _gone = true);
    travel(role, from: at, radius: r * _drawn);
  }

  /// Size of the big flower while it draws itself together.
  double get _drawn => 1 - .07 * Curves.easeOut.transform(_breath.value);

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.2,
        child: AnimatedBuilder(
          animation: Listenable.merge([_pages, _story, _enter, _breath]),
          builder: (context, _) {
            final plan = GardenPlan.of(context);
            final page = _page;
            final i = page.floor().clamp(0, _roles.length - 1), j = math.min(i + 1, _roles.length - 1);
            final a = RoleLook.of(_roles[i]), b = RoleLook.of(_roles[j]);
            final mix = Curves.easeInOut.transform((page - i).clamp(0.0, 1.0));
            final field = Color.lerp(a.field, b.field, mix)!;
            final ink = field.computeLuminance() > .3 ? Hues.slipInk : Colors.white;
            final ms = _story.value * Story.length;
            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: overlayFor(onDark: ink == Colors.white),
              child: Scaffold(
                backgroundColor: field,
                body: Stack(children: [
                  Positioned.fill(child: Opacity(opacity: .5, child: PetalDrift(flower: RoleLook.of(_roles[_near]).flower, count: 7, size: 13))),
                  if (_first || _unrolling) Positioned.fill(child: IgnorePointer(child: Garland(plan: plan, ms: ms, pulled: _enter.value, page: page))),
                  if (!_gone) _flower(plan, page, ms),
                  if (_first || _unrolling) OpeningWords(plan: plan, ms: ms, gone: span(_enter.value, 0, .3), ink: ink),
                  if (_first)
                    Positioned.fill(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        excludeFromSemantics: true,
                        onTap: _skip,
                        // It is a page like the ones that follow, so it can be swiped away too.
                        onHorizontalDragEnd: (d) => (d.primaryVelocity ?? 0) < -120 ? _skip() : null,
                      ),
                    )
                  else
                    ..._garden(plan, page, ink),
                  _button(plan, Color.lerp(a.onField, b.onField, mix)!, ms),
                ]),
              ),
            );
          },
        ),
      );

  Widget _flower(GardenPlan plan, double page, double ms) {
    final (at, r) = plan.flower;
    if (_first) return Positioned.fill(child: IgnorePointer(child: RepaintBoundary(child: CustomPaint(painter: OpeningFlower(ms, plan.opening, Ambient.of(context))))));
    final e = _enter.value;
    final home = _unrolling ? span(e, 0, .75, Curves.easeInOutCubic) : 1.0;
    final (from, small) = plan.opening;
    final centre = Offset.lerp(from, at, home)!, radius = lerpDouble(small, r, home)! * _drawn;
    // Under the curtain it waits, out of sight and without a breeze, until the
    // flower of the curtain has the same size.
    final open = _unrolling ? 1.0 : _woken ? span(e, 0, .8, Curves.easeInOutCubic) : (e < .66 ? 0.0 : 1.0);
    final still = _unrolling ? 0.0 : 1 - span(e, .76, 1);
    return Positioned(
      left: centre.dx - radius,
      top: centre.dy - radius,
      child: Semantics(
        label: '${RoleLook.of(_roles[_near]).flowerName} flower',
        child: RepaintBoundary(
          child: CustomPaint(size: Size.square(radius * 2), painter: TurningFlower(page, Ambient.of(context), open: open, still: math.max(still, _breath.value))),
        ),
      ),
    );
  }

  /// Everything below and above the flower rises into place, or is turned in
  /// like a page when it follows the opening.
  List<Widget> _garden(GardenPlan plan, double page, Color ink) {
    final e = _enter.value, people = context.campus.people;
    final arrive = span(e, .3, 1, Moves.spring), fade = span(e, .3, .7);
    final turned = _unrolling ? 1 - span(e, .1, .62, Moves.calm) : 0.0;
    final pinned = span(e, .74, 1, Moves.spring) * (1 - _breath.value);
    Widget rise(double by, Widget child) => Opacity(opacity: fade, child: Transform.translate(offset: Offset(0, by * (1 - arrive)), child: child));
    final words = PageView.builder(
      controller: _pages,
      itemCount: _roles.length,
      itemBuilder: (context, i) => RolePage(role: _roles[i], person: people.persona(_roles[i]), off: page - i - turned, ink: ink, plan: plan, pinned: pinned, onFlower: _come),
    );
    return [
      // Pages carry the words, and the whole screen can be swiped.
      Positioned.fill(child: _unrolling ? Transform.translate(offset: Offset(plan.size.width * turned, 0), child: words) : rise(46, words)),
      Positioned(
        left: Gap.page,
        right: Gap.page,
        top: plan.pad.top + 10,
        child: IgnorePointer(
          child: rise(
            -20,
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Who are you today?', style: T.title.size(23).tint(ink)),
              const SizedBox(height: 1),
              Text(University.name, style: T.body.weight(500).tint(ink.withValues(alpha: .84))),
            ]),
          ),
        ),
      ),
      if (!_unrolling)
        Positioned(
          left: 0,
          right: 0,
          bottom: plan.stripBottom,
          height: plan.strip,
          child: rise(60, FlowerStrip(plan: plan, page: page, onPick: _go)),
        ),
    ];
  }

  Widget _button(GardenPlan plan, Color fill, double ms) {
    final role = _roles[_near];
    final (shown, up) = _first
        ? (span(ms, Story.button, Story.button + 260), 1 - span(ms, Story.button, Story.length, Moves.spring))
        : _unrolling
            ? (1.0, 0.0)
            : (span(_enter.value, .3, .7), 1 - span(_enter.value, .3, 1, Moves.spring));
    return Positioned(
      key: const ValueKey('button'),
      left: Gap.page,
      right: Gap.page,
      bottom: plan.buttonBottom,
      height: plan.button,
      child: Opacity(
        opacity: shown,
        child: Transform.translate(
          offset: Offset(0, 60 * up),
          child: GardenButton(
            label: _first ? 'Meet them' : 'Enter as ${context.campus.people.persona(role).first}',
            fill: fill,
            ink: RoleLook.of(role).darkOnField ? Hues.slipInk : Colors.white,
            onTap: _first ? _begin : _come,
          ),
        ),
      ),
    );
  }
}
