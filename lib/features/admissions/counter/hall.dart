import '../../../core/core.dart';
import 'flap_board.dart';
import 'hall_painter.dart';

/// The face of whoever drew token [number], the same one every time. The desk
/// does not know their name yet.
Face faceOf(int number) => Face.seeded(stableHash('token $number'));

/// The hall of the admission office: people with paper tokens, the board, the
/// counter, and the bell that calls the next one.
class Hall extends StatefulWidget {
  const Hall({
    super.key,
    required this.queue,
    required this.serving,
    required this.clear,
    required this.onCall,
    required this.onAsk,
  });

  /// Token numbers and what each person came for, first in line first.
  final List<(int, String)> queue;

  /// Token at the counter, or null while nobody stands there.
  final int? serving;

  /// Where the headline ends, in pixels from the top.
  final double clear;
  final VoidCallback onCall;

  /// Called with the token of whoever was touched.
  final ValueChanged<int> onAsk;

  @override
  State<Hall> createState() => HallState();
}

/// Public, so that the button on the page can [ring] the bell as well.
class HallState extends State<Hall> with SingleTickerProviderStateMixin {
  late final _bell = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  /// The tokens of everybody who has already come in. Somebody new is first
  /// drawn at the door, and walks to their place from the next frame on.
  late final _inside = <int>{for (final (n, _) in widget.queue) n, ?widget.serving};

  /// The tokens of those who are on their way out.
  final _leaving = <int>{};
  final _numbers = <int, TextPainter>{};

  /// How many people of the queue are drawn. More would only crowd the edge.
  static const _most = 5;

  @override
  void didUpdateWidget(Hall oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.serving case final gone? when gone != widget.serving && !context.calm) {
      _leaving.add(gone);
    }
    if (widget.queue.any((q) => !_inside.contains(q.$1))) {
      afterFrame(
        this,
        () => setState(() => _inside.addAll([for (final (n, _) in widget.queue) n])),
      );
    }
  }

  @override
  void dispose() {
    for (final p in _numbers.values) {
      p.dispose();
    }
    _bell.dispose();
    super.dispose();
  }

  void ring() {
    Buzz.tap(context);
    if (!context.calm) _bell.forward(from: 0);
    widget.onCall();
  }

  /// The paper in somebody's hand.
  void Function(Canvas) _token(int number) => (canvas) {
    final text = _numbers[number] ??= TextPainter(
      text: TextSpan(text: '$number', style: T.figure.size(20).tint(Hues.slipInk)),
      textDirection: TextDirection.ltr,
    )..layout();
    canvas
      ..save()
      ..rotate(-.1)
      ..drawRRect(
        RRect.fromLTRBR(-16, -25, 16, 4, const Radius.circular(2)),
        Paint()..color = const Color(0xFFFFE079),
      )
      ..drawRect(const Rect.fromLTRB(-16, -1, 16, 0), Paint()..color = const Color(0x40221C30));
    text.paint(canvas, Offset(-text.width / 2, -23));
    canvas.restore();
  };

  @override
  Widget build(BuildContext context) {
    final light = IndoorLight.of(context);
    final now = context.watchNow();
    final tone = SkyTone.at(12, dim: light.night ? .2 : 0);
    final me = context.me;
    return LayoutBuilder(
      builder: (context, box) {
        final plan = HallPlan(box.biggest, widget.clear, widget.queue.length);
        final p = plan.person;
        final line = widget.queue.take(_most).toList();
        Widget somebody(
          int n,
          Offset at, {
          double raise = .5,
          bool leaves = false,
          String? label,
        }) => SceneFigure(
          faceOf(n),
          key: ValueKey(n),
          at: at,
          height: p * (.95 + n % 3 * .04),
          seed: n,
          tone: light.night ? tone : null,
          raise: raise,
          bag: n % 3 == 0 ? const Color(0xFFE2606B) : (n % 3 == 1 ? const Color(0xFF3B7DB8) : null),
          held: leaves ? null : _token(n),
          leaves: leaves,
          label: label,
          onTap: leaves ? null : () => widget.onAsk(n),
          onArrive: leaves ? () => setState(() => _leaving.remove(n)) : null,
        );
        return Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.hardEdge,
          children: [
            RepaintBoundary(
              child: CustomPaint(painter: HallPainter(plan, light, now, light.night ? .22 : 0)),
            ),
            Positioned(
              left: plan.board.dx - plan.boardHeight * 1.1,
              width: plan.boardHeight * 2.2,
              top: plan.board.dy - plan.boardHeight * .5 - 18,
              child: Center(child: _Board(plan, light, widget.serving ?? 0)),
            ),
            SceneFigure(
              me.face,
              at: plan.clerk,
              height: p,
              seed: stableHash(me.id),
              tone: light.night ? tone : null,
              label: 'You, behind the counter',
            ),
            RepaintBoundary(child: CustomPaint(painter: CounterPainter(plan, light))),
            for (final n in _leaving) somebody(n, plan.door, raise: 0, leaves: true),
            for (final (i, (n, why)) in line.indexed)
              somebody(
                n,
                _inside.contains(n) || context.calm ? plan.place(i) : plan.door,
                label: 'Number $n waits. $why',
              ),
            if (widget.serving case final n?)
              somebody(n, plan.served, raise: .72, label: 'Number $n is at the counter'),
            Positioned(
              left: plan.bell.dx - 30,
              top: plan.bell.dy - 7 - 52,
              width: 60,
              height: 60,
              child: Press(
                onTap: widget.queue.isEmpty ? null : ring,
                label: 'Bell',
                hint: 'Calls the next number',
                child: CustomPaint(painter: _BellPainter(_bell, light, p * .24)),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Board extends StatelessWidget {
  const _Board(this.plan, this.light, this.number);
  final HallPlan plan;
  final IndoorLight light;
  final int number;

  @override
  Widget build(BuildContext context) => MediaQuery.withNoTextScaling(
    child: Container(
      padding: const EdgeInsets.fromLTRB(9, 5, 9, 8),
      decoration: BoxDecoration(
        color: light.on(const Color(0xFF7B1E3C)),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: light.on(const Color(0xFFE0AE4C)), width: 2),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Now serving', style: T.printed.size(12.5).tint(const Color(0xFFFFE9C4))),
            const SizedBox(height: 4),
            FlapBoard(number, height: plan.boardHeight * .8, light: light),
          ],
        ),
      ),
    ),
  );
}

class _BellPainter extends CustomPainter {
  _BellPainter(this.ring, this.light, this.bell) : super(repaint: ring);
  final Animation<double> ring;
  final IndoorLight light;
  final double bell;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, 52);
    paintBell(canvas, bell, light, ring.value);
  }

  @override
  bool shouldRepaint(_BellPainter old) => old.light != light || old.bell != bell;
}
