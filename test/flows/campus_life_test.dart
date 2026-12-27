import 'package:campus/core/core.dart';
import 'package:campus/features/cafeteria/rail/order_row.dart';
import 'package:campus/features/security/rounds/plan_layout.dart';
import 'package:campus/features/security/rounds/torch_walk.dart';
import 'package:campus/features/student/living/canteen/dish_rating.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/journey.dart';
import '../support/shots.dart';

/// Things that begin with one person and end with another, from the first tap
/// to the last, through the whole app. At every station it says what whoever
/// is there has to see.
void main() {
  setUpAll(loadFonts);

  testWidgets('food is ordered, cooked, called, collected and rated', (tester) async {
    final j = await Journey.begin(tester, Role.student);
    await j.tab('Living');
    j.sees('3 tokens are waiting at the canteen. Food takes about 12 minutes.');
    await j.tap('Menu');
    await j.tap('Masala dosa');
    await j.tap('Filter coffee');
    await j.tap('Pay and send it in', then: 2600);
    j
      ..sees('On the rail')
      ..sees('3 tokens are ahead of yours. Joseph takes them in order.');
    expect(j.campus.wallet.balance(Cast.student), 640 - 75);

    // The same order on the other side of the hatch.
    await j.handOver(Role.cafeteria);
    j
      ..sees('Token 48')
      ..sees('Ira Sen')
      ..sees('On the rail since 10:20\u00A0am');
    await j.tap('Start cooking');
    j.sees('Cooking now');
    await j.later(const Duration(minutes: 9));
    j.sees('On the stove, and should be done');
    await j.tap('Put it on the counter');
    j.sees('On the counter, waiting for Ira');

    // The bell brings Ira to exactly this token.
    await j.become(Role.student);
    await j.mail('Token 48 is ready');
    j
      ..sees('Come and get it')
      ..sees('It waits at counter 2');
    await j.tap('Tear off the stub and collect', then: 2600);
    j
      ..sees('Enjoy it')
      ..sees('How was it?');
    await tester.tapAt(tester.getCenter(find.byType(DishRating)) + const Offset(-62, -20));
    await j.wait();
    j.sees('Counted. You can still change your mind.');
    expect(j.unread, isNot(contains('Token 48 is ready')));

    // Joseph's day counts one plate, its money and what Ira thought of it.
    await j.become(Role.cafeteria);
    expect(j.badge('Rail'), 3);
    await j.tab('Day');
    j
      ..sees('42 served so far')
      ..sees('15 people rated their food today. The lowest mark was 3.');
  });

  testWidgets('food runs out, and is cancelled from both sides', (tester) async {
    final j = await Journey.begin(tester, Role.student);
    await j.tab('Living');
    await j.tap('Menu');
    await j.tap('Chicken biryani');
    await j.tap('Chicken biryani');
    await j.tap('Paneer roll');

    // Somebody else was faster. The tray says so and does not take money.
    j.campus.canteen.setStock('biryani', 1);
    await j.wait();
    j.sees('Chicken biryani: only 1 left.');
    j.campus.canteen.setStock('biryani', 0);
    await j.wait();
    j.sees('Chicken biryani has sold out, so it is off your tray.');
    expect(j.campus.canteen.place(Cast.student, {'biryani': 1}), isNull);
    await j.tap('Pay and send it in', then: 2600);
    expect(j.campus.wallet.balance(Cast.student), 640 - 65);

    // Ira changes their mind.
    await j.tap('Cancel and get ₹65 back');
    await j.tap('Cancel the order');
    j
      ..sees('Nothing was cooked')
      ..sees('₹65 is back in your wallet.');
    expect(j.campus.wallet.balance(Cast.student), 640);
    await j.tap('Look at the menu', then: 1200);
    await j.tap('Paneer roll');
    await j.tap('Pay and send it in', then: 2600);

    // Now the kitchen has to say no, and says why in the same words.
    await j.become(Role.cafeteria);
    expect(j.badge('Rail'), 4);
    await j.tap(
      find.descendant(of: find.byType(OrderRow), matching: find.text('1 Paneer roll')),
      last: true,
    );
    await j.tap('Cancel token 49');
    await j.tap('Paneer roll ran out');
    expect(j.badge('Rail'), 3);
    await j.become(Role.student);
    await j.mail('Token 49 is cancelled');
    j
      ..sees('Paneer roll ran out')
      ..sees('₹65 is back in your wallet.');
    expect(j.campus.wallet.balance(Cast.student), 640);
  });

  testWidgets('the special and the mess reach the whole campus', (tester) async {
    final j = await Journey.begin(tester, Role.cafeteria);
    await j.tap('Someone at the counter');
    await j.tap('Masala dosa');
    await j.tap('Take ₹55 and print', then: 3000);
    await j.tap('Clip it on the rail', then: 2500);
    expect(j.badge('Rail'), 4);

    await j.tab('Menu');
    await j.tap('Pick today’s special');
    await j.tap('Chole bhature', last: true);
    await j.become(Role.student);
    await j.tab('Campus');
    await j.tap('Today’s special: Chole bhature');
    await j.tap('Order food');
    j.sees('Canteen');

    // The cook asks who comes to lunch, Ira skips it, and one plate less is
    // cooked.
    await j.become(Role.cafeteria);
    await j.tap(RegExp('^Lunch for 238'));
    await j.tap('Ask the hostel who is coming');
    await j.become(Role.student);
    await j.mail('Coming to lunch?');
    await j.tap('See what the mess cooks');
    await j.tap('Skip it');
    j.sees('237 are coming');
    await j.become(Role.cafeteria);
    await j.look('Lunch for 237');
  });

  testWidgets('a repair goes to Suraj, comes back once and is closed', (tester) async {
    final j = await Journey.begin(tester, Role.student);
    await j.tap('A repair');
    await j.tap('Ask for a repair', then: 1200);
    await j.tap('Water');
    await j.tap('It drips');
    await j.tap('Next');
    await j.tap('Urgent');
    await j.tap('Knock first');
    await j.tap('Done');
    await j.tap('Tear off and send', then: 2600);
    j.sees('Asked just now. Meera finds someone.');

    await j.handOver(Role.warden);
    j.sees('Who fixes it?');
    await j.tap('Give to Suraj', then: 1600);
    j.sees('Suraj has it');

    await j.become(Role.facilities);
    expect(j.badge('Jobs'), 4);
    await j.mail('Urgent: leaking tap');
    await j.tap('Start');
    await j.tap(find.bySemanticsLabel('One more Tap washer'));
    await j.tap('New washer.');
    // The picture with the bolt is far above the notes. The page has to show it
    // go in all the same.
    await j.tap('Done', then: 2600);
    j.sees('It works again');
    expect(j.campus.jobs.parts['Tap washer'], 23);

    await j.handOver(Role.student);
    await j.tap('Turn it on');
    j.sees('Does it work?');
    await j.tap('Still broken');
    j.sees('It is still broken, so it went back.');

    await j.handOver(Role.facilities);
    j.sees('Still broken, Ira tried it');
    await j.tap('Start');
    await j.tap('Done', then: 2600);
    await j.handOver(Role.student);
    await j.tap('It works');
    await j.look('Better than new. 5 petals out of 5.');

    await j.become(Role.facilities);
    expect(j.badge('Jobs'), 3);
    await j.mail('It works again: leaking tap');
    j.sees('5 petals out of 5 from Ira');
    await j.home();
    await j.tab('Store');
    await j.tap('Geyser element');
    await j.tap('Put in 10');
    j.sees('Fan capacitor is low');
  });

  testWidgets('one repair is picked up, another goes to Vinay', (tester) async {
    final j = await Journey.begin(tester, Role.facilities);
    await j.tap('No Wi-Fi in the corner room', last: true);
    await j.tap('Take it');
    await j.tap('Start');
    await j.tap('Done', then: 2600);
    j.sees('Riya has a message to try it. The petals come back to this card.');

    await j.become(Role.warden);
    await j.tab('Repairs');
    j.sees('One new card');
    await j.tap('No Wi-Fi in the corner room');
    j.sees('Suraj took it');
    await j.back();
    await j.look('Give to Vinay');
    await j.tap('Give to Vinay', then: 1600);
    j.sees('Vinay has the card for Kaveri 304');
    expect(j.badge('Repairs'), 0);

    // Vinay and Riya are nobody's role, so the campus plays them.
    final alive = LiveCampus(j.campus, j.session);
    for (var i = 0; i < 4; i++) {
      await j.later(const Duration(minutes: 1));
      alive.beat();
    }
    await j.wait();
    expect(
      (j.campus.jobs.byId('jb-1').status, j.campus.jobs.byId('jb-2').status),
      (JobStatus.confirmed, JobStatus.confirmed),
    );
  });

  testWidgets('a guest of Ira comes in and goes home', (tester) async {
    final j = await Journey.begin(tester, Role.student);
    await j.lookUp('Expect a visitor');
    await j.type('Asha Rao', into: 'Name');
    await j.type('9845055512', into: 'Phone');
    await j.tap('Next');
    await j.tap('Friend');
    await j.tap('Next');
    await j.tap('In half an hour');
    await j.tap('Next');
    await j.tap('On foot');
    await j.tap('Done');
    await j.tap('Tear off the pass', then: 2000);
    await j.tap('Send the pass', then: 2200);
    j.sees('Pass sent');

    await j.become(Role.security);
    expect(j.badge('Visitors'), 2);
    await j.mail('Asha Rao is expected');
    j
      ..sees('Asha is early')
      ..sees('Friend, for Ira Sen');
    await j.tap('Let Asha in', then: 2600);
    expect(j.campus.gate.book.first.name, 'Asha Rao');

    await j.become(Role.student);
    j.sees('Friend, for Ira. 10:50 am');
    await j.mail('Asha Rao is inside');
    await j.handOver(Role.security);
    await j.tap('See Asha out', then: 2600);
    j.sees('Asha went home');
    await j.become(Role.student);
    expect(j.letters.first.title, 'Asha Rao went home');
  });

  testWidgets('someone who is not on the list has to be known', (tester) async {
    final j = await Journey.begin(tester, Role.security);
    await j.tab('Visitors');
    await j.tap('Someone not on the list');
    await j.type('Nitin Joshi', into: 'Name');
    await j.type('9845055512', into: 'Phone');
    await j.tap('Next');
    await j.type('kavya');
    await j.tap('Associate professor, Computer Science');
    await j.tap('Delivery');
    await j.tap('Done');
    await j.tap('Tear off the pass', then: 2000);
    j.sees('Kavya has not answered yet');

    await j.handOver(Role.teacher);
    j.sees('Harpreet asks if you expect them.');
    await j.tap('Turn them away');
    j.sees('You said no. Harpreet turns them away.');

    await j.handOver(Role.security);
    j.misses('Let Nitin in');
    await j.tap('Turn away');
    await j.tap('Turn away', last: true, then: 2200);
    j.sees('Nitin was not let in');

    await j.become(Role.teacher);
    await j.mail('Nitin Joshi was turned away');
    await j.look(RegExp('You did not expect them.'));
  });

  testWidgets('a parcel opens for the right code only', (tester) async {
    final j = await Journey.begin(tester, Role.security);
    await j.lookUp('Take a parcel in');
    await j.type('ira sen');
    await j.tap('Ira Sen', last: true);
    await j.tap('Redstart');
    await j.tap('Next');
    await j.tap('Large box');
    await j.tap('Put it on the shelf', then: 1600);
    final parcel = j.campus.gate.parcels.first;
    Future<void> type(String code) async {
      for (final d in code.split('')) {
        await j.tap(find.bySemanticsLabel(d), then: 200);
      }
      await j.wait();
    }

    await j.become(Role.student);
    j.sees(parcel.otp.split('').join(' '));
    await j.tap(find.byType(InboxBell));
    // An older one from another courier waits as well.
    j.sees('A parcel is waiting at Banyan Gate', times: 2);
    await j.tap('Redstart. Read out the code to collect it.');
    j.sees('A parcel for you');
    await j.handOver(Role.security);
    await type(parcel.otp == '1234' ? '4321' : '1234');
    j.sees('That is not the code. The box stays shut.');
    expect(parcel.waiting, isTrue);
    await type(parcel.otp);
    j.sees('The code was right, so it went home with Ira.');
    await j.tap('One more for Ira');
    j.sees(RegExp('from Hoopoe'));

    await j.become(Role.student);
    await j.mail('Parcel collected');
    j.sees('It is yours now');
    expect(j.unread, isNot(contains('Parcel collected')));
  });

  testWidgets('the round goes on past a place, and a broken fence is mended', (tester) async {
    final j = await Journey.begin(tester, Role.security);
    await j.tap(find.bySemanticsLabel(RegExp('^Punch Diya')), then: 2600);
    expect(j.badge('Gate'), 1);
    expect(j.campus.gate.book.first.note, 'GP-9738');

    await j.tab('Rounds');
    j.sees('Banyan Block next');
    await j.tap('Tag Banyan Block', then: 1600);
    // The torch goes on to the library.
    final walk = tester.widget<TorchWalk>(find.byType(TorchWalk)),
        room = tester.getRect(find.byType(TorchWalk));
    final torch = await tester.startGesture(
      room.topLeft + PlanLayout(room.size, walk.clear, const []).at('library'),
    );
    await j.wait(1200);
    await torch.up();
    await j.wait(1600);
    j
      ..sees('Kaveri House was missed')
      ..sees('Missed', times: 2);
    for (final place in ['Kaveri House', 'Palash Grounds', 'Bus Bay']) {
      await j.tap('Tag $place', then: 1600);
    }
    j.sees('The round is done');
    await j.tap('Start a new round');
    await j.look('The last round was done today at 10:20 am.');

    await j.tap('Report one');
    await j.tap('Broken fence');
    await j.tap('Next');
    await j.tap('Palash Grounds', last: true);
    await j.tap('Done');
    await j.tap('Write it down', then: 1600);
    await j.tap('Broken fence');
    await j.tap('Ask for a repair');
    await j.tap('Next');
    await j.tap('It can wait');
    await j.tap('Done');
    await j.tap('Tear off and send', then: 2400);
    await j.handOver(Role.warden);
    j
      ..sees('Who fixes it?')
      ..sees('Harpreet, just now');
  });
}
