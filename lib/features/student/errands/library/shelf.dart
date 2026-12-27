import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';

import '../../../../core/core.dart';
import 'book_page.dart';
import 'shelf_layout.dart';
import 'shelf_life.dart';
import 'shelf_painter.dart';

/// The library's bookcase. It rolls sideways, the books rock when it stops,
/// and any of them can be pulled out by its spine.
class LibraryShelf extends StatefulWidget {
  const LibraryShelf({super.key, required this.height, this.found});
  final double height;

  /// Ids of the books a search came up with. Null while nobody is searching.
  final Set<String>? found;

  @override
  State<LibraryShelf> createState() => _LibraryShelfState();
}

class _LibraryShelfState extends State<LibraryShelf> with TickerProviderStateMixin {
  final _motion = ShelfMotion();
  final _scroll = PageScroll();
  late final _ticker = createTicker(_tick);
  late final _search = AnimationController(vsync: this, duration: const Duration(milliseconds: 420))
    ..addListener(_searchMoved);
  late final _pull = AnimationController.unbounded(vsync: this)..addListener(_pullMoved);
  ShelfLayout? _layout;
  (LibraryLight, double, String)? _madeFor;
  Timer? _peek;
  double _awakeUntil = 0;

  /// Someone has pulled a book out since the app started.
  static bool _learned = false;

  double _speed = 0, _swaySpeed = 0;
  Duration _before = Duration.zero;

