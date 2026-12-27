import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../core/core.dart';
import 'date_stamp.dart';
import 'desk_job.dart';
import 'desk_motion.dart';
import 'desk_plan.dart';
import 'hall_case.dart';
import 'hall_painter.dart';

/// The book on the desk. Its cover is painted into a picture once and not on
/// every frame. Call [dispose] when the book is gone.
class DeskBook {
  DeskBook(this.book) {
    final r = ui.PictureRecorder();
    CoverPainter(book).paint(Canvas(r), cover);
    _cover = r.endRecording();
  }
  final Book book;
  late final ui.Picture _cover;

  /// The size the cover is painted at. It is drawn smaller, [wide] units
  /// across, so the title stays sharp.
  static const cover = Size(168, 240);
  static const wide = 62.0;
  static const _k = wide / 168;

  /// Lying on the desk around the origin, seen from above and in front. At
  /// [stand] 1 it is held up straight.
  void paint(Canvas canvas, LibraryLight light, {double stand = 0}) {
    final look = BookLook(book, light: light.on);
    final p = Paint();
    final flat = ui.lerpDouble(.64, 1, stand)!;
    final thick = (4 + book.thick * 8) * (1 - stand * .8);
    final top = Rect.fromCenter(
      center: Offset(0, -thick / 2),
      width: wide,
      height: 240 * _k * flat,
    );
    RRect round(Rect r) => RRect.fromRectAndCorners(
      r,
      topRight: const Radius.circular(2.4),
      bottomRight: const Radius.circular(2.4),
    );
    canvas
      ..drawRRect(round(top.translate(0, thick)), p..color = look.deep)
      ..drawRect(
        Rect.fromLTRB(top.left + 3, top.bottom - 3, top.right - 2, top.bottom + thick - 1.6),
        p..color = light.cream,
      );
    p.color = light.on(const Color(0xFFD9C4A2));
    for (var y = top.bottom + 1.4; y < top.bottom + thick - 2; y += 2.2) {
      canvas.drawRect(Rect.fromLTRB(top.left + 3, y, top.right - 2, y + .7), p);
    }
    canvas
      ..drawRect(
        Rect.fromLTRB(top.left, top.bottom - 4, top.left + 3.4, top.bottom + thick),
        p..color = look.deep,
      )
      ..save()
      ..translate(top.left, top.top)
      ..scale(_k, _k * flat)
      ..drawPicture(_cover);
    canvas.restore();
    if (light.lamps > 0) {
      canvas.drawRRect(
        round(top),
        p..color = const Color(0xFF1E1526).withValues(alpha: .14 * light.lamps),
      );
    }
  }

  void dispose() => _cover.dispose();
}

/// What the hand moves: the book, the mint slip and the date stamp.
class PropsPainter extends CustomPainter {
  PropsPainter({
    required this.plan,
    required this.light,
    required this.motion,
    required this.job,
    required this.book,
    required this.stamp,
    required this.shelf,
    required this.time,
    required this.hint,
  }) : super(repaint: Listenable.merge([motion, if (hint) time]));
  final DeskPlan plan;
  final LibraryLight light;
  final DeskMotion motion;
  final DeskJob? job;
  final DeskBook? book;
  final DateStampArt stamp;
  final HallCase shelf;
  final ValueNotifier<double> time;

