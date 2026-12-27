import 'package:campus/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/journey.dart';
import '../support/shots.dart';

/// The third part of what campus_life_test.dart begins: the board, tickets,
/// lost things and those who want to come. One person starts it, another ends
/// it.
void main() {
  setUpAll(loadFonts);

  testWidgets('a notice goes to some, is read, and comes down again', (tester) async {
    final j = await Journey.begin(tester, Role.admin);
    await j.lookUp('Pin a notice');
    await j.type('The lift in Banyan Block rests');
    await j.tap('Next');
    await j.type('From two to four. Take the stairs.');
    await j.tap('Next');
    await j.tap('Urgent');
    await j.tap('Students');
    await j.tap('Teachers');
    j.sees('Students and teachers');
    await j.tap('Done');
    j.sees('101 people can read it the moment it is up.');
    await j.tap('Pin it up', then: 2400);
    j
      ..sees('For students, teachers and the registrar')
      ..sees('Nobody else has opened it yet.');

    // Urgent, it hangs on top. Sunil was not asked to read it.
    await j.become(Role.student);
    await j.tab('Campus');
    await j.look('The lift in Banyan Block rests');
    await j.mail('The lift in Banyan Block rests');
    j.sees('Urgent notice');
    await j.become(Role.guardian);
    await j.lookUp('Read the notices');
    j.misses('The lift in Banyan Block rests');

    await j.become(Role.admin);
    await j.lookUp('Read the notices');
    await j.tap('The lift in Banyan Block rests');
    j.sees('Opened by 1 other person so far.');
    await j.tap('Take it down');
    await j.tap('Take it down', last: true);
    j.misses('The lift in Banyan Block rests');

    // Kavya never read it, so there is nothing left to read.
    expect(
      j.campus.inbox.of(Cast.teacher).any((m) => m.title == 'The lift in Banyan Block rests'),
      isFalse,
    );
    await j.become(Role.student);
    await j.mail('The lift in Banyan Block rests');
    j.sees('This notice is no longer on the board.');
  });

  testWidgets('a ticket is taken on the day and torn at the door', (tester) async {
    final j = await Journey.begin(tester, Role.student, at: DateTime(2026, 7, 14, 16, 40));
    await j.lookUp('See what is on');
    await j.tap(find.widgetWithText(CampusRow, 'Guest lecture: how compilers think'));
    await j.tap('I am going', then: 2600);
    j.sees('Give the ticket back');
    await j.handOver(Role.security);
    await j.tap('Check the tickets');
    j.sees('of 1 is in. The other 73 have paper tickets.');
    await j.tap('Tear off the stub', then: 2200);
    j
      ..sees('Everyone is in')
      ..sees('Inside')
      ..misses('Tear off the stub');
    await j.become(Role.student);
    await j.mail('You are in');
    j.misses('Give the ticket back');
  });

  testWidgets('a poster goes up, somebody takes a ticket, and the event is called off', (
    tester,
  ) async {
    final j = await Journey.begin(tester, Role.teacher, at: DateTime(2026, 7, 14, 16, 40));
    await j.lookUp('Put up a poster');
    await j.type('Sitar on the lawn');
    await j.tap('Next');
    await j.type('Two ragas before sunset. Bring something to sit on.');
    await j.tap('Next');
    await j.tap('Next');
    await j.tap('Palash Grounds');
    await j.tap('A hall, 200', then: 1600);
    j.sees('This is how it hangs');
    await j.tap('Put it up', then: 2400);
    j.sees('Tomorrow');

    await j.become(Role.student);
    await j.mail('Sitar on the lawn');
    await j.tap('I am going', then: 2600);
    j.sees('Give the ticket back');

    await j.become(Role.teacher);
    await j.lookUp('See what is on');
    await j.tap(find.widgetWithText(CampusRow, 'Sitar on the lawn'));
    await j.tap('Call it off');
    j.sees('The poster comes down, and the one person with a ticket hears about it.');
    await j.tap('Call it off', last: true);
    j.misses('Sitar on the lawn');
    await j.become(Role.student);
    await j.mail('Sitar on the lawn is called off');
    j.sees('What is on');
  });

  testWidgets('a wallet is missed, found, asked for by two, and goes home', (tester) async {
    final j = await Journey.begin(tester, Role.student);
    await j.lookUp('Look for something I lost');
    await j.tap('I lost something');
    await j.tap('Wallet');
    await j.look('You miss');

    await j.become(Role.librarian);
    await j.lookUp('Hand in something I found');
    await j.type('Brown wallet', into: 'Thing');
    await j.tap('Next');
    await j.tap('Peepal Library');
    await j.type('A bus card inside', into: 'Details');
    await j.tap('Done');
    await j.tap('Hand it in', then: 2400);
    j.sees('Nobody has asked for it yet.');

    // Kavya asks for it first, but it is not hers.
    await j.become(Role.teacher);
    await j.lookUp('Look for something I lost');
    await j.tap('Brown wallet');
    await j.tap('This is mine', then: 1200);
    await j.handOver(Role.security);
    j.sees('Kavya Raman says it is theirs. Ask what makes it theirs before you hand it over.');
    await j.tap('Not Kavya’s, back on the shelf', then: 1200);
    await j.become(Role.teacher);
    await j.mail('Not your brown wallet');
    j.sees(RegExp('^Security did not think it is yours.'));

    // Ira had a message the moment it was handed in.
    await j.become(Role.student);
    await j.mail('Is this what you miss?');
    await j.tap('This is mine', then: 1200);
    await j.handOver(Role.security);
    await j.tap('Hand it to Ira', then: 1600);
    j.sees('It is back with its owner.');
    await j.home();
    await j.tab('Visitors');
    await j.look('To hand back');
    j.misses('Brown wallet');

    await j.become(Role.librarian);
    await j.mail('What you found went home');
    await j.become(Role.student);
    await j.mail('It is back with you');
    await j.home();
    await j.lookUp('Look for something I lost');
    j
      ..misses('Brown wallet')
      ..misses('You miss');
  });

  testWidgets('somebody asks at the counter, is offered a seat, and takes it', (tester) async {
    final j = await Journey.begin(tester, Role.admissions);
    await j.tab('Counter');
    await j.tap('Write the enquiry');
    await j.type('asmi rana');
    await j.tap('Next');
    j.sees('8 seats left');
    await j.tap('B.Des Product Design');
    await j.type('leh', into: 'Town or city');
    await j.tap('Next');
    await j.type('13120 55512', into: 'Phone');
    await j.tap('Next');
    await j.tap('Friend');
    await j.type('81', into: 'Score');
    await j.tap('Done');
    j.sees('A seed for Asmi');
    await j.tap('Plant the seed', then: 1600);
    j.sees('Asked just now, from Leh.');
    // The person at the counter has been helped, and the counter is free.
    expect(j.campus.admissions.errand, isNull);

    await j.tap('Take the application', then: 1600);
    for (var i = 0; i < 5; i++) {
      await j.tap('Receive');
    }
    await j.tap('Verify the papers', then: 1600);
    await j.tap('Find a time');
    await j.tap('Set it for tomorrow at 10:00 am');
    j.sees('Tomorrow, in the Clock Tower');
    await j.tap('We have talked');
    await j.tap('Write the offer');
    await j.tap('Sign it', then: 1600);
    await j.tap('Send it to Vikram', then: 3600);

    // It is on Vikram's desk before he looks.
    await j.handOver(Role.admin);
    j
      ..sees('Ready for the seal')
      ..sees('Tashi signed it today at 10:20 am.');
    await j.look(RegExp('^8 seats left in Design'));
    await j.hold('Hold to seal', ms: 2200, then: 1600);
    j.sees('Asmi has it now.');
    await j.handOver(Role.admissions);
    j.sees('The offer is out. No answer yet.');
    await j.tap('Enrol Asmi', then: 2400);
    j.sees('Enrolled. 7 seats left after them.');

    // The fee waits at the accounts desk, and Vikram reads the same number.
    await j.handOver(Role.accounts);
    j
      ..sees('Asmi Rana pays this')
      ..sees('Take ₹20,000 in cash');
    await j.become(Role.admin);
    await j.mail('Asmi Rana joined Gulmohar');
    j.sees(RegExp('^Enrolled as GU-2026-'));
    expect(j.letters.first.body, 'B.Des Product Design. 7 seats left.');
  });

  testWidgets('an offer comes back with a question, goes out, and is declined', (tester) async {
    final j = await Journey.begin(tester, Role.admissions);
    await j.tap('Write the offer');
    await j.tap('Sign it', then: 1600);
    await j.tap('Send it to Vikram', then: 3600);
    await j.look('With Vikram for the seal');
    await j.become(Role.admin);
    expect(j.badge('Desk'), 5);
    await j.mail('An offer for Varun Nambiar');
    await j.tap('Send it back');
    await j.tap('How did the interview go?');
    j.sees('Back at the desk');
    await j.handOver(Role.admissions);
    j.sees('Vikram sent the offer back: how did the interview go?');
    await j.type('Very calm, and knows what a compiler is', into: 'Add a note');
    await j.tap(Icons.edit_rounded);
    await j.tap('Write the offer');
    await j.tap('Sign it', then: 1600);
    await j.tap('Send it to Vikram', then: 3600);

    await j.become(Role.admin);
    await j.mail('An offer for Varun Nambiar');
    await j.look('Very calm, and knows what a compiler is');
    await j.hold('Hold to seal', ms: 2200, then: 1600);
    await j.home();
    await j.tab('Desk');
    expect(j.badge('Desk'), 4);
    await j.look('Offer, just now');

    // The applicant got a better offer elsewhere.
    await j.become(Role.admissions);
    await j.mail('The offer for Varun Nambiar is out');
    await j.tap('Varun declined the offer');
    await j.tap('Close the file', then: 1200);
    j.misses('Enrol Varun');
    await j.become(Role.admin);
    await j.mail('Varun Nambiar declined the offer');
    j.sees('Declined the offer.');
  });
}
