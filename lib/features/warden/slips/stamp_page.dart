import 'dart:async';
import 'dart:math' as math;

import '../../../core/core.dart';
import 'desk_theme.dart';
import 'pass_facts.dart';
import 'pass_paper.dart';
import 'reason_sheet.dart';
import 'stamp_tool.dart';

/// The warden's desk with one slip on it. The stamp lands where the hand lets
/// it go.
class StampPage extends StatefulWidget {
  const StampPage(this.pass, {super.key});
  final Outpass pass;

  @override
  State<StampPage> createState() => _StampPageState();
}

class _StampPageState extends State<StampPage> with SingleTickerProviderStateMixin {
  late final _jolt = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));
  final _scroll = PageScroll();
  final _slip = GlobalKey();
  final _ring = GlobalKey();
  final _tool = GlobalKey<StampToolState>();
  bool _wet = false;

  /// Whether the stamp has been used and stands on its pad again.
  bool _put = false;

  /// How far from the middle of the slip the stamp came down, from -1 at the
  /// left edge to 1 at the right. The slip is pushed to that side.
  double _side = 0;

  /// Whether the stamp has been dragged since the app started. Until then a
  /// hint says that it can be.
  static bool _dragged = false;

  @override
  void dispose() {
    _jolt.dispose();
    _scroll.dispose();
    super.dispose();
  }

  RenderBox get _paper => _slip.currentContext!.findRenderObject()! as RenderBox;

  bool _lands(Offset at) =>
      (Offset.zero & _paper.size).inflate(8).contains(_paper.globalToLocal(at));

  void _hit(Offset at, double angle) {
    final local = _paper.globalToLocal(at), paper = _paper.size;
    final mark = (x: local.dx / paper.width, y: local.dy / paper.height, turn: angle);
    context.campus.outpass.approve(widget.pass.id, stamp: mark);
    setState(() {
      _wet = true;
      _side = (mark.x * 2 - 1).clamp(-1, 1);
    });
    if (!context.calm) unawaited(_jolt.forward(from: 0));
  }

  /// Sends the stamp to the ring on the slip, for whoever uses the button.
  Future<void> _stamp() async {
    final ring = _ring.currentContext;
    if (ring == null || (_tool.currentState?.busy ?? true)) return;
    // Scrolls only as far as it takes to see the whole ring.
    for (final edge in const [
      ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      ScrollPositionAlignmentPolicy.keepVisibleAtStart,
    ]) {
      if (!ring.mounted) return;
      await Scrollable.ensureVisible(
        ring,
        alignmentPolicy: edge,
        duration: context.motion(const Duration(milliseconds: 240)),
        curve: Curves.easeOut,
      );
    }
    if (!mounted || !ring.mounted) return;
    final box = ring.findRenderObject()! as RenderBox;
    _tool.currentState?.stampAt(box.localToGlobal(box.size.center(const Offset(-5, 3))));
  }

  @override
  Widget build(BuildContext context) {
    final pass = widget.pass;
    final who = context.campus.people.byId(pass.studentId);
    final done = pass.status == PassStatus.approved;
    final day = Theme.of(context);
    // The desk top is dark teal in both themes; only the paper follows them.
    return Theme(
      data: deskTheme(night: context.hues.dark),
      child: Builder(
        builder: (context) {
          return CampusPage(
            title: done ? '${who.first} may go' : '${who.first} asks to go out',
            controller: _scroll,
            footer: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Bench(
                  hint: done
                      ? 'Stamped ${Fmt.dayTimeIn(pass.approvedAt!, context.watchNow())}'
                      : (_dragged
                            ? 'Anywhere on the slip will do'
                            : 'Drag the stamp onto the slip and let go'),
                  put: _put,
                  tool: StampTool(
                    key: _tool,
                    lands: _lands,
                    used: done,
                    onHit: (at, angle) {
                      _dragged = true;
                      _hit(at, angle);
                    },
                    onPut: () => setState(() => _put = true),
                  ),
                ),
                Swap(
                  alignment: Alignment.center,
                  child: done
                      ? CampusButton(
                          'Done',
                          key: const ValueKey('done'),
                          tone: Tone.quiet,
                          onTap: () => Navigator.of(context).maybePop(),
                        )
                      : Row(
                          key: const ValueKey('ask'),
                          children: [
                            // The longer words get more of the row, so large letters stay on one line.
                            Expanded(
                              flex: 13,
                              child: CampusButton(
                                'Not this time',
                                tone: Tone.ghost,
                                onTap: () => declinePass(context, pass),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(flex: 11, child: CampusButton('Stamp it', onTap: _stamp)),
                          ],
                        ),
                ),
              ],
            ),
            children: [
              const SizedBox(height: 4),
              AnimatedBuilder(
                animation: _jolt,
                builder: (_, child) {
                  final t = _jolt.value;
                  final shake = t == 0 || t == 1 ? 0.0 : math.exp(-t * 6) * math.cos(t * 26);
                  return Transform.translate(
                    offset: Offset(shake * 2.4 * _side, shake * 5),
                    child: Transform.rotate(angle: shake * .014 * _side, child: child),
                  );
                },
                child: SlipHero(
                  id: '${LinkKind.outpass}-${pass.id}',
                  child: Theme(
                    data: day,
                    child: PassPaper(pass, key: _slip, ring: _ring, wet: _wet),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              Swap(
                child: done
                    ? Column(
                        key: const ValueKey('next'),
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Hands.outpass(context, pass),
                          const SizedBox(height: 18),
                          Handoff(
                            to: Role.security,
                            doing: 'to open the gate',
                            link: AppLink(LinkKind.outpass, pass.id),
                          ),
                        ],
                      )
                    : Column(
                        key: const ValueKey('facts'),
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (pass.consentAt == null)
                            Text(
                              'No guardian has signed. An urgent slip may go without.',
                              style: T.body.weight(560).tint(context.hues.warn),
                            ),
                          PassFacts(pass),
                        ],
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The strip of the desk where the stamp stands on its pad. It closes once the
/// stamp has been used and is [put] back, and leaves its room to what comes
/// next.
class _Bench extends StatelessWidget {
  const _Bench({required this.hint, required this.tool, required this.put});
  final String hint;
  final Widget tool;
  final bool put;

  @override
  Widget build(BuildContext context) {
    final bench = Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            bottom: 14,
            width: math.max(
              120,
              MediaQuery.sizeOf(context).width - 2 * Gap.page - 156 * StampTool.scaleOf(context),
            ),
            child: ExcludeSemantics(
              child: Swap(
                alignment: Alignment.bottomLeft,
                child: Text(
                  hint,
                  key: ValueKey(hint),
                  maxLines: 4,
                  style: T.body.size(16).tint(context.hues.inkSoft),
                ),
              ),
            ),
          ),
          tool,
        ],
      ),
    );
    // Clipped only at the end, because a stamp in the hand is drawn outside
    // its strip.
    if (!put) return bench;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 1, end: 0),
      duration: context.motion(const Duration(milliseconds: 640)),
      curve: const Interval(.2, 1, curve: Moves.inOut),
      builder: (_, open, child) => open == 0
          ? const SizedBox(width: double.infinity)
          : ClipRect(
              child: Align(alignment: Alignment.topCenter, heightFactor: open, child: child),
            ),
      child: bench,
    );
  }
}
