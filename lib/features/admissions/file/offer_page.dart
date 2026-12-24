import '../../../core/core.dart';
import '../words.dart';

/// The white letter that offers somebody a place. It is signed, sealed, folded
/// and flown over. Opened again later, it only shows what was sent.
class OfferPage extends StatefulWidget {
  const OfferPage(this.id, {super.key});
  final String id;

  @override
  State<OfferPage> createState() => _OfferPageState();
}

class _OfferPageState extends State<OfferPage> {
  final _letter = GlobalKey();
  final _face = GlobalKey();
  final _scroll = ScrollController();
  bool _signed = false;
  bool _sealed = false;
  (Rect, Offset)? _flight;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _sign() {
    setState(() => _signed = true);
    if (context.calm) _seal();
  }

  void _seal() {
    if (!mounted || _sealed) return;
    setState(() => _sealed = true);
  }

  Future<void> _send() async {
    Buzz.thud(context);
    if (context.calm) return _landed();
    if (_scroll.offset > 0) await _scroll.animateTo(0, duration: const Duration(milliseconds: 240), curve: Curves.easeOut);
    if (!mounted) return;
    Rect on(GlobalKey k) {
      final box = k.currentContext!.findRenderObject()! as RenderBox;
      return box.localToGlobal(Offset.zero, ancestor: context.findRenderObject()) & box.size;
    }

    setState(() => _flight = (on(_letter), on(_face).center));
  }

  void _landed() {
    final a = context.campus.admissions.byId(widget.id);
    Navigator.of(context).pop();
    if (context.campus.admissions.advance(a.id)) say(context, a.movedOn, icon: Icons.send_rounded);
  }

  @override
  Widget build(BuildContext context) {
    final a = context.watch<AdmissionStore>().all.where((a) => a.id == widget.id).firstOrNull;
    if (a == null) return const GonePage(title: 'No such letter', line: 'The file has gone, and the letter with it.', action: 'All files', link: AppLink(LinkKind.applicant));
    final sent = a.stage.index >= Stage.offered.index;
    return Stack(children: [
      CampusPage(
        title: 'The offer',
        controller: _scroll,
        footer: sent && _flight == null
            ? null
            : Swap(
                child: KeyedSubtree(
                  key: ValueKey(_signed),
                  child: _signed ? CampusButton('Fold and send', icon: Icons.send_rounded, busy: _flight != null, onTap: _sealed ? _send : null) : CampusButton('Sign it', icon: Icons.draw_rounded, onTap: _sign),
                ),
              ),
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Row(children: [
              FaceAvatar(a.face, key: _face, size: 40, seed: stableHash(a.id)),
              const SizedBox(width: 12),
              Expanded(child: Text(sent ? 'With ${a.first} since we sent it' : '${a.first} gets this', style: T.body.weight(540).tint(context.hues.inkSoft))),
            ]),
          ),
          Opacity(
            opacity: _flight == null ? 1 : 0,
            child: Unfold(
              key: _letter,
              child: _Letter(a, signed: sent || _signed, sealed: sent || _sealed, onSigned: _seal),
            ),
          ),
        ],
      ),
      if (_flight case (final from, final to)?) Positioned.fill(child: PlaneFlight(from: from, to: to, tone: Paper.white.of(context), onDone: _landed)),
    ]);
  }
}

class _Letter extends StatelessWidget {
  const _Letter(this.a, {required this.signed, required this.sealed, required this.onSigned});
  final Applicant a;
  final bool signed;
  final bool sealed;
  final VoidCallback onSigned;

  @override
  Widget build(BuildContext context) {
    final desk = context.campus.people.persona(Role.admissions);
    final programme = context.campus.admissions.programme(a.programmeId);
    final body = T.body.size(16).tint(Hues.slipInk);
    return Slip(
      paper: Paper.white,
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(University.name, style: T.heading.size(20).width(112).tint(Hues.slipInk)),
        Text('Admissions, Clock Tower, ${University.town}', style: T.small.tint(Hues.slipInkSoft)),
        const SizedBox(height: 26),
        Text('Dear ${a.first},', style: body),
        const SizedBox(height: 12),
        Text('You have a place.', style: T.title.tint(Hues.slipInk)),
        const SizedBox(height: 10),
        Text('It is in ${programme.name}. Your papers are in order, your entrance score is ${a.score}, and we would like to have you here.', style: body),
        const SizedBox(height: 12),
        Text('The seat is kept for you until you answer. Say yes, and you get your admission number the same day.', style: body),
        const SizedBox(height: 24),
        SizedBox(
          height: 124,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned(
              left: 0,
              bottom: 0,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Signature(desk.name, signed: signed, onDone: onSigned),
                const SizedBox(width: 150, child: DottedRule()),
                const SizedBox(height: 6),
                Text(desk.name, style: T.label.tint(Hues.slipInk)),
                Text('Admissions', style: T.small.tint(Hues.slipInkSoft)),
              ]),
            ),
            Positioned(right: 0, bottom: 6, child: _Seal(on: sealed)),
          ]),
        ),
      ]),
    );
  }
}

/// The gold seal, pressed onto the paper from above.
class _Seal extends StatelessWidget {
  const _Seal({required this.on});
  final bool on;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(end: on ? 1 : 0),
        duration: context.motion(const Duration(milliseconds: 420)),
        curve: Curves.easeInCubic,
        onEnd: () => on && !context.calm ? Buzz.thud(context) : null,
        builder: (context, t, child) => t == 0 ? StampSpot('Seal', size: 92, used: on) : Opacity(opacity: (t * 3).clamp(0, 1), child: Transform.scale(scale: 1 + (1 - t) * 1.1, child: child)),
        child: const GoldSeal(size: 92),
      );
}
