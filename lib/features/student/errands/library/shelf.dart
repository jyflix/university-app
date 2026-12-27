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

/// The bookcase of the library. It scrolls sideways, and the books rock when it
/// stops. A tap on a book, or pulling it down out of the shelf, opens its page
/// with a [BookRoute]. A tap on the window wakes the cat for a moment.
class LibraryShelf extends StatefulWidget {
  const LibraryShelf({super.key, required this.height, this.found});

  /// Height of the picture. In a taller box it stands at the bottom.
  final double height;

  /// Ids of the books that a search has found. They come forward, and all others
  /// turn dark. Null while nobody is searching.
  final Set<String>? found;

  @override
  State<LibraryShelf> createState() => _LibraryShelfState();
}

class _LibraryShelfState extends State<LibraryShelf> with TickerProviderStateMixin {
  final _motion = ShelfMotion();
  final _scroll = PageScroll();

  /// Runs while the case scrolls or the books rock.
  late final _ticker = createTicker(_tick);

  /// How far the books that were found have come forward, 0 to 1.
  late final _search = AnimationController(vsync: this, duration: const Duration(milliseconds: 420))
    ..addListener(_searchMoved);

  /// How far the held book is pulled down, in pixels.
  late final _pull = AnimationController.unbounded(vsync: this)..addListener(_pullMoved);
  ShelfLayout? _layout;

  /// What [_layout] was made for: the light, the height above the shelf, and how
  /// many copies of each book are in.
  (LibraryLight, double, String)? _madeFor;

  /// Starts the hint that books can be pulled out.
  Timer? _peek;

  /// Second of the ambient clock until which the cat is awake.
  double _awakeUntil = 0;

  /// Whether somebody has opened a book since the app was started. Then the hint
  /// is not needed any more.
  static bool _learned = false;

  /// Speed of the scrolling in pixels a second, and of the rocking in radians a
  /// second.
  double _speed = 0, _swaySpeed = 0;

  /// Time of the last tick.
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

  /// Scrolls until [s] is in the middle.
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

  /// Lets one book slip down a little and back, as a hint that books can be
  /// pulled out.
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

  /// The held book is back in its place.
  void _settled() {
    if (_motion.held == null || _pull.isAnimating) return;
    _motion
      ..held = null
      ..pull = 0
      ..tell();
  }

  /// Moves the books by one frame. They stand loose on the shelf: a change of
  /// the scrolling speed pushes them over, and a spring stands them up again.
  /// The ticker stops once they stand still.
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

  /// Pushes all books, [by] radians a second.
  void _shove(double by) {
    if (context.calm) return;
    _swaySpeed += by;
    if (!_ticker.isActive) {
      _before = Duration.zero;
      _ticker.start();
    }
  }

  /// Index of the spine at this place, or null.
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
    // It follows the finger, but from 150 pixels on more slowly.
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

  /// Lets the held book slide back into the shelf. [speed] is that of the finger
  /// when it let go, in pixels a second.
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

  /// Opens the page of the book at index [i]. The spine leaves the shelf for it
  /// and comes back when the page is closed.
  Future<void> _open(int i) async {
    if (_motion.away != null) return;
    _peek?.cancel();
    _learned = true;
    final s = _layout!.spines[i];
    // Where the spine stands on the screen.
    Rect place() {
      final room = context.findRenderObject()! as RenderBox;
      return s.box
          .translate(
            -_scroll.offset,
            ShelfFrame(widget.height).beam + room.size.height - widget.height,
          )
          .shift(room.localToGlobal(Offset.zero));
    }

    // Puts the book back. It knocks against the others as it slides in.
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
    // In steps of ten minutes, because every change of the light makes a new
    // layout.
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

/// Recognises a drag that starts downwards, a little earlier than the page
/// recognises a scroll. A drag that starts upwards is left to the page.
class _DownDrag extends VerticalDragGestureRecognizer {
  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) => globalDistanceMoved > computeHitSlop(pointerDeviceKind, gestureSettings) * .8;
}
