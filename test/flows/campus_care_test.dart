import 'package:campus/core/core.dart';
import 'package:campus/features/health/visit/rest_moons.dart';
import 'package:campus/features/shared/me/help/hold_disc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/journey.dart';
import '../support/shots.dart';

/// The second half of what campus_life_test.dart begins: the bus, the clinic,
/// the house, the office and help. One person starts it, another ends it.
void main() {
  setUpAll(loadFonts);

  testWidgets('a nail in a tyre keeps the bus in the bay until it is mended', (tester) async {
    final j = await Journey.begin(tester, Role.transport, at: DateTime(2026, 7, 14, 16, 15));
    await j.tap('Walk round the bus');
    await j.tap('Fine');
    await j.tap('Fine');
    await j.tap('Something is wrong');
    await j.tap('A nail in one');
    j.sees('The bus waits for this');

    await j.handOver(Role.warden);
    await j.tap('Give to Suraj', then: 1600);
    await j.handOver(Role.facilities);
    await j.tap('Start');
    await j.tap('Done', then: 2600);

    // Ira cannot count on it yet.
    await j.become(Role.student);
    await j.mail('Lake Road bus waits for a repair');
    j
      ..sees('Your bus waits for a repair')
      ..sees('Nail in a tyre');

    await j.become(Role.transport);
    j.sees('Nail in a tyre. Try it now.');
    await j.tab('Bus');
    await j.tap('Try it');
    await j.tap('It works', then: 1500);
    await j.back();
    // The tyre was just tried, so it is ticked already, and the walk round the
    // bus goes on with what is left.
    j
      ..sees('3 to go')
      ..sees('Lights and horn');
    expect(j.campus.jobs.all.first.status, JobStatus.confirmed);

    await j.become(Role.student);
    await j.mail('Lake Road bus is repaired');
    j.sees('Your bus leaves at 4:30 pm');
  });

  testWidgets('the bus leaves late, and everyone sees where it is', (tester) async {
    final j = await Journey.begin(
      tester,
      Role.transport,
      at: DateTime(2026, 7, 14, 16, 25),
      before: (c) {
        for (final i in TransitStore.checklist) {
          c.transit.check('r-lake', i, ok: true);
        }
      },
    );
    await j.lookUp('Tell riders I am late');
    await j.tap('10');
    await j.tap('Flat tyre');
    await j.home();
    await j.tab('Riders');
    await j.tap('Ira', then: 1600);
    j.sees('1 of 6 are on');
    await j.tab('Drive');
    j.sees('Leaves at 4:40');

    await j.become(Role.student);
    await j.mail('Lake Road bus is 10 min late');
    j
      ..sees('You are on GU 07')
      ..sees('It leaves at 4:40 pm')
      ..sees('At Civil Lines about 4:55 pm');

    await j.become(Role.transport);
    await j.later(const Duration(minutes: 15));
    j.sees('Time to leave');
    await j.tap('Turn the key for me', then: 4000);
    await j.look('Civil Lines');
    j.sees('4:55');

    // At home Sunil sees the same bus, with the same times.
    await j.become(Role.guardian);
    j.sees('Ira is on the bus');
    await j.tap('Lake Road bus');
    j
      ..sees('Ira is on GU 07')
      ..sees('There at 4:55 pm');

    await j.become(Role.transport);
    for (final stop in [
      'Banyan Gate',
      'Lake Road circle',
      'Civil Lines',
      'Municipal market',
      'Boat Club',
    ]) {
      await j.later(const Duration(minutes: 5));
      await j.tap('We are at $stop');
    }
    j.sees('At Boat Club, 10 min late');
    await j.tap('Park the bus');
    await j.later(const Duration(minutes: 1));
    j.sees('Leaves at 5:30');

    await j.become(Role.guardian);
    expect(j.letters.first.title, 'Ira got off the bus');
    expect(j.letters.first.body, 'At Boat Club, the last stop.');
    j.sees('Ira’s classes are over');
  });

  testWidgets('Ira has a fever, and everyone who should know about it does', (tester) async {
    final j = await Journey.begin(tester, Role.student);
    await j.lookUp('See the doctor');
    await j.tap('I feel hot');
    await j.tap('Next');
    await j.tap('I am coming now');
    await j.tap('Done');
    await j.tap('Tear off and book', then: 2200);
    j.sees('Token 11 is yours');
    await j.tap('I am here', then: 1600);
    j.sees('2 people before you');

    // The doctor sees the two before Ira.
    final health = j.campus.health;
    for (var i = 0; i < 2; i++) {
      health.finish(health.callNext()!.id, note: 'Drink more water.');
    }
    await j.wait();
    j.sees('You are next');
    await j.handOver(Role.health);
    await j.tap('Call Ira in', then: 1600);
    j.sees('Ira is in');
    expect(j.badge('Queue'), 0);

    // Called in, Ira finds the clinic on top of everything else.
    await j.become(Role.student);
    j.sees('Dr. Ao will see you now');
    expect(
      tester.widget<SlipPile>(find.byType(SlipPile)).slips.first.key,
      ValueKey('${LinkKind.visit}-${health.inRoom!.id}'),
    );
    await j.mail('It is your turn');
    j.sees('Go in, room 1');

    await j.handOver(Role.health);
    await j.tap('Next');
    await j.tap('Drink plenty of water');
    await j.tap('Next');
    await j.tap(find.bySemanticsLabel(RegExp('^Paracetamol 500')));
    await j.tap('Next');
    final moons = tester.getRect(find.byType(RestMoons));
    await tester.tapAt(moons.topLeft + Offset(moons.width * 1.5 / RestMoons.most, 37));
    await j.wait();
    j.sees('Back to class Thursday.');
    await j.tap('Done');
    j.sees('4 people get this');
    await j.tap('Sign and tear off', then: 2600);
    j.sees('Ira, Sunil, Kavya and Meera have it.');
    await j.home();
    await j.tab('Medicines');
    j.sees('63 left');
    await j.tap('63 left');
    await j.tap('Add ten', then: 1200);
    await j.tap('Put 10 strips on the shelf');
    j.sees('73 left');

    await j.become(Role.student);
    await j.mail('Your note from Neem House');
    j.sees('Rest for 2 days');
    await j.look(
      'Sunil, Dr. Kavya Raman and Meera got a message about this. Your registers say excused until then.',
    );

    await j.become(Role.guardian);
    j.sees('Ira is resting');
    await j.mail('Ira saw the doctor');
    j
      ..sees('Ira needs rest')
      ..sees('Resting until Thursday');

    // Teacher and warden learn how long, but not what it is.
    await j.become(Role.teacher);
    await j.look(RegExp('Ira and Megha have a doctor’s note'));
    for (final role in [Role.teacher, Role.warden]) {
      if (role != j.session.role) await j.become(role);
      await j.mail('Ira Sen rests for 2 days');
      j
        ..sees('Write to Ira')
        ..misses(RegExp('fever|Paracetamol'));
    }
  });

  testWidgets('Ira calls for help, and nobody is left to worry when it is over', (tester) async {
    final j = await Journey.begin(tester, Role.student);
    await j.tab('Campus');
    await j.tap('Get help');
    j.sees('Harpreet, Meera and Samuel hear it at once.');
    await j.tap('I am hurt');
    await j.hold(find.byType(HoldDisc), ms: 1200);
    j.sees('You let go. Nobody has been told.');
    await j.hold(find.byType(HoldDisc), ms: 3300, then: 1600);
    j.sees('Help is called');

    // The call for help lies on top of whatever the others are doing.
    await j.become(Role.health);
    await j.tap('SOS from Ira Sen');
    j.sees('Banyan Block. “I am hurt”');
    await j.become(Role.security);
    expect(j.badge('Rounds'), 1);
    j.sees('SOS from Ira Sen');
    await j.tab('Rounds');
    await j.tap('I am on my way');
    j.sees('You are on the way');

    // The others read that somebody is on the way, and are not asked any more.
    await j.become(Role.warden);
    j.sees('Banyan Block. Harpreet is on the way');
    await j.mail('Harpreet is on the way to Ira');
    j.misses('I am on my way');
    await j.become(Role.student);
    await j.tap('Harpreet is on the way');
    j.sees('Stay where you are if you can.');

    await j.become(Role.security);
    await j.tab('Rounds');
    await j.hold('Ira is safe now', ms: 1700, then: 1600);
    expect(j.badge('Rounds'), 0);
    await j.become(Role.student);
    j.misses('Harpreet is on the way');
    await j.mail('Harpreet closed your call for help');
    j.sees('You are safe');
    for (final role in [Role.warden, Role.health, Role.guardian]) {
      expect(j.campus.inbox.of(Cast.byRole[role]!).first.title, 'Ira is safe', reason: '$role');
    }
  });

  testWidgets('the alarm reaches every role, and the count goes up', (tester) async {
    final j = await Journey.begin(tester, Role.admin);
    await j.lookUp('Ring the alarm');
    await j.hold('Hold to ring the alarm', ms: 2000, then: 1600);
    j.sees('of 120 people are safe');
    await j.tap('Put it aside');

    var safe = 0;
    for (final role in Role.values.where((r) => r != Role.admin)) {
      await j.become(role);
      j
        ..sees('Leave your building by the nearest stairs. Meet at Palash Grounds.')
        ..sees('I need help');
      await j.drag(find.byType(SlideToAct), const Offset(320, 0), then: 500);
      expect(j.campus.safety.emergency!.safe.length, ++safe, reason: '$role');
      j.sees(
        role == Role.guardian
            ? 'of 120 people are safe. Ira is one of them'
            : 'of 120 people are safe, and you are one of them',
      );
    }

    await j.become(Role.admin);
    await j.hold('Tell everyone it is over', ms: 1700, then: 700);
    j.sees('All clear');
    await j.wait(3000);
    j
      ..misses('All clear')
      ..sees('4 slips in the works');
  });

  testWidgets('Ira misses roll call, and is found at the gate', (tester) async {
    final j = await Journey.begin(tester, Role.warden, at: DateTime(2026, 7, 14, 21, 5));
    await j.tap('Start roll call', then: 3000);
    // Everyone hears the bell but Ira and four others. One has a pass.
    j.campus.hostel.setPresence(Cast.student, Presence.campus);
    await j.wait();
    await j.tap('Everyone who is in', then: 1500);
    await j.tap('Mark all 6 as not in', then: 1500);
    j.sees('Ira, Kiran and 4 more are not in');
    await j.tap('Good night', then: 4000);
    j.sees('72 in their rooms, 1 out on a pass, 6 not in');

    await j.become(Role.student);
    await j.mail('You were not at roll call');
    await j.type('In the library until ten, sorry');
    await j.tap(find.bySemanticsLabel('Send'));
    await j.become(Role.guardian);
    j.sees('Ira was not at roll call');

    await j.become(Role.security);
    await j.mail('6 were not at roll call');
    await j.look('Not in at roll call');
    await j.tap(
      find.descendant(
        of: find.widgetWithText(CampusRow, 'Ira Sen'),
        matching: find.text('Came in'),
      ),
    );
    j
      ..sees('Meera knows that Ira is back')
      ..misses('Ira Sen');

    await j.become(Role.warden);
    j.sees('73 in their rooms, 1 out on a pass, 5 not in');
    await j.mail('Ira Sen is back');
    await j.become(Role.guardian);
    j.misses('Ira was not at roll call');
  });

  testWidgets('a word reaches one floor of the house and nobody else', (tester) async {
    final j = await Journey.begin(tester, Role.warden);
    Future<void> tell(String floor) async {
      await j.tap('A word to the house');
      await j.tap('Quiet hours from tonight');
      await j.tap('Next');
      await j.tap('Next');
      await j.tap(floor);
      await j.tap('Students and guardians');
      await j.tap('Tell the ${Fmt.inside(floor)}', then: 2400);
    }

    await tell('Third floor');
    expect(
      [
        for (final id in [Cast.student, Cast.guardian])
          j.campus.inbox.of(id).any((m) => m.title == 'Quiet hours from tonight'),
      ],
      [false, false],
    );
    await tell('Second floor');
    await j.look('Second floor, just now, not read yet');

    for (final role in [Role.student, Role.guardian]) {
      await j.become(role);
      await j.mail('Quiet hours from tonight');
      j.sees('Second floor. For students, guardians, wardens and security');
    }
    await j.become(Role.warden);
    await j.look('Second floor, just now, read by 2 people');
  });

  testWidgets('Ira gets another room, and someone new gets the bed they left', (tester) async {
    final j = await Journey.begin(tester, Role.student);
    await j.tab('Living');
    await j.tap('Another room');
    await j.tap('It is loud at night');
    await j.tap('Done');
    await j.tap('Tear off and send', then: 2200);
    await j.handOver(Role.warden);
    j.sees('With Riya Saxena');
    await j.tap('Give it to Ira');
    j.sees('They live with');

    // The same number everywhere. Why Ira wanted to move stays with Meera.
    await j.become(Role.student);
    await j.mail('Your room is 508 now');
    j.sees('In the other bed');
    await j.home();
    await j.tab('Living');
    j.sees('Room 508');
    await j.become(Role.guardian);
    await j.mail('Ira lives in room 508 now');
    j
      ..sees('Room 508')
      ..misses('It is loud at night');

    await j.become(Role.admissions);
    await j.tab('Files');
    await j.tap('Charu Rawat');
    await j.tap('Enrol Charu', then: 2400);
    await j.tap('Ask Meera');
    j.sees('Meera looks for a bed');
    await j.become(Role.warden);
    expect(j.badge('House'), 2);
    await j.mail('Charu Rawat needs a bed');
    j.sees('With Rohan Hegde');
    await j.tap('Give it to Charu');
    await j.become(Role.admissions);
    await j.mail('Charu Rawat has a bed');
    j.sees('Room 206');

    // Now the house is full, and Riya hears no.
    j.campus.hostel.askForBed(
      j.campus.people.inRoom('508').firstWhere((p) => p.id != Cast.student).id,
      why: 'I want to live with a friend',
    );
    await j.become(Role.warden);
    j.sees(RegExp(r'of 80 are in$'));
    await j.lookUp('Give someone a bed');
    j.sees('Every bed is taken');
    await j.tap('Not this time');
    await j.tap('Ask again when the semester ends');
    j.sees('The answer is on the slip.');
    await j.home();
    expect(j.badge('House'), 1);
  });
}
