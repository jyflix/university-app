import '../../../core/core.dart';

/// A waiting certificate as a slip in a list, with the face of whoever asked.
class PaperNote extends StatelessWidget {
  const PaperNote(this.request, {super.key, required this.onTap});
  final PaperRequest request;
  final void Function(BuildContext sheet) onTap;

  @override
  Widget build(BuildContext context) {
    final who = context.campus.people.byId(request.studentId);
    return _Note(
      paper: Paper.white,
      who: who,
      title: request.kind.label,
      line: '${who.name}. ${request.why}',
      at: request.at,
      onTap: onTap,
    );
  }
}

/// A leave letter as a slip in a list.
class LeaveNote extends StatelessWidget {
  const LeaveNote(this.leave, {super.key, required this.onTap});
  final Leave leave;
  final void Function(BuildContext sheet) onTap;

  @override
  Widget build(BuildContext context) {
    final who = context.campus.people.byId(leave.personId);
    final now = context.watchNow();
    return _Note(
      paper: Paper.buff,
      who: who,
      title: who.styled,
      line:
          '${leave.days == 1 ? Fmt.day(leave.from, now) : '${Fmt.day(leave.from, now)} to ${Fmt.dayIn(leave.to, now)}'}. ${leave.reason}',
      at: leave.askedAt,
      onTap: onTap,
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({
    required this.paper,
    required this.who,
    required this.title,
    required this.line,
    required this.at,
    required this.onTap,
  });
  final Paper paper;
  final Person who;
  final String title;
  final String line;
  final DateTime at;
  final void Function(BuildContext sheet) onTap;

  @override
  Widget build(BuildContext context) => Builder(
    builder: (sheet) => Press(
      onTap: () => onTap(sheet),
      give: .98,
      child: Slip(
        paper: paper,
        padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
        child: Row(
          children: [
            FaceAvatar.of(who, size: 46),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: T.lead.tint(Hues.slipInk)),
                  const SizedBox(height: 2),
                  Text(
                    line,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: T.small.tint(Hues.slipInkSoft),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(Fmt.ago(at, context.watchNow()), style: T.tiny.tint(Hues.slipInkSoft)),
          ],
        ),
      ),
    ),
  );
}
