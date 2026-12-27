import '../../../core/core.dart';
import '../../shared/applicants/plant_look.dart';
import '../../shared/applicants/plant_picture.dart';
import '../../shared/applicants/words.dart';

/// One buff folder standing in the drawer. The next one leans against it, so
/// only its tab and the top of its front can be seen. It lifts under the
/// finger.
class DrawerFolder extends StatelessWidget {
  const DrawerFolder(
    this.a, {
    super.key,
    required this.place,
    required this.last,
    required this.onTap,
  });
  final Applicant a;

  /// Its number in the row. Tabs take turns from left to right.
  final int place;

  /// Nothing stands in front of it.
  final bool last;

  /// Called with the context of the folder, so its page can grow out of it.
  final void Function(BuildContext folder) onTap;

  /// How far a folder reaches down behind the next one.
  static const _behind = 26.0;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final now = context.watchNow();
    final buff = Paper.buff.of(context);
    final color = a.withdrawn ? Color.lerp(buff, h.ground, .55)! : buff;
    final ink = a.withdrawn && h.dark ? h.inkSoft : Hues.slipInk;
    final short = context.campus.admissions.programme(a.programmeId).short;
    final stuck = a.need != null && !a.withdrawn;
    return Press.builder(
      onTap: () => onTap(context),
      give: 1,
      builder: (context, pressed) => Transform.translate(
        offset: Offset(0, -9 * pressed),
        child: CustomPaint(
          painter: _FolderPainter(
            color,
            place: place % 3,
            below: last ? 0 : _behind,
            mark: Species.of(a.programmeId).color.withValues(alpha: a.withdrawn ? .35 : 1),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 10, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: _FolderPainter.tab,
                  child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.15,
                    child: LayoutBuilder(
                      builder: (context, box) {
                        final front = box.maxWidth + 26;
                        return Padding(
                          padding: EdgeInsets.only(
                            left: _FolderPainter.markAt(front, place % 3) + 11 - 16,
                            top: 5,
                          ),
                          child: Text(short, maxLines: 1, style: T.printed.size(13.5).tint(ink)),
                        );
                      },
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 9),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(a.name, style: T.heading.tint(ink)),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                if (stuck) ...[
                                  const Icon(
                                    Icons.push_pin_rounded,
                                    size: 15,
                                    color: Hues.stampRed,
                                  ),
                                  const SizedBox(width: 5),
                                ],
                                Expanded(
                                  child: Text(
                                    stuck ? a.need! : a.line(now),
                                    style: stuck
                                        ? T.body.weight(600).tint(Hues.stampRed)
                                        : T.body.tint(
                                            a.withdrawn && h.dark ? h.inkSoft : Hues.slipInkSoft,
                                          ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Opacity(opacity: a.withdrawn ? .4 : 1, child: PlantThumb(a, size: 50)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FolderPainter extends CustomPainter {
  _FolderPainter(this.color, {required this.place, required this.below, required this.mark});
  final Color color;
  final int place;
  final double below;
  final Color mark;

  static const tab = 25.0;
  static double tabWidth(double width) => width * .37;

  /// Where the strip on the tab begins, for a folder this wide.
  static double markAt(double width, int place) =>
      place * (width - tabWidth(width)) / 2 + (place == 0 ? 12 : 17);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height + below;
    final wide = tabWidth(w);
    final left = place * (w - wide) / 2, right = left + wide;
    final p = Path()..moveTo(0, h - 5);
    if (place == 0) {
      p
        ..lineTo(0, 6)
        ..quadraticBezierTo(0, 0, 6, 0);
    } else {
      p
        ..lineTo(0, tab + 5)
        ..quadraticBezierTo(0, tab, 5, tab)
        ..lineTo(left, tab)
        ..cubicTo(left + 9, tab, left + 7, 0, left + 16, 0);
    }
    if (place == 2) {
      p
        ..lineTo(w - 6, 0)
        ..quadraticBezierTo(w, 0, w, 6);
    } else {
      p
        ..lineTo(right - 16, 0)
        ..cubicTo(right - 7, 0, right - 9, tab, right, tab)
        ..lineTo(w - 5, tab)
        ..quadraticBezierTo(w, tab, w, tab + 5);
    }
    p
      ..lineTo(w, h - 5)
      ..quadraticBezierTo(w, h, w - 5, h)
      ..lineTo(5, h)
      ..quadraticBezierTo(0, h, 0, h - 5)
      ..close();
    canvas
      ..drawPath(p.shift(const Offset(0, -2)), Paint()..color = const Color(0x1F1C1030))
      ..drawPath(p, Paint()..color = color)
      ..drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = const Color(0x2E7A5320),
      )
      // The colour of the programme, as a strip on the tab.
      ..drawRRect(
        RRect.fromLTRBR(
          markAt(w, place),
          7,
          markAt(w, place) + 5,
          tab - 3,
          const Radius.circular(2.5),
        ),
        Paint()..color = mark,
      );
  }

  @override
  bool shouldRepaint(_FolderPainter old) =>
      old.color != color || old.place != place || old.below != below || old.mark != mark;
}
