import '../../../core/core.dart';

/// Asks why a paper is refused. The answer is written on the paper.
Future<void> showRefuse(BuildContext context, PaperRequest request) async {
  final who = context.campus.people.byId(request.studentId),
      papers = context.campus.papers,
      page = Navigator.of(context).context;
  final why = await askWhy(
    context,
    title: 'Why not?',
    lead: '${who.first} reads your answer on the paper and can ask again.',
    usual: const [
      'The name does not match',
      'A bill is still open',
      'Say what it is for',
      'You have one that is still valid',
    ],
    send: 'Send it back',
  );
  // The request was taken back in the meantime. The page below shows that.
  if (why == null || !papers.pending.contains(request)) return;
  papers.decide(request.id, seal: false, reason: why);
  if (page.mounted) say(page, '${who.first} knows why', icon: Icons.reply_rounded);
}
