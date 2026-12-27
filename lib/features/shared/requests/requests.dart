import '../../../core/core.dart';
import 'beds/bed_form.dart';
import 'beds/bed_page.dart';
import 'clinic/clinic_page.dart';
import 'leave/leave_page.dart';
import 'others/item_page.dart';
import 'parcels/parcel_page.dart';
import 'repairs/job_page.dart';
import 'repairs/my_repairs.dart';
import 'visitors/visitor_page.dart';

/// The page for a [link] to something people ask for: repairs, a doctor, leave,
/// visitors, parcels, beds. Whoever asked gets the full page. Most slips of
/// other people can only be read, on an [ItemPage]. Null when the link is about
/// something else.
Widget? requestsPage(BuildContext context, AppLink link) {
  final campus = context.campus;
  final me = context.me;
  switch (link) {
    case AppLink(kind: LinkKind.job, :final id):
      return id == null ? const MyRepairs() : JobPage(id);
    case AppLink(kind: LinkKind.visit, :final id):
      return id == null || campus.health.visits.any((v) => v.id == id && v.personId == me.id)
          ? ClinicPage(id: id)
          : ItemPage(link.kind, id);
    case AppLink(kind: LinkKind.leave, :final id):
      // Students are never on leave, and guardians do not work here.
      if (id == null) {
        return me.role == Role.student || me.role == Role.guardian
            ? const DeskPage(LinkKind.leave)
            : const LeavePage();
      }
      return campus.leave.all.any((l) => l.id == id && l.personId == me.id)
          ? LeavePage(id: id)
          : ItemPage(link.kind, id);
    case AppLink(kind: LinkKind.visitor, :final id):
      return id == null ||
              campus.gate.visitors.any(
                (v) => v.id == id && (v.hostId == me.id || v.hostId == me.wardId),
              )
          ? VisitorPage(id: id)
          : ItemPage(link.kind, id);
    case AppLink(kind: LinkKind.parcel, :final id):
      return id == null || campus.gate.parcels.any((p) => p.id == id && p.personId == me.id)
          ? ParcelPage(id: id)
          : ItemPage(link.kind, id);
    case AppLink(kind: LinkKind.bed, :final id):
      return id == null && me.room != null ? const BedForm() : BedPage(id ?? '');
    case AppLink(:final kind, :final id):
      if (!DeskPage.knows(kind)) return null;
      // A wallet has no number of its own.
      return id == null || kind == LinkKind.wallet ? DeskPage(kind) : ItemPage(kind, id);
  }
}
