import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/physics.dart';

import '../../../../core/core.dart';
import 'book_details.dart';

/// Where a spine is on the screen, and how far it leans on its left neighbour.
typedef SpineSpot = ({Rect box, double lean});

/// Takes a book off the shelf: it leaves [from], turns until the cover faces
/// you, and a sheet says what it is about. Leaving puts it back.
class BookRoute extends PageRoute<void> {
  BookRoute({
    required this.book,
    required this.from,
    required this.spine,
    this.turned = 0,
    this.home,
    this.onHome,
  });

  /// Opens [book] out of whatever widget [context] belongs to. When that is a
  /// small picture of its [cover], the picture itself grows.
  factory BookRoute.over(BuildContext context, Book book, {bool cover = false}) {
    final box = context.findRenderObject()! as RenderBox;
    return BookRoute(
      book: book,
      from: (box: box.localToGlobal(Offset.zero) & box.size, lean: 0),
      spine: spineSize(book, 210),
      turned: cover ? math.pi / 2 : 0,
    );
  }

  final Book book;

  /// How far round it is when it leaves, in radians. At 0 it shows its spine.
  final double turned;

  /// Size of the spine on the shelf.
  final Size spine;

  /// Where the spine is now.
  final SpineSpot from;

  /// Its own place on the shelf, when it was pulled out of it by hand. Without
  /// one it goes back to where it came [from].
  final SpineSpot? Function()? home;

  /// Called in the frame it arrives there, so whoever stands it up again is
  /// not a frame late.
  final VoidCallback? onHome;

  @override
  bool get opaque => false;
  @override
  bool get maintainState => true;
  @override
  Color? get barrierColor => null;
  @override
  String? get barrierLabel => null;
  @override
  Duration get transitionDuration => const Duration(milliseconds: 780);
  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 560);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => _BookView(this, animation);
}

class _BookView extends StatefulWidget {
  const _BookView(this.route, this.animation);
  final BookRoute route;
  final Animation<double> animation;

  @override
  State<_BookView> createState() => _BookViewState();
}

class _BookViewState extends State<_BookView> with TickerProviderStateMixin {
  /// Turned by hand, in radians away from resting on its cover.
  late final _spin = AnimationController.unbounded(vsync: this);

  /// Lifted by hand, in pixels.
  late final _lift = AnimationController.unbounded(vsync: this);
  late final _veil = CurvedAnimation(parent: widget.animation, curve: const Interval(0, .6));
  late final _sheet = CurvedAnimation(
    parent: widget.animation,
    curve: Interval(context.calm ? 0 : .3, 1, curve: Curves.easeOutCubic),
    reverseCurve: const Interval(.35, 1, curve: Curves.easeInOutCubic),
  );
  bool _leaving = false;

  /// When it was sent home, and how far from the shelf it was by then.
  (double, double) _sent = (1, 1);

  static const _spring = SpringDescription(mass: 1, stiffness: 130, damping: 15);

  /// Arrives with some speed left, so it knocks against its neighbours.
  static const _homeward = Cubic(.16, .24, .42, 1);

  @override
  void initState() {
    super.initState();
    widget.animation.addStatusListener(_turned);
  }

  @override
  void dispose() {
    widget.animation.removeStatusListener(_turned);
    _veil.dispose();
    _sheet.dispose();
    _spin.dispose();
    _lift.dispose();
    super.dispose();
  }

  void _turned(AnimationStatus status) {
    if (status == AnimationStatus.reverse) {
      _sent = (widget.animation.value, Moves.spring.transform(widget.animation.value));
    }
    if (status == AnimationStatus.dismissed) widget.route.onHome?.call();
  }

  /// How far the book is from the shelf, 0 to 1 and a little over.
  double _away(double v) {
    if (context.calm) return 1;
    if (widget.animation.status != AnimationStatus.reverse) return Moves.spring.transform(v);
    final (time, far) = _sent;
    return time == 0 ? 0 : far * _homeward.transform((v / time).clamp(0, 1));
  }

  void _leave() {
    if (_leaving) return;
    _leaving = true;
    Navigator.of(context).pop();
  }

  void _letGo(DragEndDetails d) {
    final v = d.velocity.pixelsPerSecond;
    if (_lift.value.abs() + v.dy.abs() * .1 > 120 && v.dy.abs() >= v.dx.abs()) return _leave();
    if (context.calm) {
      _spin.value = 0;
      _lift.value = 0;
      return;
    }
    // It comes to rest on whichever cover is nearer.
    final aim = ((_spin.value + v.dx * .0016) / math.pi).round() * math.pi;
    _spin.animateWith(SpringSimulation(_spring, _spin.value, aim, v.dx * .008));
    _lift.animateWith(SpringSimulation(_spring, _lift.value, 0, v.dy));
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final time = Ambient.of(context);
    final me = context.me.id;
    final BookRoute(:book, :spine, :turned, :from, :home) = widget.route;
    final held = context.select<LibraryStore, bool>((s) => s.held(book.id, me));
    return Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              final room = Size(box.maxWidth, box.maxHeight - media.padding.top);
              final tall = math.min(
                room.height * .82,
                math.min(330.0, room.width / Book3D.coverShare * .56),
              );
              final rest = Offset(room.width / 2, media.padding.top + room.height * .5);
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    height: media.size.height,
                    child: Semantics(
                      label: 'Put the book back',
                      button: true,
                      child: GestureDetector(
                        onTap: _leave,
                        child: FadeTransition(
                          opacity: _veil,
                          child: const ColoredBox(color: Color(0xD60B1F1C)),
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onPanUpdate: (d) {
                        _spin.value -= d.delta.dx * .011;
                        _lift.value += d.delta.dy;
                      },
                      onPanEnd: _letGo,
                      child: AnimatedBuilder(
                        animation: Listenable.merge([widget.animation, _spin, _lift, time]),
                        builder: (context, _) {
                          final v = widget.animation.value;
                          // Out first, then around. The other way when it goes home.
                          final go = _away(v);
                          final turn = context.calm
                              ? 1.0
                              : Curves.easeInOutCubic.transform(((v - .16) / .84).clamp(0, 1));
                          final shelf =
                              (widget.animation.status == AnimationStatus.reverse
                                  ? home?.call()
                                  : null) ??
                              from;
                          final size = lerpDouble(shelf.box.height, tall, go)!;
                          final at =
                              Offset.lerp(shelf.box.center, rest, go)! +
                              Offset(0, _lift.value * go);
                          final float = context.calm ? 0.0 : math.sin(time.value * .9) * .05 * turn;
                          return Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Positioned(
                                left: at.dx,
                                top: at.dy,
                                child: FractionalTranslation(
                                  translation: const Offset(-.5, -.5),
                                  child: Opacity(
                                    opacity: context.calm ? v : 1,
                                    // It leans on the lower left corner of its spine.
                                    child: Transform.rotate(
                                      angle: -shelf.lean * (1 - go.clamp(0, 1)),
                                      origin: Offset(-spine.width / spine.height, 1) * (size / 2),
                                      child: Book3D(
                                        book,
                                        height: size,
                                        spine: spine,
                                        turn:
                                            lerpDouble(turned, 1.32, turn)! +
                                            _spin.value * turn +
                                            float,
                                        marked: held,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        SlideTransition(
          position: Tween(begin: const Offset(0, 1.1), end: Offset.zero).animate(_sheet),
          child: BookDetails(book, onBack: _leave),
        ),
      ],
    );
  }
}
