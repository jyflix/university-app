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
    expect(j.campus.inbox.of(Cast.teacher).any((m) => m.title == 'The lift in Banyan Block rests'), isFalse);
    await j.become(Role.student);
    await j.mail('The lift in Banyan Block rests');
    j.sees('This notice is no longer on the board.');
  });

  testWidgets('a poster goes up, a ticket is torn at the door, and an event is called off', (tester) async {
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

    // Today there is a lecture, and Harpreet stands at its door.
    await j.back();
    await j.home();
    await j.lookUp('See what is on');
    await j.tap(find.widgetWithText(CampusRow, 'Guest lecture: how compilers think'));
    await j.tap('I am going', then: 2600);
    await j.handOver(Role.security);
    await j.tap('Check the tickets');
    j.sees('of 1 is in. The other 73 have paper tickets.');
    await j.tap('Tear off the stub', then: 2200);
    j
      ..sees('Ira is in')
      ..sees('Everyone is in')
      ..misses('Tear off the stub');
    await j.become(Role.student);
    await j.mail('You are in');
    j.misses('Give the ticket back');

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

    // Kavya asks first, and is wrong.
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

    // Ira was told the moment it came in.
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
}
