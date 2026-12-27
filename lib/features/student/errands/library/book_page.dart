import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/physics.dart';

import '../../../../core/core.dart';
import 'book_details.dart';

/// Where a spine is on the screen, and how far it leans against its left
/// neighbour, in radians.
typedef SpineSpot = ({Rect box, double lean});

/// The page of one book, opened out of the shelf or out of a list.
///
/// The book flies from [from] to the middle and turns until its cover faces the
/// viewer, while a sheet with the [BookDetails] slides in below. When the page
/// is closed it flies back.
class BookRoute extends PageRoute<void> {
  BookRoute({
    required this.book,
    required this.from,
    required this.spine,
    this.turned = 0,
    this.home,
    this.onHome,
  });

  /// Opens [book] out of the widget that [context] belongs to. Set [cover] when
  /// that widget shows the cover of the book: then the cover grows, and the book
  /// does not start with its spine.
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

  /// How far the book is turned at the start, in radians. At 0 it shows its
  /// spine, after a quarter turn its cover.
  final double turned;

  /// Size of the spine on the shelf.
  final Size spine;

  /// Where the book starts.
  final SpineSpot from;

  /// Returns the place on the shelf where the book belongs. It is asked on every
  /// frame of the way back, because the shelf may have moved meanwhile. Without
  /// it, or while it returns null, the book goes back to [from].
  final SpineSpot? Function()? home;

  /// Called in the very frame in which the book arrives, so that the shelf can
  /// show it again without a gap.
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

/// What a [BookRoute] shows: a dark veil over the page below, the book, which a
/// finger can turn and lift, and the sheet.
class _BookView extends StatefulWidget {
  const _BookView(this.route, this.animation);
  final BookRoute route;
  final Animation<double> animation;

  @override
  State<_BookView> createState() => _BookViewState();
}

class _BookViewState extends State<_BookView> with TickerProviderStateMixin {
  /// How far the book is turned by hand, in radians. At 0 its cover faces the
  /// viewer.
  late final _spin = AnimationController.unbounded(vsync: this);

  /// How far the book is moved down by hand, in pixels. Negative is up.
  late final _lift = AnimationController.unbounded(vsync: this);
  late final _veil = CurvedAnimation(parent: widget.animation, curve: const Interval(0, .6));
  late final _sheet = CurvedAnimation(
    parent: widget.animation,
    curve: Interval(context.calm ? 0 : .3, 1, curve: Curves.easeOutCubic),
    reverseCurve: const Interval(.35, 1, curve: Curves.easeInOutCubic),
  );
  bool _leaving = false;

  /// The value of [BookRoute.animation] when the page was closed, and how far
  /// from the shelf the book was at that moment.
  (double, double) _sent = (1, 1);

  static const _spring = SpringDescription(mass: 1, stiffness: 130, damping: 15);

  /// The curve of the way back. It arrives with some speed left, so the book
  /// seems to knock against its neighbours.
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

  /// Notes where the way back begins, and tells the shelf when it is over.
  void _turned(AnimationStatus status) {
    if (status == AnimationStatus.reverse) {
      _sent = (widget.animation.value, Moves.spring.transform(widget.animation.value));
    }
    if (status == AnimationStatus.dismissed) widget.route.onHome?.call();
  }

  /// How far the book is from the shelf (0) to its place in the middle (1) when
  /// the animation is at [v]. The spring takes it a little beyond 1.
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

  /// The finger lets go. A book that was moved far enough up or down goes back
  /// to the shelf, otherwise it returns to the middle.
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
                          // First it leaves the shelf, then it turns. On the way
                          // back it is the other way round.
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
