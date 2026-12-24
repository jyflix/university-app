import '../../../core/core.dart';

/// Opens the conversation with [who], or asks for the first line when there is
/// none yet: a conversation exists once something has been said in it.
Future<void> writeTo(BuildContext context, Person who) async {
  final me = context.me;
  final chat = context.campus.chat;
  ChatThread? found() => chat.threads.where((t) => t.members.contains(me.id) && t.members.contains(who.id) && t.lines.isNotEmpty).firstOrNull;
  var thread = found();
  if (thread == null) {
    final text = await showCampusSheet<String>(
      context,
      title: 'Write to ${who.styled}',
      lead: who.title,
      builder: (_) => const _FirstLine(),
    );
    if (text == null || !context.mounted) return;
    thread = chat.between(me.id, who.id);
    chat.send(thread.id, me.id, text);
  }
  context.openLink(AppLink(LinkKind.thread, thread.id));
}

class _FirstLine extends StatefulWidget {
  const _FirstLine();

  @override
  State<_FirstLine> createState() => _FirstLineState();
}

class _FirstLineState extends State<_FirstLine> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = _text.text.trim();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      CampusField(label: 'Message', controller: _text, hint: 'Say who you are and what it is about', lines: 3, maxLength: 240, autofocus: true, onChanged: (_) => setState(() {})),
      const SizedBox(height: 12),
      CampusButton('Send', icon: Icons.send_rounded, onTap: text.isEmpty ? null : () => Navigator.pop(context, text)),
    ]);
  }
}

/// The two people on campus a guardian writes to, with the last thing said.
class PeopleToAsk extends StatelessWidget {
  const PeopleToAsk({super.key});

  @override
  Widget build(BuildContext context) {
    final chat = context.watch<ChatStore>();
    final people = context.campus.people;
    final me = context.me;
    final who = [(people.persona(Role.teacher), 'For anything in class'), (people.persona(Role.warden), 'For anything at ${University.hostel}')];
    return Column(children: [
      for (final (i, (p, about)) in who.indexed)
        CampusRow(
          leading: FaceAvatar.of(p, size: 46),
          title: p.styled,
          sub: switch (chat.threads.where((t) => t.members.contains(me.id) && t.members.contains(p.id) && t.lines.isNotEmpty).firstOrNull?.lines.last) {
            final l? => '${l.fromId == me.id ? 'You: ' : ''}${l.text}',
            null => about,
          },
          trailing: Icon(Icons.chat_bubble_rounded, size: 21, color: context.hues.bloomText),
          onTap: () => writeTo(context, p),
          rule: i == 0,
        ),
    ]);
  }
}
