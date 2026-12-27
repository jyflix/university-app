import 'dart:math' as math;

import '../core.dart';

/// A book in three dimensions that can be turned around. At [turn] 0 the spine
/// faces you, at a quarter turn the front cover does.
class Book3D extends StatelessWidget {
  const Book3D(
    this.book, {
    super.key,
    required this.height,
    required this.spine,
    required this.turn,
    this.marked = false,
  });
  final Book book;
  final double height;

  /// The size of the spine on the shelf. It sets how thick the book is, and lets
  /// the title look the same here as it did there.
  final Size spine;

  /// How far the book is turned, in radians.
  final double turn;

  /// Whether a mint paper marker sticks out of the top.
  final bool marked;

  /// Width of a cover compared with its height.
  static const coverShare = .7;

  /// Everything is laid out at this height and scaled, so the type is measured
  /// once and not on every frame.
  static const _unit = 300.0;

  @override
  Widget build(BuildContext context) {
    final deep = _unit * coverShare, thick = spine.width / spine.height * _unit;
    final view = Matrix4.identity()
      ..setEntry(3, 2, .0009)
      ..rotateY(turn);
    final faces = [
      // (child, width, quarter turns from the spine, distance from the middle)
      (CustomPaint(painter: _SpinePainter(book, spine)), thick, 0, deep / 2),
      (CustomPaint(painter: CoverPainter(book)), deep, 1, thick / 2),
      (const CustomPaint(painter: _PagesPainter()), thick * .94, 2, deep / 2 - 5),
      (CustomPaint(painter: _BackPainter(book)), deep, 3, thick / 2),
    ];
    // How squarely a face looks at you, -1 to 1.
    double facing(int quarter) => math.cos(turn - quarter * math.pi / 2);
    final seen = [
      for (final f in faces)
        if (facing(f.$3) > -.12) f,
    ]..sort((a, b) => facing(a.$3).compareTo(facing(b.$3)));
    return SizedBox(
      width: deep * height / _unit,
      height: height,
      child: FittedBox(
        clipBehavior: Clip.none,
        child: SizedBox(
          width: deep,
          height: _unit,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              if (marked)
                Transform(
                  alignment: Alignment.center,
                  transform: view.clone()
                    ..rotateY(-math.pi / 2)
                    ..translateByDouble(deep * .26, -_unit / 2 - 8, 0, 1),
                  child: const _Marker(),
                ),
              for (final (child, width, quarter, far) in seen)
                Transform(
                  alignment: Alignment.center,
                  transform: view.clone()
                    ..rotateY(-quarter * math.pi / 2)
                    ..translateByDouble(0, 0, -far, 1),
                  child: SizedBox(
                    width: width,
                    height: quarter == 2 ? _unit - 8 : _unit,
                    child: DecoratedBox(
                      position: DecorationPosition.foreground,
                      decoration: BoxDecoration(
                        color: const Color(0xFF14091C)
                            .withValues(alpha: (.42 * (1 - facing(quarter))).clamp(0, .42)),
                      ),
                      child: RepaintBoundary(child: child),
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

class _Marker extends StatelessWidget {
  const _Marker();

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: context.calm ? 0 : 1, end: 0),
    duration: context.motion(Moves.settle),
    curve: Moves.bouncy,
    builder: (_, t, child) => Transform.translate(offset: Offset(0, -46 * t), child: child),
    child: Container(
      width: 30,
      height: 60,
      decoration: BoxDecoration(color: Paper.mint.day, borderRadius: BorderRadius.circular(3)),
    ),
  );
}

class _SpinePainter extends CustomPainter {
  _SpinePainter(this.book, this.shelved);
  final Book book;
  final Size shelved;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.height / shelved.height);
    SpineArt(book, shelved)
      ..paint(canvas)
      ..dispose();
  }

  @override
  bool shouldRepaint(_SpinePainter old) => old.book != book || old.shelved != shelved;
}

/// The open edge: many thin leaves.
class _PagesPainter extends CustomPainter {
  const _PagesPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = const Color(0xFFF7E9D2);
    canvas.drawRect(Offset.zero & size, p);
    p.color = const Color(0xFFDCC8AA);
    for (var x = 3.0; x < size.width; x += 3.4) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 1, size.height), p);
    }
  }

  @override
  bool shouldRepaint(_PagesPainter old) => false;
}

/// The back cover: plain cloth and the university's plate.
class _BackPainter extends CustomPainter {
  _BackPainter(this.book);
  final Book book;

  @override
  void paint(Canvas canvas, Size size) {
    final look = BookLook(book);
    final w = size.width, h = size.height;
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(w * .03)),
        Paint()..color = look.cloth,
      )
      ..drawRect(Rect.fromLTWH(w * .945, 0, w * .055, h), Paint()..color = look.deep)
      ..save()
      ..translate(w * .47, h * .3);
    paintBlossom(canvas, w * .2, Flowers.gulmohar);
    canvas.restore();
    final text = TextPainter(
      text: TextSpan(
        children: [
          TextSpan(text: '${University.library}\n', style: T.heading.size(17).tint(look.ink)),
          TextSpan(text: 'Shelf ${book.shelf}', style: T.small.tint(look.ink)),
        ],
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: w * .8);
    text
      ..paint(canvas, Offset(w * .47 - text.width / 2, h * .56))
      ..dispose();
  }

  @override
  bool shouldRepaint(_BackPainter old) => old.book != book;
}
