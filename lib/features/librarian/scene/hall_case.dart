import 'dart:math' as math;

import '../../../core/core.dart';
import 'desk_plan.dart';

/// One place in the bookcase behind the desk.
class Slot {
  const Slot(this.book, this.box, {this.loan, this.days = 0});
  final Book book;

  /// Where it stands, in the units of [DeskPlan].
  final Rect box;

  /// The loan of the copy that belongs here. Null while it stands on the shelf.
  final Loan? loan;

  /// How many days the copy is late. 0 while it is not.
  final int days;

  bool get late => days > 0;
}

/// The whole collection on two shelves, two places for every title. If a copy
/// is out, its place shows it: a mint card while there is time, a dark gap once
/// it is late. Nothing moves up, so a book always goes back into its own gap.
class HallCase {
  HallCase(LibraryStore library, DeskPlan plan) {
    final books = [...library.books]..sort((a, b) => a.shelf.compareTo(b.shelf));
    final from = plan.caseFrom + 7, room = plan.w - 7 - from;
    double wide(Book b) => 6 + b.thick * 6.5;
    final total = books.fold(0.0, (s, b) => s + wide(b) * 2 + 1);
    final scale = (room * 1.94 / total).clamp(.6, 1.6);
    var x = from, row = 0;
    for (final b in books) {
      final w = wide(b) * scale;
      if (x + w * 2 > from + room + 1 && row == 0) (x, row) = (from, 1);
      final out = [
        for (final l in library.openLoans)
          if (l.bookId == b.id) l,
      ];
      for (var i = 0; i < 2; i++) {
        final h = math.min(DeskPlan.row - 2, (DeskPlan.row - 3) * (.52 + b.height * .48));
        final loan = i < out.length && (i == 0 || library.available(b.id) == 0) ? out[i] : null;
        slots.add(
          Slot(
            b,
            Rect.fromLTWH(x, DeskPlan.boards[row] - h, w, h),
            loan: loan,
            days: loan?.daysLate(library.now) ?? 0,
          ),
        );
        x += w;
      }
      x += scale;
    }
  }

  final List<Slot> slots = [];

  /// The gap or card nearest to a finger at [at], in units. Null when none is
  /// close.
  Slot? gapAt(Offset at) {
    Slot? best;
    var near = 26.0;
    for (final s in slots) {
      if (s.loan == null || at.dy < s.box.top - 8 || at.dy > s.box.bottom + 8) continue;
      final d = (s.box.center.dx - at.dx).abs();
      if (d < near) (best, near) = (s, d);
    }
    return best;
  }

  /// The place where a returned copy of [bookId] slides in.
  Slot? home(String bookId) => slots.where((s) => s.book.id == bookId).firstOrNull;

  /// A text that changes whenever the picture has to be painted again.
  late final String key = [for (final s in slots) '${s.book.id}${s.loan?.id ?? ''}${s.days}']
      .join();
}
