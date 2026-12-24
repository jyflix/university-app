import '../../../../core/core.dart';

/// Conversations of [me] that have at least one line, newest first.
List<ChatThread> talksOf(ChatStore chat, String me) => [
      for (final t in chat.threads)
        if (t.lines.isNotEmpty && t.members.contains(me)) t
    ]..sort((a, b) => b.lines.last.at.compareTo(a.lines.last.at));

/// How many conversations have something new for [me].
int unreadTalks(ChatStore chat, String me) => talksOf(chat, me).where((t) => t.unread(me) > 0).length;

/// Three or four things [me] might say next. They answer what [other] said
/// last, or open the conversation when nothing waits for an answer.
List<String> quickReplies({required Person me, required Person other, required ChatLine? last}) {
  if (last == null || last.fromId == me.id) return _openers(me.role, other.role);
  final text = last.text.toLowerCase();
  bool about(List<String> words) => words.any(text.contains);
  final question = text.trim().endsWith('?');
  if (question && about(['in the room', 'someone in'])) return const ['Yes, someone will be there', 'After four is better', 'Take the spare key'];
  if (question && about(['class', 'slot'])) return const ['Yes, send me the slot', 'Which section is it?', 'Not this week, sorry'];
  if (question && about(['call'])) return const ['Yes, call now', 'I will call myself', 'Wait ten minutes'];
  if (about(['book', 'renew', 'due soon'])) return const ['I will bring it back today', 'Can I renew it once?', 'It is in my bag'];
  if (about(['fee', 'payment', 'pay it'])) return const ['I will pay it today', 'Two parts would help', 'Send me the bill again'];
  if (about(['by two', 'within the hour', 'on it'])) return const ['Good, thank you', 'Knock first', 'Tell me when it is done'];
  if (about(['come by', 'at four'])) return const ['I will be there', 'Can it be tomorrow?', 'Thank you'];
  if (question) {
    return switch (me.role) {
      Role.teacher => const ['Yes, that is fine', 'Ask me after class', 'Not this time'],
      Role.guardian => const ['Yes, go ahead', 'Let me ask at home', 'I would rather not'],
      Role.warden => const ['Yes, I will note it', 'After the evening round', 'Not without a pass'],
      Role.security => const ['Yes, at the gate', 'Send them to me', 'I will check the book'],
      Role.cafeteria => const ['Yes, it is on the stove', 'In ten minutes', 'Sold out, sorry'],
      Role.facilities => const ['I can come at two', 'It needs a part first', 'Is it urgent?'],
      _ => const ['Yes', 'Give me until evening', 'No, sorry'],
    };
  }
  return switch (me.role) {
    Role.student => const ['Thank you', 'Okay, I will', 'One more question'],
    Role.guardian => const ['Thank you for telling me', 'How is the attendance?', 'I will talk to them'],
    Role.teacher => const ['Good', 'Show me in the next class', 'Send it in writing'],
    _ => const ['Noted', 'Thank you', 'I will let you know'],
  };
}

List<String> _openers(Role me, Role other) => switch ((me, other)) {
      (Role.student, Role.teacher) => const ['May I ask about the last class?', 'Can I meet you today?', 'I will miss the next class'],
      (Role.student, Role.warden) => const ['May I come back late tonight?', 'Something in my room is broken', 'I am going home this weekend'],
      (Role.student, Role.guardian) => const ['I reached safely', 'Can you sign my outpass?', 'Call me when you are free'],
      (Role.guardian, Role.teacher) => const ['How is the work going?', 'Can we talk this week?', 'Is the attendance all right?'],
      (Role.guardian, _) => const ['Could you call me back?', 'I have a question about a bill', 'Thank you for your help'],
      (_, Role.facilities) => const ['Something needs a repair', 'When can you come?', 'Thank you, it works now'],
      (_, Role.security) => const ['A visitor is on the way', 'Is the side gate open?', 'Thank you for your help'],
      (_, Role.cafeteria) => const ['Can you keep a plate for me?', 'We will be twenty more tonight', 'Lunch was good today'],
      (_, Role.student) => const ['Come and see me today', 'Is everything all right?', 'Thank you'],
      _ => const ['Do you have a minute?', 'Can we meet today?', 'Thank you for your help'],
    };
