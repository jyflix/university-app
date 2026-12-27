import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DragStartBehavior;

import '../../../core/core.dart';
import 'figure_sheet.dart';
import 'heavens.dart';
import 'house_layout.dart';
import 'house_look.dart';
import 'house_motion.dart';
import 'house_painter.dart';
import 'life_painter.dart';
import 'window_painter.dart';

/// Kaveri House from the garden at one hour of the day. Every window is a room
/// and shows who is in it. The view only reports which room was touched: what
/// happens then is up to the page.
class HouseView extends StatefulWidget {
  const HouseView({
    super.key,
    required this.layout,
    required this.hour,
    required this.mood,
    required this.onTap,
    required this.onSweep,
    this.tag,
    this.anyWay = false,
    this.warden,
    this.floor = 0,
    this.peek,
    this.lean,
    this.waved = 0,
    this.hint,
    this.label,
  });

  final HouseLayout layout;
  final double hour;
  final HouseMood mood;
  final ValueChanged<RoomSight> onTap;

  /// Called for each room a finger passes as it runs across the windows.
  final ValueChanged<RoomSight>? onSweep;

  /// What the sign above a touched window says.
  final String Function(RoomSight s)? tag;

  /// Whether a sweep may start in any direction. Leave it off inside a
  /// scrolling page, which needs the vertical ones.
  final bool anyWay;

  /// Whoever makes the evening round, or null when there is none, and the floor
  /// they are on.
  final Person? warden;
  final int floor;

  /// The number of the room whose shutters are pushed open to look in, or null.
  final String? peek;

  /// How far the camera has come to the room [peek], from 0 to 1.
  final Animation<double>? lean;

  /// Everyone at a window hops when this number grows.
  final int waved;

  /// The number of a room whose sign shows by itself once, to say that a finger
  /// on the windows tells who is in.
  final String? hint;

  /// What a screen reader says for the whole picture.
  final String? label;

  @override
  State<HouseView> createState() => _HouseViewState();
}

