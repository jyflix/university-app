import '../../../core/core.dart';
import 'callers.dart';

/// Opens a list of everybody at the gate, for when there are more than fit into
/// the picture. Returns whoever is called to the bar, or null.
Future<Caller?> showQueue(BuildContext context, List<Caller> callers) => showCampusSheet<Caller>(
  context,
  title: '${callers.length} people at the gate',
  lead: 'Tap someone to call them to the bar.',
  builder: (context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, c) in callers.indexed)
        CampusRow(
          leading: FaceAvatar(c.face, seed: c.seed, size: 46),
          title: c.name,
          sub:
              '${c.guest
                  ? 'Visitor'
                  : c.out
                  ? 'Going out'
                  : 'Coming back'}, ${Fmt.time(c.due)}',
          trailing: Icon(
            c.out ? Icons.logout_rounded : Icons.login_rounded,
            size: 22,
            color: context.hues.inkFaint,
          ),
          onTap: () => Navigator.of(context).pop(c),
          rule: i < callers.length - 1,
        ),
    ],
  ),
);

/// The note on the banyan: how many more are waiting than the picture shows.
class MoreNote extends StatelessWidget {
  const MoreNote(this.more, {super.key, required this.tone, required this.onTap});
  final int more;
  final SkyTone tone;
  final VoidCallback onTap;

  static const size = Size(56, 50);

  @override
  Widget build(BuildContext context) => Press(
    onTap: onTap,
    label: more == 1 ? 'One more person waits at the gate' : '$more more people wait at the gate',
    hint: 'Shows everyone',
    child: ExcludeSemantics(
      child: Transform.rotate(
        angle: -.05,
        child: CustomPaint(
          size: size,
          painter: _NotePainter(tone.on(const Color(0xFFFFF8E6))),
          child: SizedBox.fromSize(
            size: size,
            child: Padding(
              padding: const EdgeInsets.only(top: 9),
              child: MediaQuery.withNoTextScaling(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    RollingNumber(
                      more,
                      style: T.figure.size(20).copyWith(height: 1).tint(Hues.slipInk),
                    ),
                    Text(
                      'more',
                      style: T.tiny.size(12.5).weight(640).copyWith(height: 1.1).tint(Hues.slipInk),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _NotePainter extends CustomPainter {
  const _NotePainter(this.paper);
  final Color paper;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint();
    final sheet = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(3));
    canvas
      ..drawRRect(sheet.shift(const Offset(1.5, 3)), p..color = const Color(0x4414091F))
      ..drawRRect(sheet, p..color = paper)
      ..drawCircle(Offset(size.width / 2, 6), 3.2, p..color = const Color(0xFF3B3548))
      ..drawCircle(Offset(size.width / 2 - .9, 5.2), 1, p..color = const Color(0xFFB9C4D2));
  }

  @override
  bool shouldRepaint(_NotePainter old) => old.paper != paper;
}
