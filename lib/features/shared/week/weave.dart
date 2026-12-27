import 'dart:math' as math;

import '../../../core/core.dart';

/// The classes of a week, Monday to Saturday, as cloth on a loom. Every day is
/// a column and every class a band across it. Time runs down, and a red thread
/// marks the present moment.
class Weave extends StatefulWidget {
  const Weave({
    super.key,
    required this.monday,
    required this.days,
    required this.now,
    required this.words,
    required this.onTap,
  });
  final DateTime monday;
  final List<List<ClassSession>> days;
  final DateTime now;

  /// The upper and the lower line of text on a band.
  final (String, String) Function(ClassSession c) words;
  final ValueChanged<ClassSession> onTap;

  @override
  State<Weave> createState() => _WeaveState();
}

class _WeaveState extends State<Weave> with SingleTickerProviderStateMixin, InView {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1250));

  /// The bands of the week that was shown before, while they are pulled out.
  List<(int, ClassSession)> _old = const [];

  static const _from = 9 * 60 - 18, _to = 16 * 60 + 10, _perMinute = 1.26;
  static const _rail = 36.0, _head = 50.0, _gap = 5.0;

  static double _y(num minutes) => _head + (minutes - _from) * _perMinute;

  static List<(int, ClassSession)> _bands(List<List<ClassSession>> days) => [
    for (final (d, day) in days.indexed)
      for (final c in day) (d, c),
  ];

  @override
  void arrived() => context.calm ? _c.value = 1 : _c.forward();

  @override
  void didUpdateWidget(Weave old) {
    super.didUpdateWidget(old);
    if (old.monday == widget.monday) return;
    _old = _bands(old.days);
    context.calm ? _c.value = 1 : _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final now = widget.now;
    final today = now.weekday - 1;
    final minute = now.hour * 60 + now.minute;
    final here = today < 6 && DateTime(now.year, now.month, now.day - today) == widget.monday;
    final showNow = here && minute > _from && minute < _to;
    final line = _y(minute.clamp(_from, _to)), fade = context.motion(Moves.brisk);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.1,
      child: LayoutBuilder(
        builder: (context, box) {
          final slot = (box.maxWidth - _rail + _gap) / 6;
          final all = _bands(widget.days);
          Widget band(int d, ClassSession c, _Shuttle Function() clip, {required bool gone}) =>
              Positioned(
                left: _rail + slot * d,
                width: slot - _gap,
                top: _y(c.slot.start),
                height: c.minutes * _perMinute,
                child: AnimatedBuilder(
                  animation: _c,
                  builder: (context, child) => gone && _c.isCompleted
                      ? const SizedBox()
                      : ClipRect(clipper: clip(), child: child),
                  child: gone
                      ? ExcludeSemantics(
                          child: IgnorePointer(child: _Band(c, now, words: widget.words(c))),
                        )
                      : _Band(c, now, words: widget.words(c), onTap: () => widget.onTap(c)),
                ),
              );
          return SizedBox(
            height: _y(_to) + 16,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: AnimatedSwitcher(
                    duration: fade,
                    child: RepaintBoundary(
                      key: ValueKey(here ? today : -1),
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: _LoomPainter(
                          slot,
                          h.dark ? const Color(0xFF6A6078) : const Color(0xFFBDB3C9),
                          h.line,
                          here ? today : -1,
                          h.bloomText,
                        ),
                      ),
                    ),
                  ),
                ),
                for (var t = 9; t <= 16; t++)
                  Positioned(
                    left: 0,
                    top: _y(t * 60) - 9,
                    width: _rail - 6,
                    child: Text(
                      '${t > 12 ? t - 12 : t}',
                      style: T.figureSmall.weight(560).tint(h.inkSoft),
                    ),
                  ),
                for (var d = 0; d < 6; d++)
                  Positioned(
                    left: _rail + slot * d,
                    width: slot - _gap,
                    top: 0,
                    child: Column(
                      children: [
                        Text(
                          Fmt.weekdayShort(
                            DateTime(
                              widget.monday.year,
                              widget.monday.month,
                              widget.monday.day + d,
                            ),
                          ),
                          style: T.tiny
                              .weight(here && d == today ? 740 : 540)
                              .tint(here && d == today ? h.bloomText : h.inkSoft),
                        ),
                        RollingNumber(
                          DateTime(
                            widget.monday.year,
                            widget.monday.month,
                            widget.monday.day + d,
                          ).day,
                          style: T.figure.size(19).tint(here && d == today ? h.bloomText : h.ink),
                          duration: Moves.brisk,
                        ),
                      ],
                    ),
                  ),
                // Behind the bands, so it never crosses out a name.
                AnimatedPositioned(
                  duration: context.motion(Moves.settle),
                  left: 0,
                  right: 0,
                  top: line - 1,
                  height: 2,
                  child: AnimatedOpacity(
                    duration: fade,
                    opacity: showNow ? 1 : 0,
                    child: ColoredBox(color: h.bad.withValues(alpha: .6)),
                  ),
                ),
                // The old bands leave to the one side while the new ones follow
                // from the other.
                for (final (i, (d, c)) in _old.indexed)
                  band(
                    d,
                    c,
                    () => _Shuttle(
                      1 - Curves.easeIn.transform((_c.value / .3).clamp(0, 1)),
                      i.isEven,
                    ),
                    gone: true,
                  ),
                for (final (i, (d, c)) in all.indexed)
                  band(
                    d,
                    c,
                    () => _Shuttle(
                      Moves.ease.transform(((_c.value * 1.8) - i / all.length * .8).clamp(0, 1)),
                      i.isOdd,
                    ),
                    gone: false,
                  ),
                AnimatedPositioned(
                  duration: context.motion(Moves.settle),
                  left: _rail + slot * today.clamp(0, 5) - 7,
                  width: slot - _gap + 14,
                  top: line - 7,
                  height: 14,
                  child: IgnorePointer(
                    child: AnimatedOpacity(
                      duration: fade,
                      opacity: showNow ? 1 : 0,
                      child: CustomPaint(painter: _NowPainter(h.bad, h.ground)),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Draws a band in from one side, the way a shuttle carries it.
class _Shuttle extends CustomClipper<Rect> {
  const _Shuttle(this.t, this.fromRight);
  final double t;
  final bool fromRight;

  @override
  Rect getClip(Size size) {
    final w = (size.width + 12) * t;
    return fromRight
        ? Rect.fromLTWH(size.width + 6 - w, -4, w, size.height + 8)
        : Rect.fromLTWH(-6, -4, w, size.height + 8);
  }

  @override
  bool shouldReclip(_Shuttle old) => old.t != t;
}

class _Band extends StatelessWidget {
  const _Band(this.c, this.now, {required this.words, this.onTap});
  final ClassSession c;
  final DateTime now;
  final (String, String) words;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final over = c.end.isBefore(now);
    final color = Color.lerp(h.tone(c.course.tone), h.ground, over ? .46 : 0)!;
    final ink = c.cancelled ? h.inkSoft : (over && h.dark ? h.ink : Hues.on(color));
    final changed = c.substituted || c.change?.room != null;
    return Press(
      onTap: onTap,
      give: .94,
      label:
          '${c.course.name}, ${c.slot.section}, ${Fmt.weekday(c.start)} ${Fmt.time(c.start)}, ${c.cancelled ? 'cancelled' : c.room}',
      child: ExcludeSemantics(
        child: CustomPaint(
          painter: _BandPainter(
            color,
            h.dark ? const Color(0xFFCFC5DE) : const Color(0xFFFFFFFF),
            cancelled: c.cancelled,
            line: h.inkFaint,
          ),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (changed && !c.cancelled)
                      Icon(Icons.edit_calendar_rounded, size: 14, color: ink),
                    Text(words.$1, style: T.tiny.size(13).weight(700).width(86).tint(ink)),
                    Text(
                      c.cancelled ? 'off' : words.$2,
                      style: T.tiny.weight(560).width(86).tint(ink),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The band: weft in the course colour, with warp threads passing over it in
/// every second place along both edges.
class _BandPainter extends CustomPainter {
  _BandPainter(this.color, this.warp, {required this.cancelled, required this.line});
  final Color color;
  final Color warp;
  final bool cancelled;
  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    if (cancelled) {
      // The band of a cancelled class is pulled out: only loose ends are left.
      final loose = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..color = line.withValues(alpha: .8);
      for (final y in [3.0, h - 3]) {
        final p = Path()..moveTo(0, y);
        for (var x = 0.0; x <= w; x += 2) {
          p.lineTo(x, y + math.sin(x * .5) * 2);
        }
        canvas.drawPath(p, loose);
      }
      return;
    }
    final deep = Color.lerp(color, const Color(0xFF1C1030), .2)!;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(3)),
      Paint()..color = color,
    );
    // Rows of weft.
    final row = Paint()
      ..strokeWidth = 1
      ..color = deep.withValues(alpha: .3);
    for (var y = 5.0; y < h - 2; y += 5) {
      canvas.drawLine(Offset(0, y), Offset(w, y), row);
    }
    const n = 7;
    final step = w / n;
    final over = Paint()..color = warp.withValues(alpha: .62);
    for (var r = 0; r < 2; r++) {
      for (var i = 0; i < n; i++) {
        if ((i + r).isOdd) continue;
        final x = step * (i + .5) - 1.2;
        canvas
          ..drawRect(Rect.fromLTWH(x, r * 5.0, 2.4, 5), over)
          ..drawRect(Rect.fromLTWH(x, h - 5 - r * 5.0, 2.4, 5), over);
      }
    }
    // Where the weft turns around at the edge.
    final loop = Paint()..color = deep;
    for (var y = 5.0; y < h - 4; y += 10) {
      canvas
        ..drawCircle(Offset(0, y + 2.5), 1.7, loop)
        ..drawCircle(Offset(w, y + 7.5), 1.7, loop);
    }
  }

  @override
  bool shouldRepaint(_BandPainter old) =>
      old.color != color || old.cancelled != cancelled || old.warp != warp;
}

/// The bare warp behind everything, knotted at the bottom.
class _LoomPainter extends CustomPainter {
  _LoomPainter(this.slot, this.thread, this.line, this.today, this.accent);
  final double slot;
  final Color thread;
  final Color line;
  final int today;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    const rail = _WeaveState._rail, head = _WeaveState._head, gap = _WeaveState._gap;
    final hour = Paint()
      ..strokeWidth = 1
      ..color = line;
    for (var t = 9; t <= 16; t++) {
      final y = _WeaveState._y(t * 60);
      canvas.drawLine(Offset(rail, y), Offset(size.width, y), hour);
    }
    final w = slot - gap;
    final foot = size.height - 16;
    for (var d = 0; d < 6; d++) {
      final p = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..strokeCap = StrokeCap.round
        ..color = d == today ? accent.withValues(alpha: .75) : thread.withValues(alpha: .7);
      final left = rail + slot * d;
      for (var i = 0; i < 7; i++) {
        final x = left + w * (i + .5) / 7;
        canvas.drawLine(Offset(x, head - 2), Offset(x, foot), p);
        // Tassels: neighbours tied together.
        final knot = left + w * ((i ~/ 2) * 2 + 1).clamp(0, 6.5) / 7;
        canvas.drawPath(
          Path()
            ..moveTo(x, foot)
            ..quadraticBezierTo(knot, foot + 4, knot + (i.isEven ? -2 : 2), foot + 14),
          p,
        );
      }
      canvas.drawLine(
        Offset(left, head - 3),
        Offset(left + w, head - 3),
        Paint()
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round
          ..color = p.color,
      );
    }
  }

  @override
  bool shouldRepaint(_LoomPainter old) =>
      old.slot != slot || old.thread != thread || old.today != today || old.accent != accent;
}

/// Two pins that hold the thread of now against today's column.
class _NowPainter extends CustomPainter {
  _NowPainter(this.color, this.halo);
  final Color color;
  final Color halo;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    for (final (x, s) in [(7.0, 1.0), (size.width - 7, -1.0)]) {
      Path pin(double r) => Path()
        ..addPolygon([
          Offset(x + s * (r - 1), y),
          Offset(x - s * r * .8, y - r),
          Offset(x - s * r * .8, y + r),
        ], true);
      canvas
        ..drawPath(pin(9), Paint()..color = halo)
        ..drawPath(pin(6.5), Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_NowPainter old) => old.color != color || old.halo != halo;
}