  /// Pixels a book has to come down before it leaves the shelf.
  static const _free = 52.0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (!_ticker.isActive && !context.calm) {
        _before = Duration.zero;
        _ticker.start();
      }
      if (context.calm) {
        _motion
          ..offset = _scroll.offset
          ..tell();
      }
    });
    if (!_learned) _peek = Timer(const Duration(milliseconds: 1500), _nudge);
  }

  @override
  void didUpdateWidget(LibraryShelf old) {
    super.didUpdateWidget(old);
    if (setEquals(old.found, widget.found)) return;
    final found = widget.found;
    if (found != null) _motion.found = found;
    final on = found != null;
    context.calm
        ? _search.value = on ? 1 : 0
        : _search.animateTo(on ? 1 : 0, curve: Curves.easeOutCubic);
    _motion.tell();
    if (on && found.isNotEmpty) _show(_layout!.spines.firstWhere((s) => found.contains(s.book.id)));
  }

  @override
  void dispose() {
    _peek?.cancel();
    _ticker.dispose();
    _search.dispose();
    _pull.dispose();
    _scroll.dispose();
    _layout?.dispose();
    _motion.dispose();
    super.dispose();
  }

  void _show(Spine s) {
    final to = (s.box.center.dx - _scroll.position.viewportDimension / 2).clamp(
      0.0,
      _scroll.position.maxScrollExtent,
    );
    context.calm
        ? _scroll.jumpTo(to)
        : unawaited(
            _scroll.animateTo(
              to,
              duration: const Duration(milliseconds: 620),
              curve: Curves.easeInOutCubic,
            ),
          );
  }

  /// One book slips down a little and back, so you know they come out.
  void _nudge() {
    if (!mounted || _learned || context.calm || _motion.held != null || widget.found != null) {
      return;
    }
    _motion.held = _layout!.at(ShelfLayout.window + 120);
    _pull.value = 0;
    _pull
        .animateWith(
          SpringSimulation(
            const SpringDescription(mass: 1, stiffness: 210, damping: 11),
            0,
            0,
            330,
          ),
        )
        .whenComplete(_settled);
  }

  void _searchMoved() => _motion
    ..search = _search.value
    ..tell();

  void _pullMoved() => _motion
    ..pull = math.max(0, _pull.value)
    ..tell();

  void _settled() {
    if (_motion.held == null || _pull.isAnimating) return;
    _motion
      ..held = null
      ..pull = 0
      ..tell();
  }

  /// Books are loose on the shelf: a change of speed shoves them, a spring
  /// stands them up again.
  void _tick(Duration now) {
    final dt = math.min(.04, (now - _before).inMicroseconds / 1e6);
    _before = now;
    if (dt <= 0) return;
    final speed = (_scroll.offset - _motion.offset) / dt;
    _swaySpeed += (speed - _speed) * .00042 - (165 * _motion.sway + 8.5 * _swaySpeed) * dt;
    _speed = speed;
    _motion
      ..offset = _scroll.offset
      ..sway = (_motion.sway + _swaySpeed * dt).clamp(-.075, .075)
      ..tell();
    if (speed == 0 && _swaySpeed.abs() < .002 && _motion.sway.abs() < .0004) {
      _motion.sway = 0;
      _swaySpeed = 0;
      _ticker.stop();
    }
  }

  void _shove(double by) {
    if (context.calm) return;
    _swaySpeed += by;
    if (!_ticker.isActive) {
      _before = Duration.zero;
      _ticker.start();
    }
  }

  int? _bookAt(Offset at) => at.dy > ShelfFrame(widget.height).beam ? _layout!.at(at.dx) : null;

  void _grab(DragStartDetails d) {
    final i = _bookAt(d.localPosition);
    if (i == null) return;
    _pull.stop();
    Buzz.tick(context);
    _motion.held = i;
    _pull.value = 0;
  }

  void _drag(DragUpdateDetails d) {
    if (_motion.held == null) return;
    final before = _pull.value;
    // Free of the shelf it follows the finger. Beyond that it gets heavy.
    _pull.value = math.max(0, before + d.delta.dy * (before > 150 ? .4 : 1));
    if (before < _free && _pull.value >= _free) Buzz.tap(context);
  }

  void _drop(DragEndDetails d) {
    final i = _motion.held;
    if (i == null) return;
    final speed = d.velocity.pixelsPerSecond.dy;
    if (_pull.value + speed * .08 > _free) {
      unawaited(_open(i));
    } else {
      _back(speed);
    }
  }

  void _back(double speed) {
    if (context.calm) {
      _pull.value = 0;
      _settled();
    } else {
      _pull
          .animateWith(
            SpringSimulation(
              const SpringDescription(mass: 1, stiffness: 320, damping: 24),
              _pull.value,
              0,
              speed,
            ),
          )
          .whenComplete(_settled);
    }
  }

  void _tap(Offset at) {
    if (at.dx < ShelfLayout.window && at.dy > ShelfFrame(widget.height).beam) {
      Buzz.tick(context);
      setState(() => _awakeUntil = Ambient.of(context).value + 3.5);
      return;
    }
    if (_bookAt(at) case final i?) unawaited(_open(i));
  }

  Future<void> _open(int i) async {
    if (_motion.away != null) return;
    _peek?.cancel();
    _learned = true;
    final s = _layout!.spines[i];
    Rect place() {
      final room = context.findRenderObject()! as RenderBox;
      return s.box
          .translate(
            -_scroll.offset,
            ShelfFrame(widget.height).beam + room.size.height - widget.height,
          )
          .shift(room.localToGlobal(Offset.zero));
    }

    // Knocks against the others as it slides in.
    void stand() {
      if (!mounted || _motion.away != i) return;
      Buzz.tap(context);
      _motion
        ..away = null
        ..tell();
      _shove(.8);
    }

    if (_motion.held != i) _motion.pull = 0;
    _pull.stop();
    Buzz.tap(context);
    final route = BookRoute(
      book: s.book,
      spine: spineSize(s.book, ShelfFrame(widget.height).tall),
      from: (box: _motion.lifted(place()), lean: _motion.leaning(s)),
      home: () => mounted ? (box: place(), lean: s.lean) : null,
      onHome: stand,
    );
    _motion
      ..held = null
      ..pull = 0
      ..away = i
      ..tell();
    await Navigator.of(context).push(route);
    await route.completed;
    stand();
  }

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    // The light moves on every ten minutes.
    final hour = context.select<CampusClock, double>((c) => (c.hour * 6).floor() / 6);
    final light = LibraryLight(hour, dark: context.hues.dark);
    final frame = ShelfFrame(widget.height);
    final stock = [for (final b in library.books) '${b.id}${library.available(b.id)}'].join();
    if (_madeFor != (light, frame.tall, stock)) {
      final old = _layout;
      _layout = ShelfLayout.of(library, tall: frame.tall, light: light);
      _madeFor = (light, frame.tall, stock);
      if (old != null) WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    }
    final layout = _layout!;
    final named = <String>{};
    return ColoredBox(
      color: light.wallDeep,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: SizedBox(
          height: widget.height,
          child: Stack(
            fit: StackFit.expand,
            children: [
              RepaintBoundary(child: CustomPaint(painter: ShelfPainter(layout, _motion, light))),
              RepaintBoundary(
                child: CustomPaint(
                  painter: ShelfLifePainter(
                    _motion,
                    light,
                    Ambient.of(context),
                    awakeUntil: _awakeUntil,
                  ),
                ),
              ),
              SingleChildScrollView(
                controller: _scroll,
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(
                  decelerationRate: ScrollDecelerationRate.normal,
                ),
                child: RawGestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  gestures: {
                    TapGestureRecognizer:
                        GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                          TapGestureRecognizer.new,
                          (r) => r.onTapUp = (d) => _tap(d.localPosition),
                        ),
                    _DownDrag: GestureRecognizerFactoryWithHandlers<_DownDrag>(
                      _DownDrag.new,
                      (r) => r
                        ..onStart = _grab
                        ..onUpdate = _drag
                        ..onEnd = _drop
                        ..onCancel = () => _back(0),
                    ),
                  },
                  child: SizedBox(
                    width: layout.width,
                    child: Stack(
                      children: [
                        for (final (i, s) in layout.spines.indexed)
                          if (named.add(s.book.id))
                            Positioned.fromRect(
                              rect: s.box.translate(0, frame.beam),
                              child: Semantics(
                                button: true,
                                label: '${s.book.title}, ${s.book.author}',
                                hint: 'Pull it out',
                                onTap: () => unawaited(_open(i)),
                                child: const SizedBox.expand(),
                              ),
                            ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Follows a finger that starts by going down. Going up still scrolls the page.
class _DownDrag extends VerticalDragGestureRecognizer {
  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) => globalDistanceMoved > computeHitSlop(pointerDeviceKind, gestureSettings) * .8;
}
