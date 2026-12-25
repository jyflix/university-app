import '../../../core/core.dart';
import '../leave/leave_desk_page.dart';
import '../papers/seal_page.dart';
import '../pulse/parts.dart';

/// Opens a decision out of the slip somebody touched.
Future<void> openDecision(BuildContext sheet, Decision d) => sheet.pushPaper<void>(d.link.kind == LinkKind.leave ? LeaveDeskPage(d.link.id!) : SealPage(d.link.id!), paper: d.paper, link: d.link);
