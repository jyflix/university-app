import 'package:campus/core/core.dart';
import 'package:campus/features/guardian/money/pot_scene.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/journey.dart';
import '../support/shots.dart';

/// One slip, many hands, third part: books, marks, words and pocket money. See
/// `hands_test.dart`.
void main() {
  setUpAll(loadFonts);

  Future<void> open(Journey j, AppLink link) async {
    j.tester.element(find.byType(BloomNavBar)).openLink(link);
    await j.wait(1600);
  }

  Finder stamp(String text) => find.byWidgetPredicate((w) => w is RubberStamp && w.text == text);

  group('a library book', () {
    testWidgets('is kept for Ira, stamped by Leela and renewed', (tester) async {
      final j = await Journey.begin(tester, Role.student);
      await open(j, const AppLink(LinkKind.loan));
      await j.tap(find.bySemanticsLabel('Find a book'));
      await j.type('concrete');
      await j.tap('Concrete Mathematics', last: true, then: 1600);
      await j.tap('Keep it for me', then: 1200);
      j.sees('Kept for Ira Sen');
      await j.home();
      await j.tap(RegExp('^Spread out'), then: 1200);
      await j.look('Kept for you at the desk until tomorrow');

      await j.become(Role.librarian);
      final kept = j.badge('Desk');
      await j.mail('Ira Sen reserved a book');
      j.sees('For Ira');
      j.sees('Concrete Mathematics');
      await j.tap('Stamp 28 Jul', then: 5200);
      j.sees('Due back 28 Jul');
      await j.home();
      expect(j.badge('Desk'), kept - 1);

      await j.become(Role.student);
      j.misses('Kept for you at the desk until tomorrow');
      await j.mail('Concrete Mathematics is yours for two weeks');
      j.sees(stamp('28 JUL'));
      await j.tap('Renew until 11 Aug', then: 1600);
      j.sees(stamp('11 AUG'));
      j.sees('You can renew it once more.');
    });

    testWidgets('that is late costs a fine, which Ira pays from her wallet', (tester) async {
      final j = await Journey.begin(
        tester,
        Role.librarian,
        before: (c) => c.library.loan('ln-1').dueAt = dayPlus(c.clock.now, -3),
      );
      final late = j.badge('Shelves');
      await open(j, const AppLink(LinkKind.loan, 'ln-1'));
      j.sees('3 days late');
      await j.tap('Remind Ira', then: 1000);
      j.sees('Reminded today');

      await j.become(Role.student);
      await j.mail('Introduction to Algorithms is 3 days late');
      j.sees('The fine is ₹6 so far');
      j.misses(RegExp('^Renew until'));
      await j.handOver(Role.librarian);
      await j.tap('Take it back', then: 1200);
      await j.tap('Pays later');
      await j.tap('Take it back', then: 5000);
      j.sees('The fine of ₹6 is still open.');
      await j.home();
      expect(j.badge('Shelves'), late - 1);

      await j.become(Role.student);
      final money = j.campus.wallet.balance(Cast.student);
      await j.mail('You gave back Introduction to Algorithms');
      j.sees(stamp('RETURNED'));
      await j.tap('Pay ₹6 from your wallet', then: 1600);
      j.sees('Back on the shelf since 14 Jul, fine of ₹6 paid');
      expect(j.campus.wallet.balance(Cast.student), money - 6);
      await j.become(Role.librarian);
      await j.mail('Ira Sen paid the fine of ₹6');
      j.sees('₹6, paid');
      j.misses('Take ₹6');
    });

    testWidgets('goes to the next in the queue, and only they are told', (tester) async {
      final j = await Journey.begin(
        tester,
        Role.student,
        before: (c) => c.library.reserve('b4', Cast.student),
      );
      await open(j, const AppLink(LinkKind.loan));
      await j.look('You are number 2 in the queue');
      j.campus.library.giveBack('ln-9');
      await j.wait();
      j.sees('You are number 1 in the queue', times: 0);
      expect(j.unread, isNot(contains(RegExp('is kept for you'))));
      // The reader before Ira does not want the book any more.
      j.campus.library.unreserve('b4', 's-51');
      await j.wait();
      j.sees('Kept for you at the desk until tomorrow');
      await j.home();
      // A tap on the message that drops in from above opens the book.
      await j.tap('Structure and Interpretation of Computer Programs is kept for you', then: 1600);
      expect(j.unread, isNot(contains(RegExp('is kept for you'))));
      await j.tap('Structure and Interpretation of Computer Programs', then: 1600);
      await j.tap('Let someone else have it');
      expect(j.campus.library.held('b4', Cast.student), isFalse);
    });
  });

  testWidgets(
    'a result is sealed for Sunil until Ira has opened it, then both read the same marks',
    (tester) async {
      final j = await Journey.begin(tester, Role.guardian);
      await j.tab('Studies');
      await j.look('Semester 3 is out');
      await j.tap('Semester 3 is out', then: 1200);
      j.sees('Ira has not opened this yet');
      await j.handOver(Role.student);
      await j.tap(find.bySemanticsLabel(RegExp('^Sealed envelope')), then: 9000);
      final marks = [
        for (final m in const [91, 78, 95, 86, 83]) RegExp('\\b$m\\b'),
      ];
      marks.forEach(j.sees);
      final average = j.campus.exams.term('t3').sgpa.toStringAsFixed(2);
      await j.home();
      expect(j.unread, isNot(contains('Semester 3 results are out')));

      await j.become(Role.guardian);
      expect(j.letters.first.body, '$average out of 10, over 5 courses.');
      await j.mail('Ira opened the Semester 3 result');
      [...marks, average].forEach(j.sees);
    },
  );

  testWidgets(
    'a line from Ira is read and answered as Priya, and an unanswered call leaves a note',
    (tester) async {
      final j = await Journey.begin(tester, Role.student);
      await open(j, const AppLink(LinkKind.write, Cast.accounts));
      await j.type('May we pay the mess fee in two parts?');
      await j.tap(find.bySemanticsLabel('Send'), then: 1800);
      j.sees('10:20 am. Sent');
      await j.tap('Read it as Priya', then: 2800);
      expect(j.session.role, Role.accounts);
      j.sees('May we pay the mess fee in two parts?');
      expect(j.unread, isNot(contains('Ira Sen')), reason: 'she reads it now');

      await j.later(const Duration(minutes: 1));
      await j.type('Yes, half now and half in August.');
      await j.tap(find.bySemanticsLabel('Send'), then: 1800);
      await j.become(Role.student);
      expect(j.letters.first.title, 'Priya Bansal');
      await j.mail('Priya Bansal');
      j.sees('Yes, half now and half in August.');
      j.sees('10:20 am. Seen');

      // What comes in while the page is open is on the page, and nowhere else.
      j.campus.chat.send(
        j.campus.chat.of(Cast.student).first.id,
        Cast.accounts,
        'Bring the slip along.',
      );
      await j.wait(1200);
      j.sees('Bring the slip along.', times: 1);
      expect(j.unread, isNot(contains('Priya Bansal')));

      await j.tap(find.bySemanticsLabel('Call Priya'), then: 1200);
      j.sees('Ringing');
      await j.tap(find.bySemanticsLabel('Hang up'), then: 1000);
      await j.become(Role.accounts);
      await j.mail('Ira Sen tried to call you');
      j.sees('Write to Ira');
    },
  );

  group('pocket money', () {
    testWidgets(
      'over the daily limit: Ira asks, Sunil turns the knob, and the tray is still full',
      (tester) async {
        final j = await Journey.begin(tester, Role.student);
        await open(j, const AppLink(LinkKind.order));
        for (var i = 0; i < 3; i++) {
          await j.tap('Chicken biryani', then: 1200);
        }
        j.sees('This goes over the daily limit of ₹300.');
        j.misses('Pay and send it in');
        await j.tap('Ask Sunil', then: 1200);
        j.sees('Asked just now');

        await j.become(Role.guardian);
        await j.mail('Ira Sen');
        j.sees('Could you raise my daily limit? It is ₹300 now, and today needs more.');
        await j.tap('Turn the knob', then: 1200);
        for (var i = 0; i < 2; i++) {
          await j.tap(find.bySemanticsLabel('Raise the daily limit'), then: 500);
        }
        j.sees('₹400');
        await j.handOver(Role.student);
        expect(
          j.letters.where((l) => l.title == 'Sunil changed your daily limit').map((l) => l.body),
          ['₹400 a day from now on.'],
        );
        await j.tap('Pay and send it in', then: 4000);
        j.sees('On the rail');
        expect(j.campus.wallet.balance(Cast.student), 640 - 360);

        await j.become(Role.guardian);
        await j.tab('Money');
        await j.look('−₹360');
      },
    );

    testWidgets('that is short: Ira asks, and Sunil drops a note into the pot', (tester) async {
      final j = await Journey.begin(tester, Role.student);
      await open(j, const AppLink(LinkKind.wallet));
      await j.tap('Ask Sunil for money', then: 900);
      await j.tap('Ask for ₹500', then: 1200);
      await j.handOver(Role.guardian);
      final scene = tester.getRect(find.byType(PotScene));
      await tester.tapAt(Offset(scene.right - 60, scene.bottom - 40));
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await j.tap('Send ₹500 to Ira', then: 1200);
      j.sees(RegExp('^₹1,140 in it'));
      await j.become(Role.student);
      await j.mail('₹500 added to your wallet');
      await j.look('+₹500');
      j.sees('From Sunil Sen');
      expect(j.campus.wallet.balance(Cast.student), 1140);
    });
  });
}
