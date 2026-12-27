import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../core/core.dart';
import '../hall/face_sheet.dart';
import '../hall/hall_motion.dart';
import '../hall/hall_palette.dart';

/// The class behind benches drawn in chalk. Whoever answers gets their colour
/// and hops, as on the register.
class WhoAnswered extends StatefulWidget {
  const WhoAnswered(this.people, {super.key, required this.done, this.pitch = 27});
  final List<Person> people;

  /// The ids of those who have answered.
  final Set<String> done;

  /// The least width for one person, in pixels.
  final double pitch;

  @override
  State<WhoAnswered> createState() => _WhoAnsweredState();
}

class _WhoAnsweredState extends State<WhoAnswered> with SingleTickerProviderStateMixin {
  late final _motion = HallMotion(this);
  FaceSheet? _sheet;
  bool _begun = false;

  void _aim() {
    _motion.aim(
      widget.people,
      (i) => switch (widget.done.contains(widget.people[i].id)) {
        true => const Seat(mark: Mark.present),
        _ => const Seat(lit: false),
      },
      calm: context.calm || !_begun,
      across: (i) => i / widget.people.length,
    );
    _begun = true;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sheet?.dispose();
    _sheet = FaceSheet(
      widget.people,
      (widget.pitch * 1.4 * MediaQuery.devicePixelRatioOf(context)).round(),
      grey: HallPalette.of(context).board,
    );
    _aim();
  }

  @override
  void didUpdateWidget(WhoAnswered old) {
    super.didUpdateWidget(old);
    _aim();
  }

  @override
  void dispose() {
    _motion.dispose();
    _sheet?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final across = math.max(1, (box.maxWidth / widget.pitch).floor());
      final rows = (widget.people.length / across).ceil();
      return RepaintBoundary(
        child: CustomPaint(
          size: Size(box.maxWidth, rows * widget.pitch * 1.22 + 8),
          painter: _BenchesPainter(_motion, _sheet!, across, rows),
        ),
      );
    },
  );
}

class _BenchesPainter extends CustomPainter {
  _BenchesPainter(this.motion, this.sheet, this.across, this.rows) : super(repaint: motion);
  final HallMotion motion;
  final FaceSheet sheet;
  final int across;
  final int rows;

  @override
  void paint(Canvas canvas, Size size) {
    final row = (size.height - 8) / rows;
    final pitch = size.width / across;
    final face = math.min(pitch * 1.3, row * 1.12);
    final image = Paint()..filterQuality = FilterQuality.medium;
    final chalk = Paint()
      ..color = HallPalette.chalk.withValues(alpha: .8)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (var r = 0; r < rows; r++) {
      final y = row * (r + 1) + 4;
      for (var i = r * across; i < math.min((r + 1) * across, motion.sitters.length); i++) {
        final who = motion.sitters[i];
        final up = who.hop * face * .2;
        final at = Rect.fromLTWH(
          pitch * (i % across + .5) - face / 2,
          y - face * .94 - up,
          face,
          face * .94,
        );
        void draw(ui.Image faces, double alpha) {
          final from = sheet.cellOf(i);
          image.color = Color.fromRGBO(255, 255, 255, alpha);
          canvas.drawImageRect(faces, from, at, image);
          if (up > .5) {
            canvas.drawImageRect(
              faces,
              Rect.fromLTRB(from.left, from.bottom - 4, from.right, from.bottom - 2),
              Rect.fromLTRB(at.left, at.bottom - 1, at.right, y),
              image,
            );
          }
        }

        if (who.lit < 1) draw(sheet.pencil, 1);
        if (who.lit > 0) draw(sheet.colour, who.lit);
      }
      final last = math.min(across, motion.sitters.length - r * across);
      canvas.drawLine(Offset(1, y), Offset(last * pitch - 1, y + (r.isEven ? .8 : -.6)), chalk);
    }
  }

  @override
  bool shouldRepaint(_BenchesPainter old) =>
      old.sheet != sheet || old.across != across || old.rows != rows;
}
