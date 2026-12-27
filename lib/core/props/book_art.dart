import 'dart:math' as math;

import '../core.dart';

/// The cloth, ink and pattern of one book. Spine and cover share it, so a book
/// is the same book from every side.
class BookLook {
  BookLook(Book b, {Color Function(Color)? light}) : _seed = stableHash(b.id) {
    final on = light ?? (c) => c;
    final raw = Hues.toneSolid(b.tone);
    // Two books of the same colour are never quite the same cloth.
    final worn = Color.lerp(
      raw,
      _seed.isEven ? const Color(0xFF241C30) : const Color(0xFFFFF4E2),
      (_seed % 7) * .022 + (_seed.isEven ? .1 : .02),
    )!;
    cloth = on(worn);
    deep = on(Color.lerp(worn, const Color(0xFF241C30), .3)!);
    pale = on(Color.lerp(worn, const Color(0xFFFFF4E2), .34)!);
    ink = on(worn.computeLuminance() > .36 ? const Color(0xFF241C30) : const Color(0xFFFFF4E2));
    paper = on(const Color(0xFFFFF4E2));
  }

  final int _seed;
  late final Color cloth;
  late final Color deep;
  late final Color pale;
  late final Color ink;
  late final Color paper;

  int get binding => _seed % 4;
  int get pattern => _seed ~/ 5 % 6;
}

/// The size of a book's spine on a shelf that is [tall] pixels high inside.
Size spineSize(Book b, double tall) => Size(21 + b.thick * 25, tall * .94 * b.height);

/// Sets [s] as large as fits a box [room] long and [deep] high, on one line or
/// two. If it does not fit even at [smallest], the end is cut off with an
/// ellipsis.
TextPainter _fit(
  String s,
  TextStyle Function(double size) style, {
  required double room,
  required double deep,
  required double largest,
  required double smallest,
}) {
  final lines = deep >= smallest * 2.2 && s.contains(' ') ? 2 : 1;
  for (var size = largest; ; size -= .5) {
    final p = TextPainter(
      text: TextSpan(text: s, style: style(size)),
      textDirection: TextDirection.ltr,
      maxLines: lines,
      ellipsis: '…',
    )..layout(maxWidth: room);
    final word = TextPainter(
      text: TextSpan(text: s.replaceAll(' ', '\n'), style: style(size)),
      textDirection: TextDirection.ltr,
    )..layout();
    final fits = !p.didExceedMaxLines && p.height <= deep && word.width <= room;
    word.dispose();
    if (fits || size <= smallest) return p;
    p.dispose();
  }
}

