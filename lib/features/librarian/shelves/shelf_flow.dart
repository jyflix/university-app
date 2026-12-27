import 'dart:math' as math;

import '../../../core/core.dart';

/// A place on the shelves: a book, or the mint card that stands in for it while
/// every copy is out.
class Standing {
  const Standing(this.book, this.row, this.box, {this.loan});
  final Book book;

  final int row;

  /// Where it stands in the case, in pixels. The bottom edge is on the board.
  final Rect box;

  /// The loan that comes back first, while every copy is out. Null for a book.
  final Loan? loan;

  bool get isCard => loan != null;
}

/// The plate on the board where a section starts: its name, the shelf, and the
/// distance from the left in pixels.
typedef Plate = ({String name, int row, double x});

/// An ornament in the room left at the end of a shelf, between two distances
/// from the left in pixels.
typedef Trinket = ({int row, double from, double to});

/// Works out where each book stands in a case [width] pixels wide. A section
/// stays together, the longest come first, and short ones fill the shelf after
/// them.
class ShelfFlow {
  ShelfFlow(
    LibraryStore library,
    List<Book> books, {
    required this.width,
    this.tall = 172,
    double scale = 1,
  }) {
    final plate = plateStyle.size(plateStyle.fontSize! * scale);
    final sections = <String, List<Book>>{};
    for (final b in [...books]..sort((a, b) => a.shelf.compareTo(b.shelf))) {
      (sections[b.section] ??= []).add(b);
    }
    Size sizeOf(Book b) => library.available(b.id) > 0 ? spineSize(b, tall) : Size(38, tall * .5);
    double wideOf(Book b) => math.max(sizeOf(b).width, b.copies * dot + 2);
    double run(List<Book> books) => books.fold(-space, (s, b) => s + wideOf(b) + space);
    final blocks = [
      for (final MapEntry(key: code, value: books) in sections.entries)
        (
          code: code,
          books: books,
          wide: math.max(run(books), _measure(LibraryStore.sectionName(code), plate)),
        ),
    ]..sort((a, b) => a.wide == b.wide ? a.code.compareTo(b.code) : b.wide.compareTo(a.wide));
    // Where the next section starts on each shelf.
    final ends = <double>[];
    for (final block in blocks) {
      var row = ends.indexWhere((x) => x + block.wide <= width - side);
      if (row < 0) {
        ends.add(side);
        row = ends.length - 1;
      }
      var x = ends[row];
      plates.add((name: LibraryStore.sectionName(block.code), row: row, x: x));
      final from = x;
      for (final b in block.books) {
        final size = sizeOf(b), wide = wideOf(b);
        // A section longer than a shelf goes on below.
        if (x + wide > width - side && x > side) {
          ends[row] = width;
          ends.add(side);
          row = ends.length - 1;
          x = side;
        }
        final back = library.available(b.id) > 0
            ? null
            : library.openLoans.where((l) => l.bookId == b.id).firstOrNull;
        spots.add(
          Standing(
            b,
            row,
            Rect.fromLTWH(
              x + (wide - size.width) / 2,
              row * pitch + top + tall - size.height,
              size.width,
              size.height,
            ),
            loan: back,
          ),
        );
        x += wide + space;
      }
      ends[row] = math.max(x - space, x > from ? from + block.wide : x) + gap;
    }
    rows = ends.length;
    for (final (row, x) in ends.indexed) {
      if (width - side - x > 46) trinkets.add((row: row, from: x, to: width - side));
    }
  }

  static const side = 16.0, gap = 20.0, space = 3.0, dot = 7.0, top = 16.0, board = 34.0;
  static final plateStyle = T.tiny.weight(640);

  final double width;

  /// Clear height of one shelf, in pixels.
  final double tall;
  final List<Standing> spots = [];
  final List<Plate> plates = [];
  final List<Trinket> trinkets = [];

  late final int rows;

  double get pitch => top + tall + board;
  double get height => rows * pitch;

  /// Where the book with the id [book] stands. Null when it is not in the case.
  Standing? of(String book) => spots.where((s) => s.book.id == book).firstOrNull;

