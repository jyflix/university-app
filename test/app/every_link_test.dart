import 'package:campus/app/app.dart';
import 'package:campus/app/role_shell.dart';
import 'package:campus/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

/// Whatever anyone on campus is told about can be opened by whoever is told.
/// Follows every kind of link as every role and expects a page each time, also
/// when the thing itself is gone.
void main() {
  setUpAll(loadFonts);
  Map<String, List<String?>> links(Campus c) => {
        LinkKind.outpass: [null, for (final p in c.outpass.all) p.id],
        LinkKind.order: [null, c.canteen.orders.first.id, c.canteen.orders.last.id],
        LinkKind.register: [null, c.timetable.sectionDay('CS-2A', c.clock.now).first.id],
        LinkKind.work: [null, for (final a in c.work.all.take(3)) a.id],
        LinkKind.result: [null, for (final t in ExamStore.terms) t.id],
        LinkKind.invoice: [null, c.finance.outstanding.first.id, c.finance.paid.first.id],
        LinkKind.wallet: [null],
        LinkKind.visitor: [null, for (final v in c.gate.visitors) v.id],
        LinkKind.parcel: [null, for (final p in c.gate.parcels) p.id],
        LinkKind.alert: [c.safety.alerts.first.id],
        LinkKind.job: [null, for (final j in c.jobs.all.take(5)) j.id],
        LinkKind.applicant: [null, for (final s in Stage.values) c.admissions.at(s).first.id],
        LinkKind.loan: [null, c.library.openLoans.first.id],
        LinkKind.trip: [null, for (final r in TransitStore.routes) r.id],
        LinkKind.visit: [null, for (final v in c.health.visits) v.id],
        LinkKind.notice: [null, c.board.notices.first.id],
        LinkKind.event: [null, for (final e in c.board.events) e.id],
        LinkKind.thread: [null, c.chat.threads.first.id],
        LinkKind.leave: [null, c.leave.all.first.id],
        LinkKind.paper: [null, for (final p in c.papers.all) p.id],
        LinkKind.found: [null, c.board.found.first.id],
        LinkKind.poll: [null, if (c.polls.all.isNotEmpty) c.polls.all.first.id],
        LinkKind.bed: [null, c.hostel.askForBed(Cast.student, why: 'It is loud at night').id],
        LinkKind.person: [null, Cast.teacher, Cast.student],
        LinkKind.call: [Cast.guard],
        LinkKind.write: [null, Cast.warden, Cast.guard],
        LinkKind.inbox: [null],
        LinkKind.card: [null],
        LinkKind.map: [null, for (final p in University.places) p.id],
        LinkKind.settings: [null],
        LinkKind.sos: [null],
      };

  for (final role in Role.values) {
    testWidgets('as ${role.name}', (tester) async {
      usePhone(tester, size: const Size(360, 690), dpr: 1);
      final t = testCampus(role: role);
      await tester.pumpWidget(CampusApp(campus: t.campus, session: t.session, alive: false));
      await settle(tester, const Duration(milliseconds: 600));
      final shell = tester.element(find.byType(RoleShell));
      final nav = Navigator.of(shell);
      final dead = <String>[];
      for (final MapEntry(key: kind, value: ids) in links(t.campus).entries) {
        for (final id in [...ids, if (ids.any((id) => id != null)) 'gone']) {
          final link = AppLink(kind, id);
          shell.openLink(link);
          await settle(tester, const Duration(milliseconds: 700));
          if (!nav.canPop()) {
            dead.add('$link');
            continue;
          }
          nav.popUntil((r) => r.isFirst);
          await settle(tester, const Duration(milliseconds: 500));
        }
      }
      expect(dead, isEmpty, reason: 'These links open nothing');
    });
  }
}
