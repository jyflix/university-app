import 'dart:math' as math;

import '../../../core/core.dart';

/// Who is away on which day of the coming week. Every trip is a strip of
/// canary paper from the hour it leaves to the hour it is due back; a dashed
/// one still waits for a stamp.
class AwayStrip extends StatelessWidget {
  const AwayStrip({super.key});

  static const _days = 7;
  static const _row = 46.0;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final now = context.watchNow();
    final from = dateOnly(now), to = dayPlus(from, _days);
    final trips = [
      for (final p in context.watch<OutpassStore>().all)
        if ((p.status == PassStatus.out ||
                p.status == PassStatus.approved ||
                p.status == PassStatus.consented) &&
            p.leaveAt.isBefore(to) &&
            (p.status == PassStatus.out || p.backBy.isAfter(from)))
          p,
    ]..sort((a, b) => a.leaveAt.compareTo(b.leaveAt));
    if (trips.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHead('Away this week'),
        const SizedBox(height: 4),
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.15,
          child: LayoutBuilder(
            builder: (context, box) {
              final day = box.maxWidth / _days;
              double x(DateTime t) =>
                  (t.difference(from).inMinutes / (24 * 60) * day).clamp(0, box.maxWidth);
              return SizedBox(
                height: 30 + trips.length * _row + 6,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    for (var d = 0; d < _days; d++) ...[
                      Positioned(
                        left: d * day,
                        width: day,
                        top: 0,
                        child: Text(
                          d == 0
                              ? 'Today'
                              : '${Fmt.weekdayShort(dayPlus(from, d))}${day < 48 ? '' : ' ${dayPlus(from, d).day}'}',
                          maxLines: 1,
                          softWrap: false,
                          style: T.tiny.tint(d == 0 ? h.ink : h.inkSoft),
                        ),
                      ),
                      if (d > 0)
                        Positioned(
                          left: d * day - 5,
                          top: 26,
                          bottom: 0,
                          child: Container(width: 1, color: h.line),
                        ),
                    ],
                    Positioned(
                      left: x(now) - 1,
                      top: 24,
                      bottom: 0,
                      child: Container(width: 2, color: h.bloomText),
                    ),
                    for (final (i, p) in trips.indexed)
                      _bar(context, p, now, x, 30 + i * _row, box.maxWidth),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _bar(
    BuildContext context,
    Outpass p,
    DateTime now,
    double Function(DateTime) x,
    double top,
    double width,
  ) {
    final who = context.campus.people.byId(p.studentId);
    final late = p.status == PassStatus.out && p.lateAt(now);
    final left = math.min(x(p.leaveAt), width - 30),
        right = math.max(x(late ? now : p.backBy), left + 22);
    final before = left > width * .56;
    // The name has a background of its own, so that no line between two days
    // runs through it.
    final label = Align(
      alignment: before ? Alignment.centerRight : Alignment.centerLeft,
      child: ColoredBox(
        color: context.hues.ground,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
          child: Text(
            '${who.first}, ${p.destination}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: T.small.weight(560).tint(late ? context.hues.warn : context.hues.ink),
          ),
        ),
      ),
    );
    return Positioned(
      left: 0,
      right: 0,
      top: top,
      height: _row,
      child: Press(
        onTap: () => context.openLink(AppLink(LinkKind.outpass, p.id)),
        label:
            '${who.name} to ${p.destination}, ${Fmt.dayTimeIn(p.leaveAt, now)} until ${sameDay(p.leaveAt, p.backBy) ? Fmt.time(p.backBy) : Fmt.dayTimeIn(p.backBy, now)}',
        give: .98,
        child: ExcludeSemantics(
          child: Row(
            children: [
              if (before) Expanded(child: label) else SizedBox(width: left),
              CustomPaint(
                size: Size(right - left, 28),
                painter: _StripPainter(
                  Paper.canary.of(context),
                  waits: p.status == PassStatus.consented,
                  late: late,
                  ink: context.hues.ink,
                ),
              ),
              if (before) SizedBox(width: math.max(0, width - right)) else Expanded(child: label),
            ],
          ),
        ),
      ),
    );
  }
}

class _StripPainter extends CustomPainter {
  const _StripPainter(this.paper, {required this.waits, required this.late, required this.ink});
  final Color paper;
  final bool waits;
  final bool late;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(3));
    if (waits) {
      canvas.drawRRect(r, Paint()..color = paper.withValues(alpha: .45));
      final line = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = ink.withValues(alpha: .7);
      for (final m in (Path()..addRRect(r.deflate(.75))).computeMetrics()) {
        for (var d = 0.0; d < m.length; d += 7) {
          canvas.drawPath(m.extractPath(d, d + 4), line);
        }
      }
      return;
    }
    canvas
      ..drawRRect(r.shift(const Offset(0, 1.5)), Paint()..color = const Color(0x33241C30))
      ..drawRRect(r, Paint()..color = paper);
    if (late) {
      canvas.drawRRect(
        RRect.fromLTRBAndCorners(
          size.width - 5,
          0,
          size.width,
          size.height,
          topRight: const Radius.circular(3),
          bottomRight: const Radius.circular(3),
        ),
        Paint()..color = Hues.stampRed,
      );
    }
  }

  @override
  bool shouldRepaint(_StripPainter old) =>
      old.paper != paper || old.waits != waits || old.late != late || old.ink != ink;
}
