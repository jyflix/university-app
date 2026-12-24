import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/physics.dart';

import '../../../../core/core.dart';
import 'book_3d.dart';
import 'book_art.dart';
import 'book_details.dart';

/// Takes a book off the shelf: it leaves its place at [from], turns until the
/// cover faces you, and a sheet says what it is about. Leaving puts it back.
class BookRoute extends PageRoute<void> {
  BookRoute({required this.book, required this.from, required this.spine});

  /// Opens [book] out of whatever widget [context] belongs to.
  factory BookRoute.over(BuildContext context, Book book) {
    final box = context.findRenderObject()! as RenderBox;
    return BookRoute(book: book, from: box.localToGlobal(Offset.zero) & box.size, spine: spineSize(book, 210));
  }

  final Book book;

  /// Size of the spine on the shelf.
  final Size spine;

  /// Where the spine is now, on the screen.
  final Rect from;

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
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation) => _BookView(book: book, from: from, spine: spine, animation: animation);
}

class _BookView extends StatefulWidget {
  const _BookView({required this.book, required this.from, required this.spine, required this.animation});
  final Book book;
  final Size spine;
  final Rect from;
  final Animation<double> animation;

  @override
  State<_BookView> createState() => _BookViewState();
}

class _BookViewState extends State<_BookView> with TickerProviderStateMixin {
  /// Turned by hand, in radians away from resting on its cover.
  late final _spin = AnimationController.unbounded(vsync: this);

  /// Lifted by hand, in pixels.
  late final _lift = AnimationController.unbounded(vsync: this);
  bool _leaving = false;

  static const _spring = SpringDescription(mass: 1, stiffness: 130, damping: 15);

  @override
  void dispose() {
    _spin.dispose();
    _lift.dispose();
    super.dispose();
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
    final held = context.select<LibraryStore, bool>((s) => s.held(widget.book.id, me));
    return Column(children: [
      Expanded(
        child: LayoutBuilder(builder: (context, box) {
          final room = Size(box.maxWidth, box.maxHeight - media.padding.top);
          final tall = math.min(room.height * .82, math.min(330.0, room.width / Book3D.coverShare * .56));
          final rest = Offset(room.width / 2, media.padding.top + room.height * .5);
          return Stack(clipBehavior: Clip.none, children: [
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
                  child: FadeTransition(opacity: CurvedAnimation(parent: widget.animation, curve: const Interval(0, .6)), child: const ColoredBox(color: Color(0xD60B1F1C))),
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
                    final back = widget.animation.status == AnimationStatus.reverse;
                    // Out first, then around. The other way when it goes home.
                    final go = context.calm ? 1.0 : (back ? Curves.easeInOutCubic.transform(v) : Moves.spring.transform(v));
                    final turn = context.calm ? 1.0 : Curves.easeInOutCubic.transform(((v - .16) / .84).clamp(0, 1));
                    final size = lerpDouble(widget.from.height, tall, go)!;
                    final at = Offset.lerp(widget.from.center, rest, go)! + Offset(0, _lift.value * go);
                    final float = context.calm ? 0.0 : math.sin(time.value * .9) * .05 * turn;
                    return Stack(clipBehavior: Clip.none, children: [
                      Positioned(
                        left: at.dx,
                        top: at.dy,
                        child: FractionalTranslation(
                          translation: const Offset(-.5, -.5),
                          child: Opacity(
                            opacity: context.calm ? v : 1,
                            child: Book3D(widget.book, height: size, spine: widget.spine, turn: 1.32 * turn + _spin.value * turn + float, marked: held),
                          ),
                        ),
                      ),
                    ]);
                  },
                ),
              ),
            ),
          ]);
        }),
      ),
      SlideTransition(
        position: Tween(begin: const Offset(0, 1.1), end: Offset.zero).animate(CurvedAnimation(parent: widget.animation, curve: Interval(context.calm ? 0 : .3, 1, curve: Curves.easeOutCubic), reverseCurve: const Interval(.35, 1, curve: Curves.easeInOutCubic))),
        child: BookDetails(widget.book, onBack: _leave),
      ),
    ]);
  }
}