class _HouseViewState extends State<HouseView> with TickerProviderStateMixin {
  late final _motion = HouseMotion(this);
  late final _waiting = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
    value: widget.mood == HouseMood.round ? 1 : 0,
  );
  final _tag = ValueNotifier<RoomSight?>(null);
  late final AppLifecycleListener _life;
  FigureSheet? _sheet;
  List<Color> _wash = const [];
  Timer? _hide;
  Offset? _finger;
  bool _begun = false;

  @override
  void initState() {
    super.initState();
    // Pictures kept on the graphics card may be gone after a pause.
    _life = AppLifecycleListener(onResume: () => setState(_draw));
    if (widget.hint != null) {
      _hide = Timer(const Duration(milliseconds: 1100), () {
        _tag.value = _motion.sights.where((s) => s.no == widget.hint).firstOrNull;
        _hide = Timer(const Duration(milliseconds: 2600), () => _tag.value = null);
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    context.watch<HostelStore>();
    context.watch<OutpassStore>();
    context.watch<JobStore>();
    _draw();
    _aim(still: context.calm || !_begun);
    _begun = true;
  }

  @override
  void didUpdateWidget(HouseView old) {
    super.didUpdateWidget(old);
    _aim(still: context.calm, before: old.mood);
    if (old.floor != widget.floor && widget.floor > 0) {
      _motion.walkTo(widget.floor, calm: context.calm || old.floor == 0);
    }
    if (old.waved != widget.waved && !context.calm) _motion.wave();
    final wait = widget.mood == HouseMood.round;
    if (wait != (old.mood == HouseMood.round)) {
      context.calm
          ? _waiting.value = wait ? 1 : 0
          : (wait ? _waiting.forward() : _waiting.reverse());
    }
  }

  void _aim({required bool still, HouseMood? before}) {
    final sights = [
      for (final s in sightsOf(context.campus, widget.mood)) s.no == widget.peek ? s.opened : s,
    ];
    double Function(RoomSight)? wait;
    if (before != null && before != widget.mood) {
      // Lights out from the ground up; shutters close from the roof down.
      wait = widget.mood == HouseMood.asleep
          ? (s) => .25 + (s.floor - 1) * .42 + (s.index * 29 % 8) * .035
          : (s) => (HostelStore.floors - s.floor) * .09 + (s.index * 29 % 8) * .02;
    }
    _motion.aim(sights, calm: still, wait: wait);
  }

  void _draw() {
    final people = context.campus.hostel.residents;
    _sheet?.dispose();
    _sheet = FigureSheet([...people, ?widget.warden], FigureSheet.sharp(context));
    final top = [
      for (final p in people)
        if (p.room!.startsWith('5')) wearOf(p.face),
    ];
    _wash = [for (var i = 0; i < math.min(7, top.length); i++) top[i * 2 % top.length]];
  }

  @override
  void dispose() {
    _life.dispose();
    _hide?.cancel();
    _motion.dispose();
    _waiting.dispose();
    _sheet?.dispose();
    _tag.dispose();
    super.dispose();
  }

  RoomSight? _at(Offset p) {
    final hit = widget.layout.roomAt(p);
    return hit == null
        ? null
        : _motion.sights.where((s) => s.floor == hit.$1 && s.index == hit.$2).firstOrNull;
  }

  void _show(RoomSight s) {
    _hide?.cancel();
    _tag.value = s;
  }

  void _fade() {
    _hide?.cancel();
    _hide = Timer(const Duration(milliseconds: 900), () => _tag.value = null);
  }

  void _pass(Offset at) {
    final s = _at(at);
    if (s == null || s.no == _tag.value?.no) return;
    Buzz.tick(context);
    widget.onSweep?.call(s);
    _show(s);
  }

  void _start(Offset at) {
    _finger = at;
    _tag.value = null;
    _pass(at);
  }

  /// A quick finger skips over windows, so everything in between counts.
  void _move(Offset at) {
    final from = _finger ?? at;
    final steps = math.max(1, ((at - from).distance / 12).ceil());
    for (var i = 1; i <= steps; i++) {
      _pass(Offset.lerp(from, at, i / steps)!);
    }
    _finger = at;
  }

  void _tap(Offset at) {
    final s = _at(at);
    if (s == null) return;
    _hide?.cancel();
    if (widget.anyWay) {
      _show(s);
      _fade();
    } else {
      _tag.value = null;
    }
    widget.onTap(s);
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.layout;
    final dim = context.hues.dark ? .22 : 0.0;
    final tone = SkyTone.at(widget.hour, dim: dim);
    final time = Ambient.of(context);
    return Semantics(
      label: widget.label,
      image: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        // The window under the finger counts too, not only the next one.
        dragStartBehavior: DragStartBehavior.down,
        onTapUp: (d) => _tap(d.localPosition),
        onPanStart: widget.anyWay ? (d) => _start(d.localPosition) : null,
        onPanUpdate: widget.anyWay ? (d) => _move(d.localPosition) : null,
        onPanEnd: widget.anyWay ? (_) => _fade() : null,
        onHorizontalDragStart: widget.anyWay ? null : (d) => _start(d.localPosition),
        onHorizontalDragUpdate: widget.anyWay ? null : (d) => _move(d.localPosition),
        onHorizontalDragEnd: widget.anyWay ? null : (_) => _fade(),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Sky(
              hour: widget.hour,
              dim: dim,
              sun: false,
              horizon: (l.ground / l.size.height).clamp(.4, .95),
              clouds: 5,
              seed: 11,
            ),
            TweenAnimationBuilder<double>(
              // The moon waits behind the roof until roll call is closed.
              tween: Tween(end: widget.mood == HouseMood.round ? 0 : 1),
              duration: context.motion(
                Duration(milliseconds: widget.mood == HouseMood.round ? 900 : 3200),
              ),
              curve: Curves.easeInOutCubic,
              builder: (_, up, _) => CustomPaint(
                painter: HeavensPainter(hour: widget.hour, tone: tone, layout: l, moon: up),
              ),
            ),
            RepaintBoundary(child: CustomPaint(painter: HousePainter(l, tone))),
            RepaintBoundary(
              child: AnimatedBuilder(
                animation: _waiting,
                builder: (_, _) => CustomPaint(
                  size: Size.infinite,
                  painter: WindowPainter(
                    layout: l,
                    tone: tone,
                    motion: _motion,
                    sheet: _sheet,
                    waiting: _waiting.value,
                    warden: widget.warden,
                    near: widget.peek,
                    lean: widget.lean,
                  ),
                ),
              ),
            ),
            RepaintBoundary(
              child: CustomPaint(
                painter: LifePainter(
                  layout: l,
                  tone: tone,
                  hour: widget.hour,
                  time: time,
                  sheets: _wash,
                ),
              ),
            ),
            if (widget.tag != null)
              ValueListenableBuilder(
                valueListenable: _tag,
                builder: (context, s, _) => s == null
                    ? const SizedBox.shrink()
                    : _Sign(
                        widget.tag!(s),
                        window: l.window(s.floor, s.index),
                        within: l.size.width,
                      ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The sign that pops up over a touched window.
class _Sign extends StatelessWidget {
  const _Sign(this.text, {required this.window, required this.within});
  final String text;
  final Rect window;
  final double within;

  @override
  Widget build(BuildContext context) => CustomSingleChildLayout(
    delegate: _Above(window, within),
    child: IgnorePointer(
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.15,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xFFFFFDF6),
            borderRadius: BorderRadius.circular(9),
            boxShadow: const [
              BoxShadow(color: Color(0x401C1030), blurRadius: 8, offset: Offset(0, 3)),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(11, 6, 11, 7),
            child: Text(text, maxLines: 2, style: T.label.size(14).tint(Hues.slipInk)),
          ),
        ),
      ),
    ),
  );
}

class _Above extends SingleChildLayoutDelegate {
  _Above(this.window, this.within);
  final Rect window;
  final double within;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints box) =>
      BoxConstraints(maxWidth: math.min(250, within - 24));

  @override
  Offset getPositionForChild(Size size, Size child) => Offset(
    (window.center.dx - child.width / 2).clamp(10, size.width - child.width - 10),
    window.top - child.height - 8,
  );

  @override
  bool shouldRelayout(_Above old) => old.window != window || old.within != within;
}
