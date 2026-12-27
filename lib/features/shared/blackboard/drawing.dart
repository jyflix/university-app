import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import '../../../core/core.dart';

/// Colours of a green board in its wooden frame.
class BoardLook {
  const BoardLook._(this.slate, this.wood, this.woodLight, this.woodDark);
  factory BoardLook.of(BuildContext context) => context.hues.dark ? _night : _day;
  final Color slate;
  final Color wood;
  final Color woodLight;
  final Color woodDark;

  static const _day = BoardLook._(
    Color(0xFF2C5A4A),
    Color(0xFFD9975B),
    Color(0xFFF6C88F),
    Color(0xFFB87446),
  );
  static const _night = BoardLook._(
    Color(0xFF1D4038),
    Color(0xFF8F5D4C),
    Color(0xFFBC8968),
    Color(0xFF6A4338),
  );
}

/// The marks of a blackboard, laid out so that they can be painted finished or
/// only as far as the chalk has come.
class Drawing {
  Drawing(List<BoardMark> marks) : _pieces = [for (final m in marks) _Piece.of(m)];
  final List<_Piece> _pieces;

  /// How far the chalk travels from the first mark to the last, in board units.
  /// Lifting it between two marks counts as well.
  late final double length = _pieces.fold(0.0, (sum, p) => sum + p.length + _lift);
  static const _lift = 80.0;

  /// How long it takes to draw itself.
  Duration get time => Duration(milliseconds: (length / 2.1).clamp(1500, 5200).round());

  /// Paints what is there after the chalk has gone [way], on a canvas in board
  /// units, and the chalk itself while there is more to come.
  void paint(Canvas canvas, [double way = double.infinity]) {
    var left = way;
    for (final p in _pieces) {
      if (left <= 0) return;
      p.paint(canvas, left / p.length);
      if (left < p.length) {
        return paintChalk(canvas, p.tip(left / p.length), p.mark.chalk, dust: left);
      }
      left -= p.length + _lift;
    }
  }
}

/// A stick of chalk held to the board, with a little dust falling from it.
void paintChalk(Canvas canvas, Offset tip, ChalkColor chalk, {double dust = 0}) {
  final p = Paint();
  for (var i = 0; i < 4; i++) {
    final fall = (dust / 130 + i * .25) % 1;
    canvas.drawCircle(
      tip + Offset((i * 13 % 26) - 13, 16 + fall * 74),
      3.4,
      p..color = chalk.ink.withValues(alpha: .5 * (1 - fall)),
    );
  }
  canvas
    ..save()
    ..translate(tip.dx, tip.dy)
    ..rotate(.62)
    ..drawRRect(
      RRect.fromLTRBR(-5, -112, 23, 8, const Radius.circular(10)),
      p..color = const Color(0x33000000),
    )
    ..drawRRect(RRect.fromLTRBR(-13, -116, 13, 2, const Radius.circular(9)), p..color = chalk.ink)
    ..drawRRect(
      RRect.fromLTRBR(4, -112, 13, -2, const Radius.circular(5)),
      p..color = const Color(0x1F000000),
    )
    ..restore();
}

