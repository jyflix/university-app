import '../../../../core/core.dart';

/// The exams ahead: the next one on a tear-off calendar, the rest as a list,
/// and the hall ticket that gets you in.
class ExamSection extends StatelessWidget {
  const ExamSection({super.key});

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final now = context.watchNow();
    final exams = [for (final e in context.watch<ExamStore>().exams) if (e.start.add(Duration(minutes: e.minutes)).isAfter(now)) e];
    if (exams.isEmpty) return const SizedBox.shrink();
    final table = context.campus.timetable;
    final next = exams.first;
    final days = dateOnly(next.start).difference(dateOnly(now)).inDays;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionHead('Exams', top: 34),
      const SizedBox(height: 8),
      Row(children: [
        _Leaf(next.start),
        const SizedBox(width: 18),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(days == 0 ? 'Today' : (days == 1 ? 'Tomorrow' : 'In $days days'), style: T.title.tint(days < 3 ? h.bad : h.ink)),
            const SizedBox(height: 3),
            Text(table.course(next.code).name, style: T.lead),
            const SizedBox(height: 2),
            Text('${Fmt.time(next.start)}, ${next.hall}, seat\u00A0${next.seat}', style: T.small.tint(h.inkSoft)),
          ]),
        ),
      ]),
      const SizedBox(height: 18),
      for (final e in exams.skip(1))
        Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: h.line))),
          child: Row(children: [
            SizedBox(width: MediaQuery.textScalerOf(context).scale(62), child: Text(Fmt.dayMonth(e.start), style: T.figureSmall.size(17).tint(h.ink))),
            Expanded(child: Text(table.course(e.code).name, style: T.body.weight(540))),
            const SizedBox(width: 10),
            Text('Seat ${e.seat}', style: T.figureSmall.tint(h.inkSoft)),
          ]),
        ),
      const SizedBox(height: 8),
      Builder(
        builder: (slip) => Press(
          onTap: () => slip.pushPaper(const HallTicketPage(), paper: Paper.white),
          give: .98,
          child: SlipNote(paper: Paper.white, icon: Icons.badge_rounded, title: 'Hall ticket', line: 'Bring it to all ${exams.length} papers', figure: context.me.section),
        ),
      ),
    ]);
  }
}

/// The hall ticket, full size.
class HallTicketPage extends StatelessWidget {
  const HallTicketPage({super.key});

  @override
  Widget build(BuildContext context) => CampusPage(title: 'Hall ticket', lead: 'Show it at the door of the exam hall.', children: [
        const SizedBox(height: 6),
        HallTicketSlip(context.watch<ExamStore>().exams, context.me),
      ]);
}

/// One day of a tear-off calendar.
class _Leaf extends StatelessWidget {
  const _Leaf(this.day);
  final DateTime day;

  @override
  Widget build(BuildContext context) => MediaQuery.withNoTextScaling(
        child: SizedBox(
          width: 82,
          height: 96,
          child: CustomPaint(
            painter: _LeafPainter(context.hues.dark),
            child: Column(children: [
              SizedBox(height: 27, child: Center(child: Text(Fmt.month(day), style: T.label.size(14).tint(Colors.white)))),
              Expanded(child: Center(child: Text('${day.day}', style: T.figureLarge.tint(Hues.slipInk)))),
              Padding(padding: const EdgeInsets.only(bottom: 9), child: Text(Fmt.weekday(day), style: T.tiny.width(88).tint(Hues.slipInkSoft))),
            ]),
          ),
        ),
      );
}

class _LeafPainter extends CustomPainter {
  _LeafPainter(this.dark);
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    final paper = dark ? const Color(0xFFE6E1EC) : Colors.white;
    // The days after it, still on the block.
    for (final (i, c) in const [Color(0xFFCFC7DB), Color(0xFFE2DCEB)].indexed) {
      canvas.drawRRect(RRect.fromRectAndRadius(r.shift(Offset(0, 6.0 - i * 3)), const Radius.circular(9)), Paint()..color = dark ? Color.lerp(c, const Color(0xFF1A1230), .4)! : c);
    }
    canvas
      ..save()
      ..clipRRect(RRect.fromRectAndRadius(r, const Radius.circular(9)))
      ..drawRect(r, Paint()..color = paper)
      ..drawRect(Rect.fromLTWH(0, 0, size.width, 27), Paint()..color = const Color(0xFFC4301A))
      ..restore();
    for (final x in [size.width * .25, size.width * .75]) {
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, 0), width: 6, height: 14), const Radius.circular(3)), Paint()..color = const Color(0xFF4A415B));
    }
  }

  @override
  bool shouldRepaint(_LeafPainter old) => old.dark != dark;
}
