import 'package:campus/core/core.dart';
import 'package:campus/features/shared/requests/requests.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

/// Shows [link] the way the app would, with links between requests working.
Future<({Campus campus, Session session})> open(
  WidgetTester tester,
  AppLink link, {
  Role role = Role.student,
  Brightness b = Brightness.light,
  Size size = const Size(390, 844),
  double scale = 1,
  bool calm = false,
  DateTime? at,
  void Function(Campus c)? set,
}) async {
  await loadFonts();
  usePhone(tester, size: size);
  final t = testCampus(role: role, at: at);
  set?.call(t.campus);
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    stage(
      campus: t.campus,
      session: t.session,
      brightness: b,
      textScale: scale,
      calm: calm,
      onLink: (c, l) =>
          Navigator.of(c).push(MaterialPageRoute<void>(builder: (c) => requestsPage(c, l)!)),
      child: Builder(builder: (c) => requestsPage(c, link)!),
    ),
  );
  await settle(tester);
  return t;
}

const tall = Size(390, 1500);
const small = Size(360, 690);

/// Pictures of the slips people fill in, and of what becomes of them.
void main() {
  testWidgets('things', (tester) async {
    await loadFonts();
    usePhone(tester, size: const Size(1520, 1460));
    final t = testCampus(role: Role.student);
    await tester.pumpWidget(
      stage(
        campus: t.campus,
        session: t.session,
        child: ColoredBox(
          color: const Color(0xFFF3D9B8),
          child: LivePaint(of: 0, (canvas, size, time) {
            for (final (r, kind) in JobKind.values.indexed) {
              for (final (i, f) in [null, ...Fault.of(kind)].indexed) {
                canvas
                  ..save()
                  ..translate(40 + i * 210, 30 + r * 178)
                  ..scale(1.5);
                paintThing(
                  canvas,
                  kind,
                  const IndoorLight(night: false),
                  time,
                  fault: f,
                  run: i == 0 ? 1 : 0,
                );
                canvas.restore();
              }
            }
          }),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await shoot(tester, 'things', dpr: 1.4);
  });

  for (final (name, b, size, scale) in [
    ('light', Brightness.light, const Size(390, 844), 1.0),
    ('dark', Brightness.dark, const Size(390, 844), 1.0),
    ('small', Brightness.light, small, 1.3),
  ]) {
    testWidgets('repairs $name', (tester) async {
      await open(tester, const AppLink(LinkKind.job), b: b, size: size, scale: scale);
      await shoot(tester, 'repairs_$name', dpr: 1.5);
    });
  }

  testWidgets('job states', (tester) async {
    final t = await open(tester, const AppLink(LinkKind.job, 'jb-3'), size: tall);
    await shoot(tester, 'job_1_given', dpr: 1.2);
    t.campus.jobs.start('jb-3');
    await settle(tester);
    await shoot(tester, 'job_2_started', dpr: 1.2);
    t.campus.jobs.finish('jb-3', note: 'New bearing. It hums now.');
    await settle(tester, const Duration(seconds: 6));
    await shoot(tester, 'job_3_done', dpr: 1.2);
    await tester.tap(find.text('It works'));
    await settle(tester);
    await shoot(tester, 'job_4_confirmed', dpr: 1.2);
  });

  testWidgets('job form', (tester) async {
    await open(tester, const AppLink(LinkKind.job));
    await tester.tap(find.text('Ask for a repair'));
    await settle(tester);
    await shoot(tester, 'jobform_0', dpr: 1.2);
    for (final k in ['Power', 'Furniture', 'Wi-Fi', 'Cleaning', 'Door or other']) {
      await tester.tap(find.text(k));
      await settle(tester, const Duration(seconds: 1));
      await shoot(tester, 'part_$k', dpr: 1);
      await tester.ensureVisible(find.text('It is something else'));
      await settle(tester, const Duration(seconds: 1));
      await tester.tap(find.text('It is something else'));
      await settle(tester, const Duration(seconds: 1));
    }
    await tester.tap(find.text('Water'));
    await settle(tester, const Duration(seconds: 1));
    await shoot(tester, 'jobform_1', dpr: 1.2);
    await tester.tap(find.text('It drips'));
    await settle(tester, const Duration(seconds: 1));
    await shoot(tester, 'jobform_2', dpr: 1.2);
    await tester.tap(find.text('Next'));
    await settle(tester, const Duration(seconds: 1));
    await shoot(tester, 'jobform_3', dpr: 1.2);
  });

  for (final (name, b, size, scale) in [
    ('light', Brightness.light, const Size(390, 844), 1.0),
    ('dark', Brightness.dark, const Size(390, 844), 1.0),
    ('small', Brightness.light, small, 1.3),
  ]) {
    testWidgets('clinic $name', (tester) async {
      final t = await open(tester, const AppLink(LinkKind.visit), b: b, size: size, scale: scale);
      await shoot(tester, 'clinic_${name}_0', dpr: 1.3);
      final v = t.campus.health.book(
        personId: Cast.student,
        reason: 'Headache',
        at: t.campus.clock.now,
      );
      await settle(tester);
      await shoot(tester, 'clinic_${name}_1', dpr: 1.3);
      t.campus.health.arrive(v.id);
      await settle(tester);
      await shoot(tester, 'clinic_${name}_2', dpr: 1.3);
    });
  }

  testWidgets('clinic flow', (tester) async {
    final t = await open(tester, const AppLink(LinkKind.visit), size: const Size(390, 1300));
    final health = t.campus.health;
    final v = health.book(personId: Cast.student, reason: 'Headache', at: t.campus.clock.now);
    await settle(tester);
    health.arrive(v.id);
    await settle(tester);
    health.callNext();
    for (final ms in [200, 500, 900]) {
      await settle(tester, Duration(milliseconds: ms == 200 ? 200 : 300));
      await shoot(tester, 'clinicflow_0_$ms', dpr: 1);
    }
    await settle(tester);
    health.finish('vt-1', note: 'Rest.');
    health.callNext(v.id);
    await settle(tester);
    await shoot(tester, 'clinicflow_1_inside', dpr: 1);
    health.finish(
      v.id,
      note: 'Too little sleep. Drink water, stay off the phone tonight.',
      medicines: {'Paracetamol 500': 'when needed'},
      restDays: 2,
      temperature: 37.4,
    );
    await settle(tester, const Duration(seconds: 6));
    await shoot(tester, 'clinicflow_2_note', dpr: 1);
  });

  testWidgets('visit form', (tester) async {
    await open(tester, const AppLink(LinkKind.visit));
    await tester.tap(find.text('See the doctor'));
    await settle(tester);
    await shoot(tester, 'visitform_0', dpr: 1.2);
    await tester.tap(find.text('I feel hot'));
    await settle(tester, const Duration(seconds: 1));
    await tester.tap(find.text('Next'));
    await settle(tester, const Duration(seconds: 1));
    await shoot(tester, 'visitform_1', dpr: 1.2);
    await tester.tap(find.text('I am coming now'));
    await settle(tester, const Duration(seconds: 1));
    await tester.tap(find.text('Done'));
    await settle(tester, const Duration(seconds: 1));
    await shoot(tester, 'visitform_2', dpr: 1.2);
  });

  for (final (name, b, size, scale, at) in [
    ('light', Brightness.light, const Size(390, 844), 1.0, DateTime(2026, 7, 14, 10, 20)),
    ('dark', Brightness.dark, const Size(390, 844), 1.0, DateTime(2026, 7, 14, 18, 10)),
    ('small', Brightness.light, small, 1.3, DateTime(2026, 7, 14, 10, 20)),
  ]) {
    testWidgets('leave $name', (tester) async {
      await open(
        tester,
        const AppLink(LinkKind.leave),
        role: Role.teacher,
        b: b,
        size: size,
        scale: scale,
        at: at,
      );
      await shoot(tester, 'leave_$name', dpr: 1.3);
    });
  }

  testWidgets('leave form', (tester) async {
    final t = await open(
      tester,
      const AppLink(LinkKind.leave),
      role: Role.teacher,
      size: const Size(390, 1240),
    );
    await tester.tap(find.text('Ask for leave'));
    await settle(tester);
    await shoot(tester, 'leaveform_0', dpr: 1);
    final g = await tester.startGesture(tester.getCenter(find.text('16').first));
    for (var i = 0; i < 12; i++) {
      await g.moveBy(const Offset(9, 0));
      await tester.pump(const Duration(milliseconds: 30));
    }
    await tester.pump(const Duration(milliseconds: 300));
    await shoot(tester, 'leaveform_1', dpr: 1);
    await g.up();
    await settle(tester);
    await tester.tap(find.text('Next'));
    await settle(tester, const Duration(seconds: 1));
    await tester.tap(find.text('Conference'));
    await settle(tester, const Duration(seconds: 1));
    await tester.tap(find.text('Next'));
    await settle(tester, const Duration(seconds: 1));
    await shoot(tester, 'leaveform_2', dpr: 1);
    await tester.tap(find.text('Dr. Anjali Shenoy'));
    await settle(tester, const Duration(seconds: 2));
    await shoot(tester, 'leaveform_3', dpr: 1);
    await tester.tap(find.text('Tear off and send'));
    await settle(tester, const Duration(seconds: 4));
    await shoot(tester, 'leaveform_4', dpr: 1);
    t.campus.leave.decide(t.campus.leave.of(Cast.teacher).first.id, approve: true);
    await settle(tester, const Duration(seconds: 6));
    await shoot(tester, 'leaveform_5', dpr: 1);
  });

  for (final (name, b, size, scale, at) in [
    ('light', Brightness.light, const Size(390, 844), 1.0, DateTime(2026, 7, 14, 10, 20)),
    ('dark', Brightness.dark, const Size(390, 844), 1.0, DateTime(2026, 7, 14, 19, 40)),
    ('small', Brightness.light, small, 1.3, DateTime(2026, 7, 14, 10, 20)),
  ]) {
    testWidgets('visitors $name', (tester) async {
      final t = await open(
        tester,
        const AppLink(LinkKind.visitor),
        role: Role.teacher,
        b: b,
        size: size,
        scale: scale,
        at: at,
      );
      final v = t.campus.gate.invite(
        name: 'Meera Nair',
        phone: '12450 11223',
        purpose: 'Meeting',
        hostId: Cast.teacher,
        expectedAt: at.add(const Duration(minutes: 90)),
      );
      await settle(tester, const Duration(seconds: 3));
      await shoot(tester, 'visitors_${name}_0', dpr: 1.3);
      tester.element(find.byType(Scaffold).last).openLink(AppLink(LinkKind.visitor, v.id));
      await settle(tester, const Duration(seconds: 3));
      await shoot(tester, 'visitors_${name}_1', dpr: 1.3);
      if (name == 'light') {
        await tester.tap(find.text('Send the pass'));
        for (final i in [0, 1, 2]) {
          await settle(tester, const Duration(milliseconds: 430));
          await shoot(tester, 'visitors_${name}_2$i', dpr: 1);
        }
        await settle(tester, const Duration(seconds: 4));
        await shoot(tester, 'visitors_${name}_3', dpr: 1);
        t.campus.gate.checkIn(v.id);
        await settle(tester, const Duration(milliseconds: 700));
        await shoot(tester, 'visitors_${name}_4', dpr: 1);
        await settle(tester, const Duration(seconds: 6));
        await shoot(tester, 'visitors_${name}_5', dpr: 1);
      }
    });
  }

  testWidgets('visitor form', (tester) async {
    await open(tester, const AppLink(LinkKind.visitor), role: Role.guardian);
    await shoot(tester, 'visitorform_0', dpr: 1);
    await tester.tap(find.text('I am coming to see Ira'));
    await settle(tester);
    await shoot(tester, 'visitorform_1', dpr: 1);
    await tester.tap(find.text('Coming to see Ira'));
    await settle(tester, const Duration(seconds: 1));
    await tester.tap(find.text('Next'));
    await settle(tester, const Duration(seconds: 1));
    await shoot(tester, 'visitorform_2', dpr: 1);
  });

  for (final (name, b, size, scale) in [
    ('light', Brightness.light, const Size(390, 844), 1.0),
    ('dark', Brightness.dark, const Size(390, 844), 1.0),
    ('small', Brightness.light, small, 1.3),
  ]) {
    testWidgets('parcels $name', (tester) async {
      final t = await open(tester, const AppLink(LinkKind.parcel), b: b, size: size, scale: scale);
      t.campus.gate.receive(personId: Cast.student, carrier: 'Town Post', note: 'Letter');
      t.campus.gate.receive(personId: Cast.student, carrier: 'Paperkite', note: 'Books');
      await settle(tester, const Duration(seconds: 6));
      await shoot(tester, 'parcels_${name}_0', dpr: 1.2);
      tester.element(find.byType(Scaffold).last).openLink(const AppLink(LinkKind.parcel, 'pc-1'));
      await settle(tester, const Duration(seconds: 2));
      await shoot(tester, 'parcels_${name}_1', dpr: 1.2);
      t.campus.gate.handOver('pc-1', t.campus.gate.parcel('pc-1').otp);
      if (name == 'light') {
        await settle(tester, const Duration(milliseconds: 420));
        await shoot(tester, 'parcels_${name}_2', dpr: 1.2);
      }
      await settle(tester, const Duration(seconds: 6));
      await shoot(tester, 'parcels_${name}_3', dpr: 1.2);
    });
  }

  testWidgets('parcels empty', (tester) async {
    for (final b in Brightness.values) {
      await open(tester, const AppLink(LinkKind.parcel), role: Role.cafeteria, b: b);
      await shoot(tester, 'parcelsempty_${b.name}', dpr: 1);
    }
  });

  for (final (name, b, size, scale) in [
    ('light', Brightness.light, const Size(390, 844), 1.0),
    ('dark', Brightness.dark, const Size(390, 844), 1.0),
    ('small', Brightness.light, small, 1.3),
  ]) {
    testWidgets('others $name', (tester) async {
      final t = await open(
        tester,
        const AppLink(LinkKind.order),
        role: Role.accounts,
        b: b,
        size: size,
        scale: scale,
      );
      await shoot(tester, 'others_${name}_desk', dpr: 1);
      final c = t.campus;
      final ids = {
        LinkKind.outpass: c.outpass.all.first.id,
        LinkKind.order: c.canteen.orders.first.id,
        LinkKind.invoice: c.finance.all.first.id,
        LinkKind.loan: c.library.loans.first.id,
        LinkKind.paper: c.papers.all.first.id,
        LinkKind.leave: 'lv-1',
        LinkKind.visitor: 'vs-1',
        LinkKind.parcel: 'pc-1',
        LinkKind.visit: 'vt-1',
        LinkKind.applicant: c.admissions.all.first.id,
        LinkKind.work: 'w-2',
        LinkKind.poll: c.polls.all.first.id,
        LinkKind.register: c.timetable.teacherDay(Cast.teacher, c.clock.now).first.id,
        LinkKind.result: 't3',
        LinkKind.job: 'gone',
      };
      for (final MapEntry(key: kind, value: id) in ids.entries) {
        final page = requestsPage(tester.element(find.byType(Scaffold).last), AppLink(kind, id));
        tester.element(find.byType(Scaffold).last).push(page!).ignore();
        await settle(tester, const Duration(seconds: 1));
        await shoot(tester, 'others_${name}_$kind', dpr: 1);
        tester.state<NavigatorState>(find.byType(Navigator).last).pop();
        await settle(tester, const Duration(seconds: 1));
      }
    });
  }

  testWidgets('edges', (tester) async {
    DateTime at(int h) => DateTime(2026, 7, 14, h, 20);
    // A long queue, seen from its end.
    var t = await open(
      tester,
      const AppLink(LinkKind.visit),
      size: small,
      scale: 1.3,
      set: (c) {
        for (final id in ['s-3', 's-5', 's-8', Cast.student]) {
          c.health.arrive(c.health.book(personId: id, reason: 'Headache', at: c.clock.now).id);
        }
        c.health.callNext();
      },
    );
    await shoot(tester, 'edge_queue', dpr: 1);
    t = await open(
      tester,
      const AppLink(LinkKind.visit),
      b: Brightness.dark,
      set: (c) => c.health.book(
        personId: Cast.student,
        reason: 'Sore wrist',
        at: DateTime(2026, 7, 15, 9, 30),
      ),
    );
    await shoot(tester, 'edge_tomorrow', dpr: 1);
    t = await open(
      tester,
      const AppLink(LinkKind.visitor),
      role: Role.teacher,
      at: at(17),
      size: const Size(390, 1100),
      set: (c) {
        for (final (i, n) in const [
          'Rohan Iyer',
          'Prof. Annamalai Subramanian',
          'Zeel Sheth',
          'Om Prakash',
          'Li Wei',
        ].indexed) {
          final v = c.gate.invite(
            name: n,
            phone: '9845011223',
            purpose: 'Meeting',
            hostId: Cast.teacher,
            expectedAt: at(17).add(Duration(minutes: 5 * i)),
          );
          if (i < 2) c.gate.checkIn(v.id);
          if (i == 4) c.gate.turnAway(v.id);
        }
      },
    );
    await settle(tester, const Duration(seconds: 6));
    await shoot(tester, 'edge_visitors', dpr: 1);
    t = await open(
      tester,
      const AppLink(LinkKind.leave, 'lv-9'),
      role: Role.warden,
      at: at(6),
      set: (c) => c.leave.all.clear(),
    );
    await shoot(tester, 'edge_leave_gone', dpr: 1);
    t = await open(tester, const AppLink(LinkKind.leave), role: Role.warden, at: at(6));
    final leave = t.campus.leave.ask(
      personId: Cast.warden,
      from: DateTime(2026, 7, 20),
      to: DateTime(2026, 7, 24),
      reason: 'Moving house',
    );
    t.campus.leave.decide(leave.id, approve: false);
    await settle(tester, const Duration(seconds: 6));
    tester.element(find.byType(Scaffold).last).openLink(AppLink(LinkKind.leave, leave.id));
    await settle(tester);
    await shoot(tester, 'edge_leave_declined', dpr: 1);
    for (final (role, name) in [
      (Role.cafeteria, 'cook'),
      (Role.teacher, 'teacher'),
      (Role.librarian, 'librarian'),
    ]) {
      await open(
        tester,
        const AppLink(LinkKind.job),
        role: role,
        b: role == Role.teacher ? Brightness.dark : Brightness.light,
        calm: true,
      );
      await shoot(tester, 'edge_repairs_$name', dpr: 1);
    }
  });
}