/// One mark, laid out once and kept as long as the mark itself.
class _Piece {
  _Piece._(this.mark) {
    switch (mark) {
      case BoardLine(:final points):
        path = smooth(points);
        metrics = path!.computeMetrics().toList();
        length = math.max(12, metrics.fold(0.0, (sum, m) => sum + m.length));
      case BoardWord(:final text, :final size, :final chalk):
        this.text = TextPainter(
          text: TextSpan(
            text: text,
            style: T.style(size.toDouble(), 600, width: 96, height: 1).tint(chalk.ink),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        length = this.text!.width * 1.25;
    }
  }

  static final _kept = Expando<_Piece>();
  static _Piece of(BoardMark mark) => _kept[mark] ??= _Piece._(mark);

  final BoardMark mark;
  Path? path;
  List<PathMetric> metrics = const [];
  TextPainter? text;
  late final double length;

  Offset get _corner => switch (mark) {
    BoardWord(:final x, :final y) => Offset(x - text!.width / 2, y - text!.height / 2),
    _ => Offset.zero,
  };

  void paint(Canvas canvas, double share) {
    if (text case final text?) {
      if (share >= 1) return text.paint(canvas, _corner);
      canvas
        ..save()
        ..clipRect(
          Rect.fromLTWH(
            _corner.dx - 6,
            _corner.dy - 10,
            (text.width + 12) * share,
            text.height + 20,
          ),
        );
      text.paint(canvas, _corner);
      canvas.restore();
      return;
    }
    if (metrics.isEmpty) {
      final BoardLine(:points, :chalk) = mark as BoardLine;
      canvas.drawCircle(Offset(points[0] + .0, points[1] + .0), 7, Paint()..color = chalk.ink);
      return;
    }
    var part = path!;
    if (share < 1) {
      part = Path();
      var left = length * share;
      for (final m in metrics) {
        if (left <= 0) break;
        part.addPath(m.extractPath(0, math.min(left, m.length)), Offset.zero);
        left -= m.length;
      }
    }
    paintStroke(canvas, part, mark.chalk);
  }

  /// Where the chalk is when [share] of the mark is drawn, from 0 to 1.
  Offset tip(double share) {
    if (text case final text?) {
      return _corner +
          Offset(
            text.width * share,
            text.height * (.62 - .3 * math.sin(share * length / 16).abs()),
          );
    }
    if (metrics.isEmpty) {
      return Offset((mark as BoardLine).points[0] + .0, (mark as BoardLine).points[1] + .0);
    }
    var left = length * share;
    for (final m in metrics) {
      if (left <= m.length) return m.getTangentForOffset(left)!.position;
      left -= m.length;
    }
    return metrics.last.getTangentForOffset(metrics.last.length)!.position;
  }
}

/// The space a word takes up on the board, with a margin so that a finger can
/// hit it.
Rect roomOf(BoardWord word) => Rect.fromCenter(
  center: Offset(word.x + .0, word.y + .0),
  width: _Piece.of(word).text!.width + 36,
  height: word.size + 34,
);

/// A line along [points], which hold x and y in turn. Gentle turns become
/// curves.
Path smooth(List<int> points) {
  final path = Path();
  if (points.length < 4) return path;
  Offset at(int i) => Offset(points[i * 2] + .0, points[i * 2 + 1] + .0);
  final n = points.length ~/ 2;
  path.moveTo(at(0).dx, at(0).dy);
  for (var i = 1; i < n - 1; i++) {
    final a = at(i - 1), b = at(i), c = at(i + 1);
    final into = b - a, out = c - b;
    // A corner stays a corner.
    final turn = into.distance == 0 || out.distance == 0
        ? 1.0
        : (into.dx * out.dx + into.dy * out.dy) / into.distance / out.distance;
    if (turn < .5) {
      path.lineTo(b.dx, b.dy);
      continue;
    }
    final mid = (b + c) / 2;
    path.quadraticBezierTo(b.dx, b.dy, mid.dx, mid.dy);
  }
  final end = at(n - 1);
  path.lineTo(end.dx, end.dy);
  return path;
}

/// Draws [path] in chalk: a soft edge of dust and the line itself.
void paintStroke(Canvas canvas, Path path, ChalkColor chalk) {
  final p = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  canvas
    ..drawPath(
      path,
      p
        ..strokeWidth = 17
        ..color = chalk.ink.withValues(alpha: .13),
    )
    ..drawPath(
      path,
      p
        ..strokeWidth = 9
        ..color = chalk.ink,
    );
}

/// The board itself, with the pale smears of everything wiped off it before.
class SlatePainter extends CustomPainter {
  const SlatePainter(this.look);
  final BoardLook look;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..clipRect(Offset.zero & size)
      ..drawRect(Offset.zero & size, Paint()..color = look.slate);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFFFF4E2).withValues(alpha: .035);
    final w = size.width, h = size.height;
    for (final (a, b, c, wide) in [
      (const Offset(.08, .3), const Offset(.5, .12), const Offset(.95, .34), .16),
      (const Offset(.05, .62), const Offset(.4, .8), const Offset(.72, .55), .2),
      (const Offset(.5, .92), const Offset(.8, .74), const Offset(1.02, .86), .13),
    ]) {
      canvas.drawPath(
        Path()
          ..moveTo(a.dx * w, a.dy * h)
          ..quadraticBezierTo(b.dx * w, b.dy * h, c.dx * w, c.dy * h),
        p..strokeWidth = h * wide,
      );
    }
  }

  @override
  bool shouldRepaint(SlatePainter old) => old.look != look;
}

/// A finished board in small, without its frame.
class SmallDrawing extends CustomPainter {
  const SmallDrawing(this.board);
  final Blackboard board;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / Blackboard.wide);
    Drawing(board.marks).paint(canvas);
  }

  @override
  bool shouldRepaint(SmallDrawing old) => old.board != board;
}
