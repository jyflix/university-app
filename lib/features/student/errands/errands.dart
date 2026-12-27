import '../../../core/core.dart';
import 'library/library_page.dart';
import 'library/loan_page.dart';
import 'papers/paper_page.dart';
import 'papers/papers_page.dart';

/// The student's page for a [link] to the library (a loan or a reservation) or
/// to the registrar (a certificate). Without an id, or with one that is not
/// known, it is the overview. Returns null for every other kind of link.
Widget? errandsPage(BuildContext context, AppLink link) => switch (link) {
  AppLink(kind: LinkKind.loan, :final id?)
      when context.campus.library.loans.any((l) => l.id == id) =>
    LoanPage(id),
  AppLink(kind: LinkKind.loan) => const LibraryPage(),
  AppLink(kind: LinkKind.paper, :final id?) when context.campus.papers.all.any((p) => p.id == id) =>
    PaperPage(id: id),
  AppLink(kind: LinkKind.paper) => const PapersPage(),
  _ => null,
};
