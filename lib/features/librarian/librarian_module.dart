import 'dart:async';

import '../../core/core.dart';
import 'back/take_back_page.dart';
import 'desk/desk_page.dart';
import 'lend/lend_page.dart';
import 'loan/loan_page.dart';
import 'room/room_page.dart';
import 'shelves/add_book_page.dart';
import 'shelves/shelves_page.dart';
import 'wish/wish_page.dart';

/// Leela's library: the issue desk, the shelves and the reading room.
final librarianModule = RoleModule(
  tabs: [
    RoleTab(
      label: 'Desk',
      icon: Icons.approval_outlined,
      activeIcon: Icons.approval_rounded,
      builder: (_) => const DeskPage(),
      badge: _kept,
    ),
    RoleTab(
      label: 'Shelves',
      icon: Icons.menu_book_outlined,
      activeIcon: Icons.menu_book_rounded,
      builder: (_) => const ShelvesPage(),
      badge: _late,
    ),
    RoleTab(
      label: 'Room',
      icon: Icons.event_seat_outlined,
      activeIcon: Icons.event_seat_rounded,
      builder: (_) => const RoomPage(),
    ),
  ],
  pageFor: (context, link) => switch (link) {
    AppLink(kind: LinkKind.loan, :final id?) when id.startsWith(Hold.mark) => switch (context
        .campus
        .library
        .hold(id)) {
      final h? => LendPage(
        who: context.campus.people.byId(h.personId),
        book: context.campus.library.book(h.bookId),
      ),
      null => const DeskPage(),
    },
    AppLink(kind: LinkKind.loan, :final id?) when id.startsWith(BookWish.mark) => WishPage(id),
    AppLink(kind: LinkKind.loan, :final id?) => LoanPage(id),
    AppLink(kind: LinkKind.loan) => const DeskPage(),
    _ => null,
  },
  deeds: [
    Deed(
      'Lend a book',
      icon: Icons.approval_rounded,
      words: 'issue stamp borrow give out checkout loan',
      go: (row) => unawaited(row.push(const LendPage())),
    ),
    Deed(
      'Take a book back',
      icon: Icons.move_to_inbox_rounded,
      words: 'return fine late checkin receive',
      go: (row) => unawaited(row.push(const TakeBackPage())),
    ),
    Deed(
      'Add a book',
      icon: Icons.library_add_rounded,
      words: 'new catalogue shelf spine buy',
      go: (row) => unawaited(addBookFrom(row)),
    ),
  ],
);

/// Books that can be handed over now.
int _kept(BuildContext context) {
  final library = context.watch<LibraryStore>();
  return library.holds.where(library.kept).length;
}

int _late(BuildContext context) => context.watch<LibraryStore>().overdue.length;
