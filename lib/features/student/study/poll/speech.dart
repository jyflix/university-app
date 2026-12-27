import '../../../../core/core.dart';

/// Something a person said: their face, and a bubble pointing at it.
class Speech extends StatelessWidget {
  const Speech({super.key, required this.who, required this.line, required this.child});
  final Person who;

  /// Who and when, above the words.
  final String line;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(padding: const EdgeInsets.only(top: 8), child: FaceAvatar.of(who, size: 48)),
        const SizedBox(width: 14),
        Expanded(
          child: CustomPaint(
            painter: _BubblePainter(h.dark ? h.well : h.paper),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(line, style: T.small.tint(h.inkSoft)),
                  const SizedBox(height: 4),
                  child,
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _BubblePainter extends CustomPainter {
  _BubblePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = color;
    canvas
      ..drawPath(Corners.soft(20).getOuterPath(Offset.zero & size), p)
      ..drawPath(
        Path()
          ..moveTo(2, 20)
          ..quadraticBezierTo(-6, 30, -11, 31)
          ..quadraticBezierTo(-4, 40, 6, 42)
          ..close(),
        p,
      );
  }

  @override
  bool shouldRepaint(_BubblePainter old) => old.color != color;
}

/// The open question of the section, on the Study tab.
class PollTeaser extends StatelessWidget {
  const PollTeaser({super.key});

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final me = context.me;
    final poll = context.watch<PollStore>().liveFor(me.section!);
    if (poll == null) return const SizedBox.shrink();
    final asker = context.campus.people.byId(poll.byId);
    final mine = poll.votes[me.id];
    return Padding(
      padding: const EdgeInsets.only(top: Gap.section),
      child: Press(
        onTap: () => context.openLink(AppLink(LinkKind.poll, poll.id)),
        give: .98,
        child: Speech(
          who: asker,
          line: '${asker.styled} asks the\u00A0class',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(poll.question, style: T.heading),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      mine == null ? 'Answer' : 'You said: ${poll.options[mine]}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: T.label.tint(h.bloomText),
                    ),
                  ),
                  const SizedBox(width: 10),
                  RollingNumber(
                    poll.votes.length,
                    style: T.figureSmall.tint(h.inkSoft),
                    duration: const Duration(milliseconds: 420),
                  ),
                  Text(
                    poll.votes.length == 1 ? ' answer' : ' answers',
                    style: T.small.tint(h.inkSoft),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
