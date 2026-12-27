import '../../../core/core.dart';
import '../../shared/blackboard/drawing.dart';

/// The state of a blackboard while somebody draws on it: what is on it, what the
/// hand holds, and the last 60 steps to undo. All places are in the units of
/// the board, [Blackboard.wide] by [Blackboard.high].
class Slate extends ChangeNotifier {
  Slate(Iterable<BoardMark> marks) : _marks = [...marks];
  List<BoardMark> _marks;
  final _before = <List<BoardMark>>[];

  List<BoardMark> get marks => _marks;
  bool get empty => _marks.isEmpty;
  bool get canUndo => _before.isNotEmpty;

  /// The chalk in the hand, or the one used last while the hand holds the
  /// [duster].
  ChalkColor chalk = ChalkColor.white;
  bool duster = false;

  /// The line that is being drawn, as x and y in turn. Null between lines.
  List<int>? line;

  /// Where the finger is, on the board. Null when it is not on it.
  Offset? hand;
  int? _word;
  Offset _grip = Offset.zero;

  void take(ChalkColor c) {
    chalk = c;
    duster = false;
    notifyListeners();
  }

  void takeDuster() {
    duster = true;
    notifyListeners();
  }

  void _keep() {
    _before.add(_marks);
    if (_before.length > 60) _before.removeAt(0);
  }

  /// Puts the finger down. True when it picked a word up.
  bool down(Offset at) {
    hand = at;
    if (duster) {
      _keep();
      _wipe(at);
    } else if (_marks.lastIndexWhere((m) => m is BoardWord && roomOf(m).contains(at)) case final i
        when i >= 0) {
      _keep();
      final w = _marks[i] as BoardWord;
      _word = i;
      _grip = at - Offset(w.x + .0, w.y + .0);
    } else {
      line = [at.dx.round(), at.dy.round()];
    }
    notifyListeners();
    return _word != null;
  }

  void move(Offset at) {
    hand = at;
    if (duster) {
      _wipe(at);
    } else if (_word case final i?) {
      final w = _marks[i] as BoardWord, to = at - _grip;
      _marks = [..._marks]
        ..[i] = BoardWord(
          w.chalk,
          w.text,
          to.dx.round().clamp(40, Blackboard.wide - 40),
          to.dy.round().clamp(30, Blackboard.high - 30),
          w.size,
        );
    } else if (line case final p?) {
      final x = at.dx.round().clamp(0, Blackboard.wide),
          y = at.dy.round().clamp(0, Blackboard.high);
      if ((x - p[p.length - 2]).abs() + (y - p.last).abs() < 7) return;
      p
        ..add(x)
        ..add(y);
    }
    notifyListeners();
  }

  void up() {
    if (line case final p?) {
      _keep();
      _marks = [..._marks, BoardLine(chalk, p)];
    } else if (_before.isNotEmpty && identical(_before.last, _marks)) {
      // Nothing was wiped or moved, so there is nothing to undo either.
      _before.removeLast();
    }
    line = hand = _word = null;
    notifyListeners();
  }

  /// Writes [text] where there is room for it.
  void write(String text) {
    _keep();
    final taken = [
      for (final m in _marks)
        if (m is BoardWord) roomOf(m),
    ];
    var y = 110;
    while (y < Blackboard.high - 100 &&
        taken.any((r) => r.overlaps(roomOf(BoardWord(chalk, text, Blackboard.wide ~/ 2, y))))) {
      y += 90;
    }
    _marks = [..._marks, BoardWord(chalk, text, Blackboard.wide ~/ 2, y)];
    duster = false;
    notifyListeners();
  }

  void undo() {
    if (_before.isEmpty) return;
    _marks = _before.removeLast();
    notifyListeners();
  }

  void wipeAll() {
    if (_marks.isEmpty) return;
    _keep();
    _marks = const [];
    notifyListeners();
  }

  /// The size of the patch that the duster wipes at once.
  static const wipes = Size(190, 130);

  void _wipe(Offset at) {
    final under = Rect.fromCenter(center: at, width: wipes.width, height: wipes.height);
    var hit = false;
    final left = <BoardMark>[];
    for (final m in _marks) {
      switch (m) {
        case BoardWord():
          roomOf(m).deflate(12).overlaps(under) ? hit = true : left.add(m);
        case BoardLine(:final chalk, :final points):
          final parts = <List<int>>[[]];
          for (var i = 0; i < points.length; i += 2) {
            if (under.contains(Offset(points[i] + .0, points[i + 1] + .0))) {
              if (parts.last.isNotEmpty) parts.add([]);
              hit = true;
            } else {
              parts.last
                ..add(points[i])
                ..add(points[i + 1]);
            }
          }
          if (parts.length == 1 && parts.first.length == points.length) {
            left.add(m);
          } else {
            left.addAll([
              for (final p in parts)
                if (p.length > 2) BoardLine(chalk, p),
            ]);
          }
      }
    }
    if (hit) _marks = left;
  }
}

/// The board to draw on. It answers the finger at once and is never scrolled
/// away under it.
class SlateSurface extends StatelessWidget {
  const SlateSurface(this.slate, {super.key});
  final Slate slate;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scale = box.maxWidth / Blackboard.wide;
      return Semantics(
        label: 'The blackboard. Draw with a finger, or write a word.',
        child: EagerDrag(
          onStart: (at) {
            final word = slate.down(at / scale);
            word || slate.duster ? Buzz.tap(context) : Buzz.tick(context);
          },
          onMove: (d) => slate.move(d.localPosition / scale),
          onEnd: (_) => slate.up(),
          child: ClipRect(
            child: CustomPaint(painter: _SlatePainter(slate), size: Size.infinite),
          ),
        ),
      );
    },
  );
}

class _SlatePainter extends CustomPainter {
  _SlatePainter(this.slate) : super(repaint: slate);
  final Slate slate;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / Blackboard.wide);
    Drawing(slate.marks).paint(canvas);
    if (slate.line case final p?) {
      p.length < 4
          ? canvas.drawCircle(Offset(p[0] + .0, p[1] + .0), 7, Paint()..color = slate.chalk.ink)
          : paintStroke(canvas, smooth(p), slate.chalk);
    }
    final hand = slate.hand;
    if (hand == null) return;
    if (slate.duster) {
      paintDuster(canvas, hand, turn: -.08, scale: Slate.wipes.width / 58);
    } else if (slate.line != null) {
      paintChalk(canvas, hand, slate.chalk, dust: slate.line!.length * 9);
    }
  }

  @override
  bool shouldRepaint(_SlatePainter old) => old.slate != slate;
}