/// The spine of a book as it stands on the shelf: cloth, bands, the title
/// running up, and the library's own sticker near the foot.
class SpineArt {
  SpineArt(Book book, this.size, {Color Function(Color)? light})
    : look = BookLook(book, light: light) {
    final sticker = size.width >= 22;
    final foot = sticker ? 38.0 : 14.0;
    final room = math.max(12.0, size.height - foot - 22);
    _title = _fit(
      book.title,
      (s) => T.style(s, 700, width: 90, height: 1.02).tint(look.ink),
      room: room,
      deep: size.width * .74,
      largest: math.min(19, size.width * .56),
      smallest: 9,
    );
    _titleAt = foot + (room - _title.width) / 2 + 2;
    if (sticker) {
      final parts = book.shelf.split(' ');
      _mark = TextPainter(
        text: TextSpan(
          text: parts.join('\n'),
          style: T.style(8.5, 700, width: 82, height: 1.02).tint(const Color(0xFF3A3044)),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout();
    }
  }

  final Size size;
  final BookLook look;
  late final TextPainter _title;
  late final double _titleAt;
  TextPainter? _mark;

  /// Paints with the top left corner at the origin.
  void paint(Canvas canvas) {
    final w = size.width, h = size.height;
    final p = Paint()..color = look.cloth;
    final body = RRect.fromRectAndCorners(
      Offset.zero & size,
      topLeft: const Radius.circular(3.5),
      topRight: const Radius.circular(3.5),
      bottomLeft: const Radius.circular(1),
      bottomRight: const Radius.circular(1),
    );
    canvas
      ..save()
      ..clipRRect(body)
      ..drawRect(Offset.zero & size, p)
      ..drawRect(Rect.fromLTWH(w - math.max(3, w * .14), 0, w * .2, h), p..color = look.deep)
      ..drawRect(Rect.fromLTWH(0, 0, math.max(1.6, w * .07), h), p..color = look.pale);
    switch (look.binding) {
      case 0:
        for (final y in [9.0, 13.5, h - 8.0]) {
          canvas.drawRect(Rect.fromLTWH(0, y, w, 1.8), p..color = look.ink.withValues(alpha: .75));
        }
      case 1:
        canvas
          ..drawRect(Rect.fromLTWH(0, 0, w, 14), p..color = look.pale)
          ..drawRect(Rect.fromLTWH(0, h - 9, w, 9), p..color = look.pale);
      case 2:
        canvas
          ..drawRect(Rect.fromLTWH(0, 6, w, 9), p..color = look.deep)
          ..drawRect(Rect.fromLTWH(0, h - 9, w, 4), p..color = look.deep);
        for (var x = 5.0; x < w - 2; x += 6) {
          canvas.drawCircle(Offset(x, 10.5), 1.5, p..color = look.ink);
        }
      case _:
        // Raised cords, the way old bindings are sewn.
        for (final y in [11.0, h - 9.0]) {
          canvas
            ..drawRect(Rect.fromLTWH(0, y, w, 4), p..color = look.pale)
            ..drawRect(Rect.fromLTWH(0, y + 4, w, 1.6), p..color = look.deep);
        }
    }
    canvas.restore();

    canvas
      ..save()
      ..translate(w * .48 - _title.height / 2, h - _titleAt)
      ..rotate(-math.pi / 2);
    _title.paint(canvas, Offset.zero);
    canvas.restore();
    if (_mark case final mark?) {
      final box = Rect.fromCenter(
        center: Offset(w * .47, h - 25),
        width: math.max(mark.width + 5, 17),
        height: 21,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(box, const Radius.circular(2)),
        p..color = look.paper,
      );
      mark.paint(canvas, box.center - Offset(mark.width / 2, mark.height / 2 - .4));
    }
  }

  void dispose() {
    _title.dispose();
    _mark?.dispose();
  }
}

/// The front of a book: a large plain pattern, the title and who wrote it.
class CoverPainter extends CustomPainter {
  CoverPainter(this.book);
  final Book book;

  @override
  void paint(Canvas canvas, Size size) {
    final look = BookLook(book);
    final w = size.width, h = size.height;
    final all = Offset.zero & size;
    canvas
      ..save()
      ..clipRRect(
        RRect.fromRectAndCorners(
          all,
          topRight: Radius.circular(w * .035),
          bottomRight: Radius.circular(w * .035),
        ),
      )
      ..drawRect(all, Paint()..color = look.cloth);
    _pattern(canvas, size, look);
    // The hinge where the cover folds.
    canvas
      ..drawRect(Rect.fromLTWH(0, 0, w * .055, h), Paint()..color = look.deep)
      ..drawRect(
        Rect.fromLTWH(w * .055, 0, w * .012, h),
        Paint()..color = look.pale.withValues(alpha: .6),
      );

    final left = w * .125, room = w * .79;
    TextPainter text(String s, TextStyle style, int lines) => TextPainter(
      text: TextSpan(text: s, style: style),
      textDirection: TextDirection.ltr,
      maxLines: lines,
      ellipsis: '…',
    )..layout(maxWidth: room);
    var big = w * .142;
    late TextPainter title;
    while (true) {
      title = text(
        book.title,
        T.style(big, 780, width: 100, height: 1.02, track: -.2).tint(look.ink),
        5,
      );
      final longest = book.title
          .split(' ')
          .map((word) => text(word, T.style(big, 780, width: 100, track: -.2), 1))
          .fold(0.0, (m, p) => math.max(m, p.maxIntrinsicWidth));
      if ((title.height <= h * .4 && longest <= room) || big < w * .07) break;
      big *= .94;
    }
    title.paint(canvas, Offset(left, h * .075));
    final author = text(
      book.author,
      T.style(w * .066, 600, width: 94, height: 1.16).tint(look.ink),
      3,
    );
    author.paint(canvas, Offset(left, h * .935 - author.height));
    canvas.restore();
  }

  void _pattern(Canvas canvas, Size size, BookLook look) {
    final w = size.width, h = size.height;
    final a = Paint()..color = look.pale;
    final b = Paint()..color = look.deep;
    final c = Offset(w * .56, h * .63);
    switch (look.pattern) {
      case 0: // A sun over water.
        canvas.drawCircle(c, w * .27, a);
        for (var i = 0; i < 4; i++) {
          canvas.drawRect(Rect.fromLTWH(0, h * (.655 + i * .05), w, h * .024), b);
        }
      case 1: // Steps.
        for (var i = 0; i < 6; i++) {
          final top = h * (.76 - i * .058);
          canvas.drawRect(
            Rect.fromLTRB(w * (.1 + i * .15), top, w * (.1 + i * .15) + w * .15, h * .8),
            i.isEven ? a : b,
          );
        }
      case 2: // Rings.
        for (var i = 5; i > 0; i--) {
          canvas.drawCircle(Offset(w, h * .62), w * .13 * i, i.isOdd ? a : b);
        }
      case 3: // A field of dots.
        for (var y = 0; y < 6; y++) {
          for (var x = 0; x < 7; x++) {
            canvas.drawCircle(
              Offset(w * (.17 + x * .125), h * (.5 + y * .056)),
              w * .012 * (1 + (x + y) % 4),
              (x * y).isEven ? a : b,
            );
          }
        }
      case 4: // Hills.
        canvas
          ..drawPath(
            Path()..addPolygon([
              Offset(0, h * .8),
              Offset(w * .34, h * .48),
              Offset(w * .74, h * .8),
            ], true),
            a,
          )
          ..drawPath(
            Path()..addPolygon([
              Offset(w * .3, h * .8),
              Offset(w * .7, h * .56),
              Offset(w * 1.1, h * .8),
            ], true),
            b,
          );
      case _: // A leaf.
        final leaf = Path()
          ..moveTo(w * .28, h * .8)
          ..cubicTo(w * .2, h * .56, w * .56, h * .46, w * .9, h * .48)
          ..cubicTo(w * .88, h * .68, w * .6, h * .82, w * .28, h * .8)
          ..close();
        canvas
          ..drawPath(leaf, a)
          ..drawPath(
            Path()
              ..moveTo(w * .2, h * .85)
              ..quadraticBezierTo(w * .48, h * .66, w * .84, h * .51),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeCap = StrokeCap.round
              ..strokeWidth = w * .022
              ..color = look.deep,
          );
    }
  }

  @override
  bool shouldRepaint(CoverPainter old) => old.book != book;
}

/// A small flat cover, for lists.
class BookThumb extends StatelessWidget {
  const BookThumb(this.book, {super.key, this.height = 56});
  final Book book;
  final double height;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(size: Size(height * .7, height), painter: _ThumbPainter(book)),
  );
}

/// The cover of a [BookThumb]. It is too small for a title, so there is only the
/// cloth and the pattern.
class _ThumbPainter extends CustomPainter {
  _ThumbPainter(this.book);
  final Book book;

  @override
  void paint(Canvas canvas, Size size) {
    final look = BookLook(book);
    final all = Offset.zero & size;
    canvas
      ..clipRRect(RRect.fromRectAndRadius(all, const Radius.circular(4)))
      ..drawRect(all, Paint()..color = look.cloth);
    CoverPainter(book)._pattern(canvas, size, look);
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width * .09, size.height), Paint()..color = look.deep);
    for (final (i, wide) in const [(0, .62), (1, .44)]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            size.width * .2,
            size.height * (.14 + i * .12),
            size.width * wide,
            size.height * .06,
          ),
          const Radius.circular(2),
        ),
        Paint()..color = look.ink,
      );
    }
  }

  @override
  bool shouldRepaint(_ThumbPainter old) => old.book != book;
}
