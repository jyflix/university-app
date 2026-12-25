import '../../../core/core.dart';

/// The folder of one patient: why they are here, what they must never be
/// given, and what happened before.
class PatientFile extends StatelessWidget {
  const PatientFile(this.visit, {super.key});
  final Visit visit;

  @override
  Widget build(BuildContext context) {
    final who = context.campus.people.byId(visit.personId);
    final health = context.watch<HealthStore>();
    final now = context.watchNow();
    final before = [for (final v in health.of(who.id)) if (v.id != visit.id && v.status == VisitStatus.done) v]..sort((a, b) => b.seenAt!.compareTo(a.seenAt!));
    final light = IndoorLight.of(context);
    return CustomPaint(
      painter: _FolderPainter(light),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 40, 18, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Press(
            onTap: () => context.showPerson(who),
            give: .98,
            label: '${who.name}, open their card',
            child: Row(children: [
              FaceAvatar.of(who, size: 54),
              const SizedBox(width: 13),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(who.name, style: T.heading.tint(Hues.slipInk)),
                  Text(who.room == null ? who.title : '${who.title}, room\u00A0${who.room}', style: T.small.tint(Hues.slipInkSoft)),
                ]),
              ),
              if (who.blood case final blood?) ...[
                const SizedBox(width: 12),
                Column(children: [
                  Text(blood, style: T.figure.size(25).tint(Hues.stampRed)),
                  Text('Blood', style: T.tiny.tint(Hues.slipInkSoft)),
                ]),
              ],
            ]),
          ),
          const SizedBox(height: 14),
          SlipField('Came in with', visit.reason, strong: true),
          const SizedBox(height: 12),
          _Allergies(who),
          const SizedBox(height: 14),
          Text(before.isEmpty ? 'First time here' : 'Earlier', style: T.label.weight(700).tint(Hues.slipInk)),
          for (final v in before.take(3))
            Press(
              onTap: () => context.openLink(AppLink(LinkKind.visit, v.id)),
              give: .985,
              child: Padding(
                padding: const EdgeInsets.only(top: 9),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  ConstrainedBox(constraints: const BoxConstraints(minWidth: 62), child: Text(Fmt.day(v.seenAt!, now), style: T.small.weight(640).tint(Hues.slipInk))),
                  const SizedBox(width: 10),
                  Expanded(child: Text('${v.reason}. ${v.note ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis, style: T.small.tint(Hues.slipInkSoft))),
                ]),
              ),
            ),
        ]),
      ),
    );
  }
}

/// In red and in words, or a plain line when there is nothing to fear.
class _Allergies extends StatelessWidget {
  const _Allergies(this.who);
  final Person who;

  @override
  Widget build(BuildContext context) {
    if (who.allergies.isEmpty) return Text('No allergies on file.', style: T.body.tint(Hues.slipInkSoft));
    final names = [for (final a in who.allergies) a.toLowerCase()].join(' and ');
    return DecoratedBox(
      decoration: BoxDecoration(color: Hues.stampRed.withValues(alpha: .1), borderRadius: BorderRadius.circular(8)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 11),
        child: Row(children: [
          const Icon(Icons.warning_amber_rounded, size: 22, color: Hues.stampRed),
          const SizedBox(width: 10),
          Expanded(child: Text('Allergic to $names', style: T.lead.weight(740).tint(Hues.stampRed))),
        ]),
      ),
    );
  }
}

/// A manila folder with a tab, and the sheet inside it.
class _FolderPainter extends CustomPainter {
  _FolderPainter(this.light);
  final IndoorLight light;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, p = Paint();
    final back = Path()
      ..moveTo(0, 20)
      ..lineTo(0, 10)
      ..quadraticBezierTo(0, 2, 9, 2)
      ..lineTo(w * .36, 2)
      ..quadraticBezierTo(w * .39, 2, w * .41, 8)
      ..lineTo(w * .43, 14)
      ..lineTo(w - 9, 14)
      ..quadraticBezierTo(w, 14, w, 23)
      ..lineTo(w, h - 8)
      ..quadraticBezierTo(w, h, w - 8, h)
      ..lineTo(8, h)
      ..quadraticBezierTo(0, h, 0, h - 8)
      ..close();
    Color paper(int c) => light.night ? Color.lerp(Color(c), const Color(0xFF1B1440), .1)! : Color(c);
    canvas
      ..drawPath(back.shift(const Offset(0, 3)), p..color = const Color(0x1F1C1030))
      ..drawPath(back, p..color = paper(0xFFE2BE7B))
      ..drawRRect(RRect.fromLTRBR(7, 19, w - 5, h - 5, const Radius.circular(3)), p..color = paper(0xFFD8D2C4))
      ..drawRRect(RRect.fromLTRBR(5, 22, w - 7, h - 7, const Radius.circular(3)), p..color = paper(0xFFFFFCF4));
    // A clip holds the sheet.
    final wire = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..color = light.on(const Color(0xFF8A93A8));
    canvas.drawPath(
      Path()
        ..moveTo(w * .62 - 10, 27)
        ..lineTo(w * .62 - 10, 11)
        ..arcToPoint(Offset(w * .62, 11), radius: const Radius.circular(5))
        ..lineTo(w * .62, 31)
        ..arcToPoint(Offset(w * .62 - 7, 31), radius: const Radius.circular(3.5))
        ..lineTo(w * .62 - 7, 15),
      wire,
    );
  }

  @override
  bool shouldRepaint(_FolderPainter old) => old.light != light;
}