  static double _measure(String s, TextStyle style) {
    final p = TextPainter(
      text: TextSpan(text: s, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    final w = p.width;
    p.dispose();
    return w;
  }
}

/// Paints the empty case: a dark back, boards with a lit edge, a plate where a
/// section starts, and a dot for every copy, light while it is in. The books
/// themselves are widgets on top.
class CasePainter extends CustomPainter {
  CasePainter(this.flow, this.light, this.available, {this.scale = 1});
  final ShelfFlow flow;
  final LibraryLight light;
  final int Function(Book book) available;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint();
    canvas.drawRect(Offset.zero & size, p..color = light.hollow);
    for (var r = 0; r * flow.pitch < size.height; r++) {
      final y = r * flow.pitch;
      final b = y + ShelfFlow.top + flow.tall;
      canvas
        // Shade under the board above.
        ..drawRect(
          Rect.fromLTWH(0, y, size.width, 11),
          p..color = Color.lerp(light.hollow, const Color(0xFF12070C), .5)!,
        )
        ..drawRect(Rect.fromLTWH(0, b, size.width, ShelfFlow.board), p..color = light.wood)
        ..drawRect(Rect.fromLTWH(0, b, size.width, 4), p..color = light.woodLight)
        ..drawRect(
          Rect.fromLTWH(0, b + ShelfFlow.board - 3, size.width, 3),
          p..color = light.woodDark,
        );
    }
    for (final x in [0.0, size.width - 8]) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 8, size.height), p..color = light.woodDark);
    }
    for (final t in flow.spots) {
      final y = t.row * flow.pitch + ShelfFlow.top + flow.tall + 9.5;
      final left = available(t.book);
      for (var i = 0; i < t.book.copies; i++) {
        canvas.drawCircle(
          Offset(t.box.center.dx + (i - (t.book.copies - 1) / 2) * ShelfFlow.dot, y),
          2.5,
          p..color = i < left ? const Color(0xFFFFF4E2) : const Color(0xFF4B2417),
        );
      }
    }
    for (final t in flow.trinkets) {
      _trinket(canvas, t);
    }
    for (final s in flow.plates) {
      final words = TextPainter(
        text: TextSpan(
          text: s.name,
          style: ShelfFlow.plateStyle
              .size(ShelfFlow.plateStyle.fontSize! * scale)
              .tint(const Color(0xFFFFF4E2)),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      words
        ..paint(canvas, Offset(s.x + 1, s.row * flow.pitch + ShelfFlow.top + flow.tall + 14))
        ..dispose();
    }
  }

  /// A money plant in a brass pot on one shelf, a globe on the next.
  void _trinket(Canvas canvas, Trinket t) {
    final foot = Offset(
      math.min((t.from + t.to) / 2, t.from + 60),
      t.row * flow.pitch + ShelfFlow.top + flow.tall,
    );
    final p = Paint();
    canvas
      ..save()
      ..translate(foot.dx, foot.dy);
    if (t.row.isEven) {
      for (final (i, a) in const [-1.1, -.62, -.2, .24, .68, 1.12].indexed) {
        final tip = Offset(math.sin(a) * 34, -34 - math.cos(a) * (30 + i % 3 * 7));
        final leaf = Path()
          ..moveTo(0, -24)
          ..quadraticBezierTo(tip.dx - 9, tip.dy + 12, tip.dx, tip.dy)
          ..quadraticBezierTo(tip.dx + 10, tip.dy + 14, 0, -24);
        canvas.drawPath(
          leaf,
          p..color = light.on(i.isEven ? const Color(0xFF3F9A5B) : const Color(0xFF2C7A4B)),
        );
      }
      canvas
        ..drawPath(
          Path()..addPolygon(const [
            Offset(-17, -28),
            Offset(17, -28),
            Offset(12, 0),
            Offset(-12, 0),
          ], true),
          p..color = light.brass,
        )
        ..drawPath(
          Path()..addPolygon(const [
            Offset(4, -28),
            Offset(17, -28),
            Offset(12, 0),
            Offset(5, 0),
          ], true),
          p..color = light.on(const Color(0xFFC08F2C)),
        )
        ..drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTRB(-20, -33, 20, -26), const Radius.circular(2)),
          p..color = light.brass,
        );
    } else {
      const c = Offset(0, -46);
      canvas
        ..drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTRB(-17, -5, 17, 0), const Radius.circular(2)),
          p..color = light.brass,
        )
        ..drawRect(const Rect.fromLTRB(-2, -20, 2, -4), p)
        ..drawCircle(c, 25, p..color = light.on(const Color(0xFF5AA9D6)))
        ..save()
        ..clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: 25)));
      p.color = light.on(const Color(0xFF7CC08A));
      canvas
        ..drawOval(Rect.fromCenter(center: c + const Offset(-12, -8), width: 25, height: 20), p)
        ..drawOval(Rect.fromCenter(center: c + const Offset(-6, 10), width: 13, height: 21), p)
        ..drawOval(Rect.fromCenter(center: c + const Offset(17, 3), width: 17, height: 27), p)
        ..drawRect(
          Rect.fromLTRB(9, c.dy - 26, 26, c.dy + 26),
          p..color = const Color(0xFF16324A).withValues(alpha: .18),
        )
        ..restore()
        ..drawArc(
          Rect.fromCircle(center: c, radius: 29),
          -1.1,
          2.9,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = light.brass,
        );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(CasePainter old) => true;
}
