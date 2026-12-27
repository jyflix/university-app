import '../../../core/core.dart';

/// Paints one of the five papers of an application. Each looks like what it is,
/// and the score and the faces on them are the applicant's own.
class PaperArt extends CustomPainter {
  const PaperArt(this.kind, this.a);

  /// Place in [AdmissionStore.paperNames].
  final int kind;
  final Applicant a;

  static const size = Size(78, 108);

  static const _tones = [
    Color(0xFFFFFFFF),
    Color(0xFFCFE4FB),
    Color(0xFFE2D8FA),
    Color(0xFFFFF0C9),
    Color(0xFFFFFFFF),
  ];
  static const _ink = Color(0xFF6E6480);

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint();
    final sheet = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(3));
    canvas
      ..drawRRect(sheet.shift(const Offset(0, 1.6)), fill..color = const Color(0x332A1038))
      ..drawRRect(sheet, fill..color = _tones[kind]);
    void bar(double x, double y, double w, [Color c = _ink, double h = 3]) => canvas.drawRRect(
      RRect.fromLTRBR(x, y, x + w, y + h, const Radius.circular(1.5)),
      fill..color = c,
    );
    void face(Rect box, Color back) {
      canvas
        ..save()
        ..clipRRect(RRect.fromRectAndRadius(box, const Radius.circular(2)))
        ..drawRect(box, fill..color = back)
        ..translate(box.left, box.top)
        ..scale(box.width / 100);
      paintFace(canvas, a.face, fine: false);
      canvas.restore();
    }

    switch (kind) {
      case 0:
        bar(9, 10, 40, const Color(0xFF2F6B57), 5);
        bar(9, 19, 26);
        for (var i = 0; i < 6; i++) {
          bar(9, 31 + i * 9.0, 30 - (i * 7 % 11).toDouble(), const Color(0xFFB7AFC4));
          bar(56, 31 + i * 9.0, 13, const Color(0xFF2F6B57));
        }
      case 1:
        bar(9, 10, 34, const Color(0xFF2448C8), 5);
        canvas.drawCircle(const Offset(39, 46), 21, fill..color = const Color(0xFFFFFFFF));
        final score = TextPainter(
          text: TextSpan(
            text: '${a.score}',
            style: T.figure.size(24).tint(const Color(0xFF2448C8)),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        score.paint(canvas, Offset(39 - score.width / 2, 46 - score.height / 2));
        score.dispose();
      case 2:
        canvas.drawRect(Rect.fromLTRB(0, 0, size.width, 9), fill..color = const Color(0xFF6D55D8));
        face(const Rect.fromLTWH(9, 17, 32, 38), const Color(0xFFFFFFFF));
        bar(46, 20, 23);
        bar(46, 28, 17);
        bar(46, 36, 21);
        bar(9, 62, 58, const Color(0xFFA596DA), 5);
      case 3:
        canvas.drawRect(
          Rect.fromLTRB(5, 5, size.width - 5, size.height - 5),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..color = const Color(0xFFC6841B),
        );
        bar(17, 13, 44, const Color(0xFF8F560F), 5);
        bar(13, 25, 52, const Color(0xFFCDB585));
        bar(13, 33, 46, const Color(0xFFCDB585));
        bar(13, 41, 50, const Color(0xFFCDB585));
        canvas
          ..drawCircle(const Offset(54, 60), 10, fill..color = const Color(0xFFDB3515))
          ..drawCircle(const Offset(54, 60), 6, fill..color = const Color(0xFFB3261A));
      default:
        for (final (i, back) in const [
          Color(0xFFBFE3F5),
          Color(0xFFBFE3F5),
          Color(0xFFBFE3F5),
          Color(0xFFBFE3F5),
        ].indexed) {
          face(Rect.fromLTWH(7 + (i % 2) * 34, 8 + (i ~/ 2) * 36, 30, 32), back);
        }
    }
  }

  @override
  bool shouldRepaint(PaperArt old) => old.kind != kind || old.a != a;
}

/// Where a paper will go: a dashed outline in the folder.
class MissingPaper extends CustomPainter {
  const MissingPaper();

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..color = const Color(0x8A5A3A14);
    final edge = Path()
      ..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(3)));
    canvas.drawPath(edge, Paint()..color = const Color(0x1F5A3A14));
    for (final m in edge.computeMetrics()) {
      for (var at = 0.0; at < m.length; at += 9) {
        canvas.drawPath(m.extractPath(at, at + 4.5), line);
      }
    }
  }

  @override
  bool shouldRepaint(MissingPaper old) => false;
}
