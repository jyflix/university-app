import 'clock.dart';
import 'people.dart';

/// What [who] writes back to [text]. Null when nothing is left to say. Nobody
/// promises to write again, for they never do.
String? answer(Person who, String text, CampusClock clock) {
  final said = text.trim().toLowerCase(), asks = said.endsWith('?'), over = !asks && _over.hasMatch(said);
  if (said.contains('thank')) return 'You’re welcome.';
  if (clock.night) {
    return switch (who.role) {
      _ when over => null,
      Role.security || Role.health => asks ? 'Yes. Someone is always up here.' : 'Noted. I am here all night.',
      _ => asks ? 'It is late. Ask me again in the morning.' : 'Read it. Sleep well.',
    };
  }
  final (known, question, news) = _of(who.role, clock.hour < 15.5 ? 'at four' : 'tomorrow at four');
  String? find(List<(String, String)> all) => all.where((k) => RegExp('\\b(?:${k.$1})').hasMatch(said)).firstOrNull?.$2;
  return find(known) ?? (over ? null : find(_anyone) ?? (asks ? question : news));
}

/// `Okay, I will`, `Good`, `Yes, call now`: short, and the end of it.
final _over = RegExp(r'^(ok|okay|good|noted|fine|great|sure|yes|no|not this|knock|i will|i would rather|it is in my|let me ask|ask me|give me until|in ten minutes|sold out|send it in|show me in)\b[^?]{0,30}$');

/// What everybody is asked, and says.
const _anyone = [
  ('do you have a minute|(one more|a) question', 'Of course. What is it about?'),
  ('call', 'Ring me, I have the phone here.'),
  ('can it be tomorrow', 'Tomorrow is fine too.'),
  (r'(hello|hi|good (morning|afternoon|evening)|namaste)\b', 'Hello. What can I do for you?'),
];

/// What they are often asked, by the words that give it away, and what they say
/// to any other question and to any other news.
(List<(String, String)>, String, String) _of(Role role, String four) => switch (role) {
      Role.teacher => (
          const [
            ('miss ', 'Ask a classmate for the notes, and see me after the next class.'),
            ('attendance', 'It is in the app, course by course. Write to me if a day looks wrong.'),
            ('work going|homework', 'Better every week. The homework could come earlier.'),
          ],
          'Come by $four, room 210. We will sort it out.',
          'Thank you for writing. Tell me more after class.',
        ),
      Role.guardian => (
          const [
            ('sign|outpass', 'Send it over. I will look at it at once.'),
            ('reached|arrived', 'Good to know. Eat something.'),
            ('everything all right', 'Yes, all is well. And with you?'),
          ],
          'Let us talk about it tonight.',
          'Thank you for telling me.',
        ),
      Role.warden => (
          const [
            (r'late\b', 'Then ask for an outpass, and the gate lets you in.'),
            ('going home|weekend', 'Then I need an outpass from you, signed at home.'),
            ('broken|repair', 'Write a repair card, and I send someone.'),
          ],
          'Come to my room, ground floor. We look it up together.',
          'Noted. Thank you.',
        ),
      Role.student => (
          const [
            ('everything all right', 'Yes, all fine. Thank you for asking.'),
            ('come and see|come by|meet', 'I will be there after class.'),
          ],
          'Can I come by and tell you?',
          'Okay. I will take care of it.',
        ),
      Role.security => (
          const [
            ('visitor|guest', 'Write a guest pass, and the bar goes up.'),
            ('side gate', 'Until ten. After that only Banyan Gate.'),
            ('parcel', 'Bring the code, and it is yours.'),
          ],
          'Ask me at the gate. I am here until ten.',
          'Noted. I will keep an eye open.',
        ),
      Role.cafeteria => (
          const [
            ('keep a plate', 'I will keep one until ten.'),
            ('.*more tonight', 'Then I put on more rice.'),
            ('.*was good', 'That is good to hear. I will tell Devika.'),
          ],
          'Come to the counter, and I will see what I can do.',
          'All right. Come early, it goes fast.',
        ),
      Role.facilities => (
          const [
            ('.*works now', 'That is how I like it.'),
            ('when', 'Within the hour, if nothing leaks on the way.'),
            ('repair|broken', 'Write a repair card, then I bring the right part.'),
          ],
          'I will have a look on my next round.',
          'On it.',
        ),
      Role.accounts => (
          const [
            ('bills?\\b|fee|pay', 'You find it under Bills, line by line. What does not fit?'),
          ],
          'Come to the Clock Tower. It is quicker with the papers on the table.',
          'Noted, it is in the file.',
        ),
      Role.admin => (
          const [
            ('leave', 'Send the request, and I will look at it today.'),
          ],
          'Send it to my office, and I will look at it today.',
          'I have made a note.',
        ),
      _ => (
          const [],
          'Come by $four. It is easier to show you.',
          'Noted. I will see to it.',
        ),
    };