  /// Whether to show what can be moved, for somebody who has not done it yet.
  final bool hint;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..translate(0, plan.top)
      ..scale(plan.u);
    final m = motion;
    final lending = job is LendJob;
    if (lending && book != null) _slip(canvas);
    if (book case final b? when m.handed < 1) lending ? _lent(canvas, b) : _returned(canvas, b);
    if (m.ring > 0) _ringing(canvas);
    _stamp(canvas);
    if ((m.shelved, job) case (final double t, BackJob(book: final back?))) {
      _shelve(canvas, back, t);
    }
  }

  /// A nudge every few seconds, 0 to 1, to show that something can be moved.
  double get _nudge {
    if (!hint) return 0;
    final t = time.value % 3.2;
    return t < 1.1 ? math.sin(t / 1.1 * math.pi * 2).abs() * (1 - t / 1.4) : 0;
  }

  /// The colour of paper right under the desk lamp, which stays bright at
  /// night.
  Color _lit(Color c) => Color.lerp(c, light.on(c), .45)!;

  void _slip(Canvas canvas) {
    final m = motion;
    final into = Curves.easeInOutCubic.transform((m.handed / .42).clamp(0, 1));
    if (into >= 1) return;
    final land = Curves.easeOutBack.transform(((m.laid - .25) / .75).clamp(0, 1));
    final at = Offset.lerp(plan.slip, plan.book, into)! + Offset(70 * (1 - land), 0);
    final hop = math.sin(m.jolt * math.pi) * 7;
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(1, .72)
      ..rotate(.045 + hop * .006);
    const paper = Rect.fromLTWH(-46, -45, 92, 90);
    final p = Paint();
    canvas
      ..drawRect(
        paper.translate(1.6 + hop * .3, 3.4 + hop),
        p..color = const Color(0xFF1A0E14).withValues(alpha: .34),
      )
      ..translate(0, -hop)
      ..drawRRect(
        RRect.fromRectAndRadius(paper, const Radius.circular(2)),
        p..color = _lit(Paper.mint.day),
      );
    p.color = _lit(const Color(0xFF7DBF9C));
    for (var y = -24.0; y < 40; y += 17) {
      canvas.drawRect(Rect.fromLTWH(-39, y, 78, 1.1), p);
    }
    _text(
      canvas,
      'Date due',
      T.style(12.5, 720, width: 92, height: 1).tint(const Color(0xFF2F5E49)),
      const Offset(-39, -39),
    );
    if (m.inked && job != null) {
      canvas
        ..translate(0, 8)
        ..rotate(-.06);
      paintInkDate(canvas, dayPlus(stamp.from, LibraryStore.loanDays), 23);
    } else {
      canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTRB(-37, -12, 37, 28), const Radius.circular(4)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = _lit(const Color(0xFF6FB08E)),
      );
    }
    canvas.restore();
  }

  void _lent(Canvas canvas, DeskBook b) {
    final m = motion;
    final up = Curves.easeInOutCubic.transform(((m.handed - .42) / .58).clamp(0, 1));
    final land = Curves.easeOutBack.transform((m.laid / .8).clamp(0, 1));
    final at =
        Offset.lerp(plan.book, plan.book + const Offset(60, -96), up)! -
        Offset(0, math.sin(up * math.pi) * 16 + 60 * (1 - land));
    if (up < .3) {
      canvas.drawOval(
        Rect.fromCenter(center: plan.book + const Offset(4, 25), width: 70, height: 16),
        Paint()..color = const Color(0xFF1A0E14).withValues(alpha: .32 * land.clamp(0, 1)),
      );
    }
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(-.05 * (1 - up))
      ..scale(ui.lerpDouble(1, .62, up)!);
    b.paint(canvas, light, stand: up);
    canvas.restore();
  }

  void _returned(Canvas canvas, DeskBook b) {
    final m = motion;
    final land = Curves.easeOutBack.transform((m.laid / .8).clamp(0, 1));
    final at = plan.book + Offset(-m.push - 9 * _nudge, 6 - 60 * (1 - land));
    canvas
      ..save()
      ..clipRect(Rect.fromLTRB(DeskPlan.slit + .5, 0, plan.w, DeskPlan.tall))
      ..drawOval(
        Rect.fromCenter(center: at + const Offset(4, 25), width: 70, height: 16),
        Paint()..color = const Color(0xFF1A0E14).withValues(alpha: .32),
      )
      ..translate(at.dx, at.dy)
      ..rotate(-.05 * (1 - (m.push / 30).clamp(0, 1)));
    b.paint(canvas, light);
    canvas.restore();
  }

  void _stamp(Canvas canvas) {
    final m = motion;
    final lift = m.lift + (job is LendJob ? 11 * _nudge : 0);
    paintLiftShadow(canvas, m.stamp, 74, lift);
    canvas
      ..save()
      ..translate(m.stamp.dx, m.stamp.dy - lift)
      ..rotate(-.05 * (lift / 26).clamp(0, 1));
    stamp.paint(canvas, light, days: m.days, press: m.press);
    canvas.restore();
  }

  void _ringing(Canvas canvas) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFFFF4E2).withValues(alpha: motion.ring);
    for (final a in const [-.9, -.3, .3, .9]) {
      final way = Offset(math.sin(a), -math.cos(a));
      final from = plan.bell + const Offset(0, 6) + way * (22 + 8 * (1 - motion.ring));
      canvas.drawLine(from, from + way * 6, p);
    }
  }

  /// The returned book sliding into its own gap, with [t] from 0 to 1.
  void _shelve(Canvas canvas, Book back, double t) {
    final box = shelf.home(back.id)?.box;
    if (box == null || t >= 1) return;
    final in_ = Moves.calm.transform(t);
    canvas.drawRect(
      Rect.fromLTRB(box.left, box.bottom - DeskPlan.row, box.right, box.bottom),
      Paint()..color = const Color(0xFF12070C),
    );
    if (t <= 0) return;
    canvas
      ..save()
      ..translate(box.center.dx, box.bottom + 16 * (1 - in_))
      ..scale(1 + .8 * (1 - in_));
    paintSpine(
      canvas,
      back,
      Rect.fromLTWH(-box.width / 2, -box.height, box.width, box.height),
      light,
    );
    canvas.restore();
  }

  static void _text(Canvas canvas, String s, TextStyle style, Offset at) {
    TextPainter(
        text: TextSpan(text: s, style: style),
        textDirection: TextDirection.ltr,
      )
      ..layout()
      ..paint(canvas, at)
      ..dispose();
  }

  @override
  bool shouldRepaint(PropsPainter old) =>
      old.plan != plan ||
      old.light != light ||
      old.job != job ||
      old.book != book ||
      old.shelf != shelf ||
      old.hint != hint ||
      old.stamp != stamp;
}

/// A date in violet office ink around the origin, [size] high.
void paintInkDate(Canvas canvas, DateTime date, double size) {
  final ink = Hues.stampInk.withValues(alpha: .92);
  final words = TextPainter(
    text: TextSpan(
      text: Fmt.dayMonth(date).toUpperCase(),
      style: T.style(size, 780, width: 82, height: 1, track: .4, tabular: true).tint(ink),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  final box = Rect.fromCenter(
    center: Offset.zero,
    width: words.width + size * .8,
    height: size * 1.6,
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(box, Radius.circular(size * .2)),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size * .1
      ..color = ink,
  );
  words
    ..paint(canvas, Offset(-words.width / 2, -words.height / 2 + size * .04))
    ..dispose();
}

/// A book in somebody's hand, in the units of a [SceneFigure].
void paintCarried(Canvas canvas, Book book) {
  canvas
    ..save()
    ..translate(-8, -34);
  CoverPainter(book).paint(canvas, const Size(31, 44));
  canvas.restore();
}
