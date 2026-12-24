import '../../../core/core.dart';
import 'bus/bus_page.dart';
import 'library/library_page.dart';
import 'library/loan_page.dart';
import 'papers/paper_page.dart';
import 'papers/papers_page.dart';

/// Pages for the library, the bus and the registrar's office.
Widget? errandsPage(BuildContext context, AppLink link) => switch (link) {
      AppLink(kind: LinkKind.loan, :final id?) when context.campus.library.loans.any((l) => l.id == id) => LoanPage(id),
      AppLink(kind: LinkKind.loan) => const LibraryPage(),
      AppLink(kind: LinkKind.trip, :final id) => BusPage(routeId: TransitStore.routes.any((r) => r.id == id) ? id : null),
      AppLink(kind: LinkKind.paper, :final id?) when context.campus.papers.all.any((p) => p.id == id) => PaperPage(id: id),
      AppLink(kind: LinkKind.paper) => const PapersPage(),
      _ => null,
    };
