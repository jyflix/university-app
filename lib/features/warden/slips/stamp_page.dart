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
  final _scroll = ScrollController();
  final _slip = GlobalKey();
  final _ring = GlobalKey();
  final _tool = GlobalKey<StampToolState>();
  Print? _print;

  /// Pushed to this side when the stamp hit away from the middle.
  double _side = 0;

  /// Dragging is hinted at until it has been done once.
  static bool _dragged = false;

  @override
  void dispose() {
    _jolt.dispose();
    _scroll.dispose();
    super.dispose();
  }

  RenderBox get _paper => _slip.currentContext!.findRenderObject()! as RenderBox;

  bool _lands(Offset at) => (Offset.zero & _paper.size).inflate(8).contains(_paper.globalToLocal(at));

  void _hit(Offset at, double angle) {
    final local = _paper.globalToLocal(at);
    final print = Print(local, angle);
    context.campus.outpass.approve(widget.pass.id);
    Print.keep(widget.pass, print);
    setState(() {
      _print = print;
      _side = ((local.dx / _paper.size.width) * 2 - 1).clamp(-1, 1);
    });
    if (!context.calm) unawaited(_jolt.forward(from: 0));
  }

  /// The button sends the stamp to the ring on the slip.
  Future<void> _stamp() async {
    final ring = _ring.currentContext;
    if (ring == null || (_tool.currentState?.busy ?? true)) return;
    await Scrollable.ensureVisible(ring, alignment: .5, duration: context.motion(const Duration(milliseconds: 240)), curve: Curves.easeOut);
    if (!mounted) return;
    final box = _ring.currentContext!.findRenderObject()! as RenderBox;
    _tool.currentState?.stampAt(box.localToGlobal(box.size.center(const Offset(-5, 3))));
  }

  @override
  Widget build(BuildContext context) {
    final pass = widget.pass;
    final who = context.campus.people.byId(pass.studentId);
    final done = pass.status == PassStatus.approved;
    final print = _print ?? Print.of(pass);
    final day = Theme.of(context);
    // The desk top is dark teal in both themes; only the paper follows them.
    return Theme(
      data: deskTheme(night: context.hues.dark),
      child: Builder(builder: (context) {
        return CampusPage(
          title: done ? '${who.first} may go' : '${who.first} asks to go out',
          controller: _scroll,
          footer: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _Bench(hint: done ? 'Stamped ${Fmt.dayTimeIn(pass.approvedAt!, context.watchNow())}' : (_dragged ? 'Anywhere on the slip will do' : 'Drag the stamp onto the slip and let go'), tool: StampTool(key: _tool, lands: _lands, used: done, onHit: (at, angle) {
              _dragged = true;
              _hit(at, angle);
            })),
            const SizedBox(height: 14),
            Swap(
              alignment: Alignment.center,
              child: done
                  ? CampusButton('Done', key: const ValueKey('done'), tone: Tone.quiet, onTap: () => Navigator.of(context).maybePop())
                  : Row(key: const ValueKey('ask'), children: [
                      Expanded(child: CampusButton('Not this time', tone: Tone.ghost, onTap: () => declinePass(context, pass))),
                      const SizedBox(width: 10),
                      Expanded(child: CampusButton('Stamp it', onTap: _stamp)),
                    ]),
            ),
          ]),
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
                  child: PassPaper(
                    pass,
                    key: _slip,
                    ring: _ring,
                    stamped: done,
                    prints: [
                      if (print != null) InkPrint(print, date: pass.approvedAt!, seed: stableHash(pass.id), fresh: _print != null) else if (done) const _PlainPrint(),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 22),
            Swap(
              child: done
                  ? Column(key: const ValueKey('next'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Hands.outpass(context, pass),
                      const SizedBox(height: 18),
                      Handoff(to: Role.security, doing: 'to open the gate', link: AppLink(LinkKind.outpass, pass.id)),
                    ])
                  : Column(key: const ValueKey('facts'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      if (pass.consentAt == null) Text('No guardian has signed. An urgent slip may go without.', style: T.body.weight(560).tint(context.hues.warn)),
                      PassFacts(pass),
                    ]),
            ),
          ],
        );
      }),
    );
  }
}

/// Stamped while somebody else was looking at it.
class _PlainPrint extends StatelessWidget {
  const _PlainPrint();

  @override
  Widget build(BuildContext context) => const Positioned(right: 16, bottom: 12, child: RubberStamp('APPROVED', size: 21));
}

/// The strip of the desk where the stamp stands on its pad.
class _Bench extends StatelessWidget {
  const _Bench({required this.hint, required this.tool});
  final String hint;
  final Widget tool;

  @override
  Widget build(BuildContext context) => Stack(clipBehavior: Clip.none, children: [
        Positioned(
          left: 0,
          bottom: 14,
          width: math.max(120, MediaQuery.sizeOf(context).width - 2 * Gap.page - 160),
          child: ExcludeSemantics(child: Swap(alignment: Alignment.bottomLeft, child: Text(hint, key: ValueKey(hint), maxLines: 4, style: T.body.size(16).tint(context.hues.inkSoft)))),
        ),
        tool,
      ]);
}
