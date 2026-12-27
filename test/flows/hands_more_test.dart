import 'package:campus/core/core.dart';
import 'package:campus/features/admin/pulse/parts.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/journey.dart';
import '../support/shots.dart';

/// One slip, many hands, second part: what teachers, the library and the
/// families pass on to each other. See `hands_test.dart`.
void main() {
  setUpAll(loadFonts);

  group('days off', () {
    testWidgets(
      'are asked for by Kavya and granted by Farhan, Arvind steps in and Ira hears of it once',
      (tester) async {
        final j = await Journey.begin(tester, Role.teacher);
        await j.tap(RegExp('days left this year'), then: 1200);
        await j.tap('Ask for leave', then: 1500);
        await j.drag('16', const Offset(52, 0));
        await j.tap('Next', then: 900);
        await j.tap('Family function', then: 400);
        await j.tap('Next', then: 900);
        j.sees('Free for 4 of 6');
        await j.tap('Prof. Arvind Bhosale', then: 900);
        j.sees('Prof. Arvind Bhosale can take 4 of 6. The others are cancelled.');
        await j.tap('Tear off and send', then: 2600);

        await j.handOver(Role.admin);
        j.sees('6 classes would stand open.');
        await j.tap('Grant, Arvind steps in', then: 2600);
        j.sees('Prof. Arvind Bhosale takes 4 of 6.');
        await j.look('The students know it already.');
        j.sees('Cancelled', times: 2);
        j.sees('Arvind', times: 4);

        await j.handOver(Role.teacher);
        j.sees('Off on Thursday');
        await j.look('Prof. Arvind Bhosale takes 4 of 6. The others are cancelled.');
        await j.become(Role.student);
        expect(j.unread.where((t) => t.contains('Data Structures')), [
          'Prof. Arvind Bhosale is taking Data Structures',
        ]);
        await j.mail('Prof. Arvind Bhosale is taking Data Structures');
        j.sees('In for Dr. Kavya Raman');
      },
    );

    testWidgets('of Nusrat are a class in Kavya’s own day', (tester) async {
      final j = await Journey.begin(
        tester,
        Role.admin,
        before: (c) => c.leave.ask(
          personId: 'p-nusrat',
          from: c.clock.now,
          to: c.clock.now,
          reason: 'A fever',
        ),
      );
      await j.mail('Dr. Nusrat Alam asked for leave');
      await j.tap('Dr. Kavya Raman', then: 600);
      await j.tap('Grant, Kavya steps in', then: 2600);
      await j.handOver(Role.teacher);
      j.sees('Probability and Statistics, CS-2A');
      j.sees(RegExp('^You stand in for Dr. Nusrat Alam'));
      expect(
        j.unread,
        isNot(contains('You stand in for Dr. Nusrat Alam')),
        reason: 'it is in front of her',
      );
      await j.home();
      await j.look('Banyan 301, in for Dr. Nusrat Alam');

      await j.later(const Duration(hours: 3, minutes: 45));
      await j.become(Role.teacher);
      j.sees('Banyan 301, in for Dr. Nusrat Alam. 45 min left');
      await j.become(Role.admin);
      j.sees(RegExp('^Dr. Nusrat Alam is on leave today. No class is left open'));
      await j.become(Role.student);
      await j.mail('Dr. Kavya Raman is taking Probability and Statistics');
      j.sees('In for Dr. Nusrat Alam');
    });

    testWidgets('that are declined say why, and those taken back leave the desk', (tester) async {
      final j = await Journey.begin(
        tester,
        Role.admin,
        before: (c) => c.leave.ask(
          personId: Cast.teacher,
          from: dayPlus(c.clock.now, 2),
          to: dayPlus(c.clock.now, 2),
          reason: 'Moving house',
        ),
      );
      await j.mail('Dr. Kavya Raman asked for leave');
      await j.tap('Not this time');
      await j.tap('It is an exam week', then: 2000);
      j.sees('Kavya stays');
      await j.handOver(Role.teacher);
      j.sees('“It is an exam week”');
      await j.tap('Ask for other days', then: 1500);
      await j.home();

      final again = j.campus.leave
          .ask(
            personId: Cast.teacher,
            from: dayPlus(j.campus.clock.now, 9),
            to: dayPlus(j.campus.clock.now, 9),
            reason: 'Moving house',
          )
          .id;
      await j.wait();
      await j.tap(RegExp('^Spread out'), then: 1200);
      await j.tap(RegExp('^Leave, '), then: 1200);
      await j.tap('Take it back', then: 1600);
      j.misses(RegExp('^Leave, '));
      expect(j.campus.leave.all.any((l) => l.id == again), isFalse);
      await j.become(Role.admin);
      expect(j.unread, isNot(contains('Dr. Kavya Raman asked for leave')));
    });
  });

  group('a class', () {
    testWidgets(
      'that Kavya moves is in the new room for Ira, for Sunil, for Farhan and on the map',
      (tester) async {
        final j = await Journey.begin(tester, Role.teacher, at: DateTime(2026, 7, 14, 9, 30));
        await j.tap('CS-2A, Data Structures', then: 900);
        await j.tap('Move it to another room');
        await j.tap('Banyan 206', then: 400);
        await j.tap('Move to Banyan 206', then: 1200);
        j.sees('Banyan 206, not Banyan 204');
        await j.become(Role.student);
        await j.mail('Data Structures moved to Banyan 206');
        j.sees('Moved from');
        await j.home();
        await j.later(const Duration(minutes: 25));
        j.sees('Data Structures in 5 min');
        j.sees('Banyan 206, not Banyan 204, at 10:00 am');
        await j.look('Banyan 206, not Banyan 204');

        await j.later(const Duration(minutes: 10));
        await j.become(Role.guardian);
        j.sees('Banyan 206, until 10:50 am');
        await j.tab('Campus');
        tester.element(find.byType(BloomNavBar)).openLink(const AppLink(LinkKind.map, 'banyan'));
        await j.wait(1600);
        j.sees('Data Structures, Banyan 206, until 10:50 am');
        await j.become(Role.admin);
        await j.tab('Desk');
        await j.tap('A class change', then: 1200);
        await j.look('Banyan 206, Dr. Kavya Raman');
      },
    );

    testWidgets('that Farhan cancels is an hour off for everyone, until he puts it back', (
      tester,
    ) async {
      final j = await Journey.begin(tester, Role.admin);
      await j.tab('Desk');
      await j.tap('A class change', then: 1200);
      await j.tap('Economics for Engineers, CS-2A', then: 900);
      await j.tap('Cancel this class');
      await j.tap('Cancel the class', then: 1200);
      j.sees('Cancelled');
      await j.become(Role.student);
      expect(j.unread.first, 'Economics for Engineers is cancelled');
      await j.look('Cancelled');

      j.campus.clock.shift += const Duration(minutes: 45);
      await j.become(Role.guardian);
      j.sees('Ira is free until 2');
      await j.become(Role.student);
      j.sees('Free until 2:00');
      await j.tab('Campus');
      j.sees('A quiet hour');

      j.campus.clock.shift = Duration.zero;
      await j.become(Role.admin);
      await j.tab('Desk');
      await j.tap('A class change', then: 1200);
      await j.tap('Economics for Engineers, CS-2A', then: 900);
      await j.tap('Put it back', then: 1200);
      await j.become(Role.student);
      expect(j.unread.where((t) => t.contains('Economics')), [
        'Economics for Engineers is back as planned',
      ]);
      await j.mail('Economics for Engineers is back as planned');
      j.misses('Not held');
    });
  });

  testWidgets('a register moves the same numbers for Ira, for Sunil and for Farhan', (
    tester,
  ) async {
    final j = await Journey.begin(tester, Role.admin);
    final (came, asked) = (cameToday(j.campus)!.came, cameToday(j.campus)!.asked);
    await j.become(Role.teacher);
    await j.tap('As a list');
    await j.tap(find.bySemanticsLabel('Ira: late'), then: 200);
    await j.tap(find.bySemanticsLabel('Ira: absent'), then: 200);
    await j.back();
    j.sees('1 absent, 1 excused. 34 to go.');
    await j.tap('Everyone else is here', then: 1200);
    await j.tap('Close the register', then: 1500);
    j.sees('34 of 36 came');

    await j.become(Role.student);
    await j.mail('Marked absent in Data Structures');
    j.sees('28 on the branch, 4 on the ground');
    j.sees('That is 88%. You can still miss 5.');
    await j.home();
    await j.tab('Study');
    j.sees('Econ is wilting');
    await j.look('It lets you into 4 of 5 exams');
    await j.tap('Hall ticket', then: 1600);
    j.sees('Came to 68%, it takes 75%');
    await j.look('Write to Prof. Thomas Varghese');

    await j.become(Role.guardian);
    j.sees('Ira is not in class');
    await j.mail('Ira missed Data Structures');
    j.sees('88% in Data Structures. Came to 28 of 32. Room to miss 5 more.');
    await j.home();
    await j.tab('Studies');
    await j.look('79% in all. An exam asks for 75%.');
    await j.tap('All 5');
    await j.look('Fri 10:00 am, not on the hall ticket yet');
    await j.become(Role.admin);
    j.sees(
      '${Fmt.percent((came + 34) / (asked + 35))} came to class today. Every register is closed.',
    );
  });

  testWidgets('a note from the doctor is in the register before the teacher asks', (tester) async {
    late String code;
    final j = await Journey.begin(
      tester,
      Role.teacher,
      before: (c) {
        code = c.timetable.nowOrNext('CS-2A', c.clock.now)!.id;
        c.health.finish(
          c.health.book(personId: Cast.student, reason: 'Fever', at: c.clock.now).id,
          note: 'Fever.',
          restDays: 2,
        );
      },
    );
    final tally = j.campus.attendance.tally(Cast.student, 'CS201'), held = tally.held;
    j.sees(RegExp('Ira and Meher have a doctor’s note'));
    await j.mail('Ira Sen rests for 2 days');
    j.sees(RegExp('^Rest until Thursday'));
    await j.home();
    await j.tap('As a list');
    await j.look('Doctor’s note, rest until Thursday');
    await j.back();
    await j.tap('Everyone else is here', then: 1200);
    await j.tap('Close the register', then: 1500);
    j.sees('34 of 36 came');

    expect(tally.held, held, reason: 'a class she is excused from does not count');
    await j.become(Role.student);
    tester.element(find.byType(BloomNavBar)).openLink(AppLink(LinkKind.register, code));
    await j.wait(1600);
    j.sees(find.byWidgetPredicate((w) => w is RubberStamp && w.text == 'EXCUSED'));
    await j.become(Role.guardian);
    expect(j.unread, contains('Ira saw the doctor'));
    expect(j.unread, isNot(contains('Ira missed Data Structures')));
  });

  group('an assignment', () {
    testWidgets('is set and marked by Kavya, and Ira and Sunil read the same red pen', (
      tester,
    ) async {
      final j = await Journey.begin(tester, Role.teacher);
      await j.tab('Marking');
      await j.tap('Set new work', then: 1500);
      await j.tap('CS-2A, Data Structures', then: 900);
      await j.type('Queue simulator');
      await j.tap('Next', then: 900);
      await j.type('Simulate the canteen queue at noon.');
      await j.tap('Next', then: 900);
      await j.tap('Next', then: 900);
      await j.tap('10', then: 900);
      await j.tap('Hand it out', then: 2600);
      j.sees('0 of 36 handed in');

      await j.become(Role.student);
      expect(j.letters.first.body, 'Queue simulator. Due Friday at 11:45\u00A0pm.');
      await j.mail('New work in Data Structures');
      await j.tap('Hand it in', then: 900);
      await j.tap('queue_simulator_ira.pdf', then: 400);
      await j.tap('Fold it and send', then: 3200);
      j.sees('On the teacher’s desk');

      await j.handOver(Role.teacher);
      j.sees('1 of 36 handed in');
      await j.tap('Mark 1 sheet', then: 1200);
      for (var i = 0; i < 3; i++) {
        await j.tap(Icons.add_rounded, then: 300);
      }
      await j.tap('Clean work', then: 300);
      await j.tap('Give 8 of 10', then: 2600);
      j.sees('The pile is gone');
      await j.handOver(Role.student);
      await j.wait(1600);
      j.sees('8 / 10');
      j.sees('Clean work.');
      await j.become(Role.guardian);
      await j.mail('Ira scored 8 out of 10');
      await j.wait(1600);
      j.sees('Dr. Kavya Raman gave Ira 8 out of 10 in Data Structures.');
      j.sees('8 / 10');
      j.sees('Clean work.');
    });

    testWidgets('that is late can still be handed in, and says so on every desk', (tester) async {
      final j = await Journey.begin(
        tester,
        Role.student,
        before: (c) {
          c.work.post(
            code: 'CS201',
            section: 'CS-2A',
            title: 'Queue simulator',
            brief: 'Simulate the canteen queue.',
            due: c.clock.now.add(const Duration(minutes: 40)),
            points: 10,
          );
        },
      );
      await j.later(const Duration(hours: 3, minutes: 40));
      await j.become(Role.guardian);
      j.misses('Queue simulator');
      await j.become(Role.student);
      await j.tap('Queue simulator', then: 1200);
      j.sees('3 h late');
      await j.tap('Hand it in late', then: 900);
      await j.tap('queue_simulator_ira.pdf', then: 400);
      await j.tap('Fold it and send', then: 3200);
      j.sees(find.byWidgetPredicate((w) => w is RubberStamp && w.text == '3 H LATE'));
      j.misses('Take it back');
      await j.handOver(Role.teacher);
      expect(j.letters.first.body, '3 h late. queue_simulator_ira.pdf');
      await j.tap('Mark 1 sheet', then: 1200);
      j.sees('In just now, 3 h late');
    });

    testWidgets('that Ira takes back is gone from under the red pen', (tester) async {
      final j = await Journey.begin(
        tester,
        Role.teacher,
        before: (c) => c.work.submit('w-3', Cast.student, fileName: 'tree.pdf'),
      );
      final waiting = j.badge('Marking');
      await j.mail('Ira Sen handed in Binary search tree');
      await j.tap('Mark 1 sheet', then: 1200);
      await j.tap(Icons.add_rounded, then: 300);
      j.campus.work.withdraw('w-3', Cast.student);
      await j.wait();
      j.sees('Ira took the sheet back');
      j.sees('Nothing to mark');
      await j.home();
      expect(j.badge('Marking'), waiting - 1);
    });
  });

  testWidgets('a question to the class is answered, answered again and closed', (tester) async {
    final j = await Journey.begin(tester, Role.teacher);
    await j.tap('Ask the class', then: 1200);
    await j.tap('Did that make sense?', then: 1200);
    j.sees('0 of 36 answered');
    await j.become(Role.student);
    await j.mail('Dr. Kavya Raman asked the class a question');
    await j.tap('Not yet');
    j.sees('You can change your mind until it closes.');
    await j.tap('Yes');
    j.sees('1 of 36 have answered');
    await j.handOver(Role.teacher);
    j.sees('1 of 36 answered');
    await j.tap('Stop and show the result', then: 1400);
    j.sees('Ask something else');
    expect(j.campus.polls.all.first.leader, 0);

    // The next one is over before Ira has looked at it.
    await j.home();
    await j.tap('Ask the class', then: 1200);
    await j.tap('How is the pace?', then: 1200);
    expect(j.campus.inbox.of(Cast.student).first.read, isFalse);
    await j.tap('Stop and show the result', then: 1400);
    await j.become(Role.student);
    expect(j.unread, isNot(contains('Dr. Kavya Raman asked the class a question')));
    tester
        .element(find.byType(BloomNavBar))
        .openLink(AppLink(LinkKind.poll, j.campus.polls.all[1].id));
    await j.wait(1200);
    j.sees('The poll is closed. Most said “Yes”.');
  });
}
