import 'dart:math' as math;

import 'package:campus/core/core.dart';
import 'package:campus/features/guardian/passes/pen_ink.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/journey.dart';
import '../support/shots.dart';

/// One slip, many hands. Every test follows one piece of paper through the
/// whole app, from the first tap to the last, and looks at it in the hands of
/// everybody it concerns.
void main() {
  setUpAll(loadFonts);

  /// Writes a name on the line for it, the way a finger does.
  Future<void> writeName(Journey j) async {
    await j.look(find.byType(SignLine));
    final box = j.tester.getRect(find.text('Sign here with your finger'));
    Offset at(double t) => Offset(
      box.left + box.width * (.15 + .6 * t),
      box.top + box.height * (.5 + .22 * math.sin(t * 40)),
    );
    final finger = await j.tester.startGesture(at(0));
    for (var i = 1; i <= 60; i++) {
      await finger.moveTo(at(i / 60));
      if (i.isEven) await j.tester.pump(const Duration(milliseconds: 16));
    }
    await finger.up();
    await j.wait(400);
  }

  Outpass aTrip(Campus c, {Duration until = const Duration(hours: 4)}) => c.outpass.request(
    studentId: Cast.student,
    kind: PassKind.outing,
    reason: 'Dentist',
    destination: 'Civil Lines',
    leaveAt: c.clock.now.add(const Duration(minutes: 10)),
    backBy: c.clock.now.add(until),
  );

  group('an outpass', () {
    testWidgets('is signed by Sunil, stamped by Meera and punched twice by Harpreet', (
      tester,
    ) async {
      final j = await Journey.begin(tester, Role.student);
      await j.tap('Outpass', last: true, then: 1500);
      await j.tap('Day outing', then: 1200);
      await j.tap('Civil Lines', then: 400);
      for (var i = 0; i < 3; i++) {
        await j.tap('Next', then: 900);
      }
      await j.tap('Dentist', then: 400);
      await j.tap('Done', then: 900);
      await j.tap('Tear off and send', then: 2600);
      j.sees('Waiting for a signature');
      final code = j.campus.outpass.all.first.code;

      await j.become(Role.guardian);
      final waiting = j.badge('Ira');
      await j.mail('Ira asked to go out');
      j.sees('Ira asks to go out');
      j.sees('Civil Lines. Dentist');
      await writeName(j);
      await j.tap('Sign', then: 2600);
      j.sees('Signed');
      expect(j.campus.outpass.all.first.ink, isNotEmpty);
      await j.home();
      expect(j.badge('Ira'), waiting - 1);

      await j.become(Role.warden);
      final toStamp = j.badge('Slips');
      await j.mail('Outpass for Ira Sen, room 206');
      await j.tap('Stamp it', then: 5000);
      j.sees('Ira may go');
      await j.handOver(Role.security);
      j.sees('Outpass $code');
      j.sees('Ira is leaving');
      await j.tap('Punch out and open', then: 3000);

      await j.become(Role.warden);
      expect(j.badge('Slips'), toStamp - 1);
      await j.become(Role.guardian);
      expect(j.letters.first.title, 'Ira left campus');
      await j.become(Role.student);
      j.sees('Out in Civil Lines');
      j.sees('Be back by 7:00 pm');

      await j.later(const Duration(hours: 5));
      await j.become(Role.security);
      await j.tap(RegExp('^Ira Sen'), then: 1500);
      await j.tap('Ira is here now', then: 1500);
      await j.tap('Punch in and open', then: 3000);
      await j.become(Role.guardian);
      await j.mail('Ira is back on campus');
      j.sees('In at 3:20 pm, in good time.');
      await j.become(Role.student);
      j.misses('Out in Civil Lines');
    });

    testWidgets('that comes back late tells three people the same story', (tester) async {
      final j = await Journey.begin(
        tester,
        Role.student,
        before: (c) {
          final id = aTrip(c, until: const Duration(hours: 8, minutes: 40)).id;
          c.outpass
            ..consent(id)
            ..approve(id)
            ..punchOut(id);
        },
      );
      await j.later(const Duration(hours: 9, minutes: 30));
      j.sees('You are 50 min late');
      await j.become(Role.guardian);
      j.sees('Ira is 50 min late');
      await j.become(Role.warden);
      j.sees('50 min late from Civil Lines');
      final late = j.badge('House');
      await j.become(Role.security);
      await j.tap(RegExp('^Ira Sen'), then: 1500);
      await j.tap('Ira is here now', then: 1500);
      await j.tap('Punch in and open', then: 3000);

      await j.become(Role.warden);
      expect(j.badge('House'), late - 1);
      await j.mail('Ira Sen is back, 50 min late');
      j.sees('Came back 50 min late, today.');
      await j.become(Role.guardian);
      await j.mail('Ira is back, 50 min late');
      j.sees('In at 7:50 pm, 50 min late.');
    });

    testWidgets('that is taken back or refused leaves every desk, and can be asked again', (
      tester,
    ) async {
      late String first;
      final j = await Journey.begin(
        tester,
        Role.student,
        before: (c) {
          first = aTrip(c).id;
          c.outpass
            ..consent(first)
            ..approve(first);
        },
      );
      final code = j.campus.outpass.byId(first).code;
      await j.tap(RegExp('^Spread out'), then: 1200);
      await j.tap(find.byType(OutpassSlip).first, then: 2600);
      await j.tap('Take it back');
      await j.tap('Take it back', last: true, then: 1600);
      j.sees('Taken back');
      for (final role in [Role.guardian, Role.warden]) {
        await j.become(role);
        await j.mail(RegExp('took the outpass back'));
        j.sees('Ira took this one back. Nobody has to do anything.');
      }
      await j.become(Role.security);
      await j.tap('Type code');
      for (final digit in code.substring(3).split('')) {
        await j.tap(digit, last: true, then: 100);
      }
      await j.wait(1200);
      j.sees('Taken back');
      j.misses('Punch out and open');

      // The other outpass, for the weekend, is signed by the guardian and then
      // refused by the warden.
      j.campus.outpass.consent('op-2');
      await j.become(Role.warden);
      await j.mail('Outpass for Ira Sen, room 206');
      await j.tap('Not this time');
      await j.tap('There is a test that day', then: 400);
      await j.tap('Send it back', then: 1600);
      j.sees('Not this time');
      for (final (role, title) in [
        (Role.guardian, 'The warden declined Ira’s outpass'),
        (Role.student, 'The warden declined your outpass'),
      ]) {
        await j.become(role);
        await j.mail(title);
        j.sees('“There is a test that day”');
      }
      await j.tap('Write a new one', then: 1500);
      j.sees('Old Town, Vanagiri');
      j.sees('Weekend at home');
    });
  });

  group('a bill', () {
    testWidgets('is made smaller by Priya, paid by Sunil and stamped on every copy', (
      tester,
    ) async {
      final j = await Journey.begin(tester, Role.accounts);
      await j.tab('Bills');
      await j.tap(find.bySemanticsLabel('Write a bill'), then: 1500);
      await j.type('Ira');
      await j.tap(RegExp('^Ira Sen'), last: true);
      await j.tap('Broken glassware');
      await j.type('1200', into: 'Rupees');
      await j.tap('Add this line');
      await j.tap('Next');
      await j.tap(RegExp('^20'), then: 400);
      await j.tap('Done');
      await j.tap('Tear off and send', then: 2600);
      await j.tap('Take some off');
      await j.tap('A quarter', then: 400);
      await j.tap('Family hardship', then: 400);
      await j.tap('Write it on the bill', then: 1600);
      await j.tap('Remind Sunil', then: 1600);
      j.sees('Reminded');

      await j.become(Role.guardian);
      expect(j.unread.where((t) => t.contains('Broken glassware')), [
        'Broken glassware is due soon',
      ]);
      await j.mail('Broken glassware is due soon');
      j.sees('−₹300');
      await j.drag(
        find.bySemanticsLabel(RegExp('^Slide to pay ₹900')),
        const Offset(320, 0),
        from: const Offset(-140, 0),
        then: 4400,
      );
      // The same bill and the same receipt for all three.
      final receipt = [
        'Paid',
        'Receipt',
        '−₹300',
        '₹900',
        'by UPI',
        '10:20 am',
        j.campus.finance.all.firstWhere((i) => i.title == 'Broken glassware').receiptNo,
      ];
      receipt.forEach(j.sees);
      for (final (role, title) in [
        (Role.accounts, 'Sunil Sen paid ₹900'),
        (Role.student, 'Broken glassware is paid'),
      ]) {
        await j.become(role);
        await j.mail(title);
        receipt.forEach(j.sees);
        j.misses('Remind Sunil');
        // The stamp falls when the page is opened, not before.
        j.sees(find.byType(Fresh));
      }
    });

    testWidgets('that Sunil pays while Priya counts the notes is not taken twice', (tester) async {
      final j = await Journey.begin(tester, Role.accounts);
      await j.tab('Bills');
      await j.tap('Ira Sen', then: 1200);
      await j.tap('Take ₹9,800 in cash', then: 1200);
      await j.tap('Exactly ₹9,800');
      j.campus.finance.pay('iv-2', method: 'UPI', byId: Cast.guardian);
      await j.wait();
      j.sees(RegExp('^This bill has just been paid by UPI'));
      j.misses('Stamp it paid');
      await j.tap('Give the money back', then: 2000);
      j.sees('Paid by UPI');
    });

    testWidgets('paid at the counter is on the roll of the day, and Vikram gets a copy', (
      tester,
    ) async {
      final j = await Journey.begin(tester, Role.accounts);
      await j.tab('Bills');
      await j.tap('Ira Sen', then: 1200);
      await j.tap('Take ₹9,800 in cash', then: 1200);
      await j.tap('Exactly ₹9,800');
      await j.tap('Stamp it paid', then: 1600);
      j.sees('Paid in cash');
      expect(j.unread, isNot(contains('Ira Sen paid ₹9,800')), reason: 'she took it herself');
      await j.home();
      await j.tab('Today');
      j.sees('₹9,800 in today');
      await j.tap('Close the day', then: 5200);
      await j.tap('Sign the roll', then: 2400);
      j.sees('The day is closed');

      await j.become(Role.guardian);
      await j.mail('Mess fee, this quarter is paid');
      j.sees('in cash');
      await j.become(Role.admin);
      j.sees(RegExp('₹6.4 lakh of ₹9.8 lakh in fees are in. 11 bills'));
      await j.mail('The day is closed');
      j.sees('Priya signed the roll at 10:20 am.');
      j.sees('10:20  Ira Sen');
    });
  });

  group('a paper from the registrar', () {
    testWidgets('is sealed by Vikram, kept by Ira and shared with Sunil', (tester) async {
      final j = await Journey.begin(tester, Role.student);
      await j.lookUp('Ask for a certificate');
      await j.tap('Bonafide certificate', then: 1500);
      await j.tap('Education loan', then: 400);
      await j.tap('Done', then: 900);
      await j.tap('Tear off and send', then: 2600);
      final serial = j.campus.papers.all.first.serial;
      await j.handOver(Role.admin);
      j.sees('Bonafide certificate for Ira');
      j.sees('Education loan');
      j.sees(serial);
      await j.home();
      final waiting = j.badge('Desk');
      await j.mail('Ira Sen needs a bonafide certificate');
      await j.hold('Hold to seal', ms: 2000, then: 1600);
      j.sees('Sealed');
      await j.home();
      expect(j.badge('Desk'), waiting - 1);

      await j.become(Role.student);
      await j.tap(RegExp('^Spread out'), then: 1200);
      await j.tap('Sealed. It is yours to pick up', then: 1600);
      expect(j.unread, isNot(contains('Bonafide certificate is ready')));
      j.sees(find.byType(GoldSeal));
      await j.tap('Share');
      await j.tap('Sunil Sen');
      await j.home();
      j.misses('Sealed. It is yours to pick up');
      await j.become(Role.guardian);
      await j.mail('Ira shares a bonafide certificate');
      j.sees(serial);
    });

    testWidgets('that is declined comes back with the reason, and can be asked for again', (
      tester,
    ) async {
      final j = await Journey.begin(
        tester,
        Role.admin,
        before: (c) => c.papers.ask(Cast.student, PaperKind.transcript, 'An internship'),
      );
      await j.mail('Ira Sen needs a transcript');
      await j.tap('Not this time');
      await j.tap('A bill is still open', then: 400);
      await j.tap('Send it back', then: 1600);
      j.sees('Not this time');
      await j.handOver(Role.student);
      j.sees('“A bill is still open”');
      await j.tap('Ask again', then: 1500);
      j.sees('An internship');
      await j.tap('Done', then: 900);
      await j.tap('Tear off and send', then: 2600);

      // Vikram has the new request open when it is taken back.
      await j.handOver(Role.admin);
      await j.tap('Not this time');
      j.campus.papers.withdraw(j.campus.papers.all.first.id);
      await j.wait();
      await j.tap('Say what it is for', then: 400);
      await j.tap('Send it back', then: 1600);
      j.sees('This request was taken back.');
      j.misses('Ira knows why');
      await j.home();
      expect(j.unread, isNot(contains('Ira Sen needs a transcript')));
    });

    testWidgets(
      'does what it says: a new card has a new number, a right name is right everywhere',
      (tester) async {
        final j = await Journey.begin(
          tester,
          Role.admin,
          before: (c) {
            c.papers
              ..ask(Cast.student, PaperKind.idCard, 'It is lost')
              ..ask(
                Cast.student,
                PaperKind.nameChange,
                PaperRequest.correction('Ira Senn', 'passport'),
              );
          },
        );
        final old = j.campus.people.byId(Cast.student).cardNo;
        await j.mail('Ira Sen needs a new ID card');
        j.sees(RegExp('The old card $old stops working when this is sealed'));
        await j.hold('Hold to seal', ms: 2000, then: 1600);
        await j.home();
        await j.mail('Ira Sen needs a name correction');
        await j.hold('Hold to seal', ms: 2000, then: 1600);

        await j.become(Role.student);
        await j.mail('Your new card is ready');
        await j.tap('See your card', then: 1200);
        j.sees('Ira Senn');
        j.sees(j.me.cardNo);
        j.misses(old);
        await j.become(Role.guardian);
        expect(j.me.title, 'Guardian of Ira Senn');
      },
    );
  });
}
