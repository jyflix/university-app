import '../../../core/core.dart';
import '../leave/leave_desk_page.dart';
import '../papers/offer_seal_page.dart';
import '../papers/seal_page.dart';
import '../pulse/parts.dart';

/// Opens a decision out of the slip somebody touched.
Future<void> openDecision(BuildContext sheet, Decision d) {
  final id = d.link.id!;
  final page = switch (d.link.kind) {
    LinkKind.leave => LeaveDeskPage(id),
    LinkKind.applicant => OfferSealPage(id),
    _ => SealPage(id),
  };
  return sheet.pushPaper<void>(page, paper: d.paper, link: d.link);
}
