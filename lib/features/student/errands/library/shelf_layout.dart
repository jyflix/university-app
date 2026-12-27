import 'dart:math' as math;

import '../../../../core/core.dart';

/// One place on the shelf: a copy of a book, or the mint card that stands in
/// for it while every copy is out.
class Spine {
  Spine(this.book, this.box, {this.words, this.lean = 0, this.art});
  final Book book;

  /// Place on the shelf as if it stood straight. The bottom is the shelf.
  final Rect box;

  /// What the card says: when the first copy comes back. Null for a real book.
  final TextPainter? words;

  /// Radians it rests against its left neighbour.
  final double lean;
  final SpineArt? art;

  bool get isCard => art == null;
}

/// A shape on one of the upper shelves. Row 0 is the lowest of them, [tall] a
/// share of its height, [tone] a shade of the dark.
typedef QuietBook = ({double x, double width, int row, double tall, int tone});

enum Prop { plant, globe, pile, bell }

/// Where every book stands, in pixels from the left end of the room. The case
/// is as wide as the collection.
class ShelfLayout {
  ShelfLayout({
    required this.spines,
    required this.sections,
    required this.props,
    required this.quiet,
    required this.width,
  }) : plates = [
         for (final (code, _, _) in sections)
           _lay(
             LibraryStore.sectionName(code),
             T.style(13, 640, width: 98, height: 1.1).tint(const Color(0xFF33241F)),
           ),
       ];

  /// [tall] is the clear height of the shelf.
  factory ShelfLayout.of(
    LibraryStore library, {
    required double tall,
    required LibraryLight light,
  }) {
    final bySection = <String, List<Book>>{};
    for (final b in library.books) {
      (bySection[b.section] ??= []).add(b);
    }
    final codes = bySection.keys.toList()
      ..sort(
        (a, b) => bySection[b]!.length != bySection[a]!.length
            ? bySection[b]!.length - bySection[a]!.length
            : a.compareTo(b),
      );
    final spines = <Spine>[],
        sections = <(String, double, double)>[],
        props = <(Prop, double)>[],
        quiet = <QuietBook>[];
    var x = window + upright;
    for (final (i, code) in codes.indexed) {
      final from = x;
      x += 5;
      final books = bySection[code]!..sort((a, b) => a.shelf.compareTo(b.shelf));
      for (final b in books) {
        final free = library.available(b.id);
        if (free <= 0) {
          final back = library.loans
              .where((l) => l.bookId == b.id && l.out)
              .map((l) => l.dueAt)
              .fold<DateTime?>(null, (m, d) => m == null || d.isBefore(m) ? d : m);
          spines.add(
            Spine(
              b,
              Rect.fromLTWH(x + 3, tall * .42, 25, tall * .58),
              words: _lay(
                'Back ${Fmt.dayMonth(back ?? library.now)}',
                T.style(13, 720, width: 84, height: 1.15).tint(Hues.slipInk),
                tall * .58 - 20,
              ),
            ),
          );
          x += 31;
          continue;
        }
        final size = spineSize(b, tall);
        // Two of a kind are enough to show there are more.
        for (var c = 0; c < math.min(2, free); c++) {
          final last = b == books.last && c == math.min(2, free) - 1 && spines.isNotEmpty;
          final lean = last ? .17 : 0.0;
          if (last) x += size.height * math.sin(lean);
          spines.add(
            Spine(
              b,
              Offset(x, tall - size.height) & size,
              lean: lean,
              art: SpineArt(b, size, light: light.on),
            ),
          );
          x += size.width + .8;
        }
      }
      x += 12;
      props.add((Prop.values[i % Prop.values.length], x + 27));
      x += 60;
      sections.add((code, from, x));
      x += upright;
    }
    // Books out of reach on the upper shelves, only shapes.
    final d = Dice(91);
    for (final (_, from, to) in sections) {
      for (var row = 0; row < 3; row++) {
        for (var at = from + 4; at < to - 12;) {
          final w = 11.0 + d.next(15);
          if (at + w > to - 3) break;
          if (!d.chance(.1)) {
            quiet.add((x: at, width: w, row: row, tall: .55 + d.unit() * .33, tone: d.next(4)));
          }
          at += w + 1;
        }
      }
    }
    return ShelfLayout(
      spines: spines,
      sections: sections,
      props: props,
      quiet: quiet,
      width: x + 26,
    );
  }

  /// Width of the window bay at the left end, and of the boards between
  /// sections.
  static const window = 148.0, upright = 13.0;

  final List<Spine> spines;

  static TextPainter _lay(String text, TextStyle style, [double most = double.infinity]) =>
      TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: most);

  /// (code, from, to)
  final List<(String, double, double)> sections;

  /// The name on the brass plate under each section.
  final List<TextPainter> plates;
  final List<(Prop, double)> props;

  final List<QuietBook> quiet;
  final double width;

  /// The place at [x], or the nearest one within reach of a finger.
  int? at(double x) {
    int? best;
    var gap = 14.0;
    for (final (i, s) in spines.indexed) {
      final d = x < s.box.left ? s.box.left - x : (x > s.box.right ? x - s.box.right : 0.0);
      if (d < gap) (best, gap) = (i, d);
    }
    return best;
  }

  void dispose() {
    for (final s in spines) {
      s.art?.dispose();
      s.words?.dispose();
    }
    for (final p in plates) {
      p.dispose();
    }
  }
}
