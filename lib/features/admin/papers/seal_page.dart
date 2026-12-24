import '../../../core/core.dart';
import '../pulse/clock/room_light.dart';
import 'desk_top.dart';
import 'press.dart';
import 'refuse_sheet.dart';

/// One certificate on the registrar's desk. Hold the press until the gold is
/// all the way round, let go, and the paper is sealed.
class SealPage extends StatefulWidget {
  const SealPage(this.id, {super.key});
  final String id;

  @override
  State<SealPage> createState() => _SealPageState();
}

class _SealPageState extends State<SealPage> with TickerProviderStateMixin {
  late final _down = AnimationController(vsync: this, duration: const Duration(milliseconds: 1700), reverseDuration: const Duration(milliseconds: 420))..addListener(_feel);
  late final _away = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  final _seal = GlobalKey();
  bool _holding = false;
  bool _touched = false;

  /// All the gold is out. Only letting go is left.
  bool get _full => _down.value >= 1;

  @override
  void dispose() {
    _down.dispose();
    _away.dispose();
    super.dispose();
  }

  void _feel() {
    final touching = _down.value >= PressPainter.touch;
    if (touching != _touched) {
      _touched = touching;
      if (touching) Buzz.thud(context);
    }
    if (_full) Buzz.thud(context);
    if (_full && _holding) setState(() {});
  }

  void _press() {
    if (_away.value > 0) return;
    Buzz.tap(context);
    setState(() => _holding = true);
    // Holding is the gesture, so it takes its time even with little motion.
    _down.forward();
  }

  void _release() {
    if (!_holding) return;
    setState(() => _holding = false);
    _full ? _finish() : _down.reverse();
  }

  void _finish() {
    context.campus.papers.decide(widget.id, seal: true);
    Buzz.tap(context);
    if (context.calm) {
      _away.value = 1;
    } else {
      _away.forward();
      Future.delayed(const Duration(milliseconds: 420), () {
        if (mounted && _seal.currentContext != null) PetalBurst.fire(_seal.currentContext!, RoleLook.of(Role.admin).flower, count: 30);
      });
    }
  }

  /// Everything at once, for people who cannot hold.
  void _sealNow() {
    _down.value = 1;
    _finish();
  }

  @override
  Widget build(BuildContext context) {
    final papers = context.watch<PaperStore>();
    final r = papers.all.where((p) => p.id == widget.id).firstOrNull;
    if (r == null) return const GonePage(title: 'Paper', line: 'This request was taken back.', action: 'See the other papers', link: AppLink(LinkKind.paper));
    final now = context.watchNow();
    final who = context.campus.people.byId(r.studentId);
    final light = RoomLight(now.hour + now.minute / 60, dark: context.hues.dark);
    const ink = Color(0xFFFFF4E2);
    final (above, line, below) = switch (r.status) {
      PaperStatus.asked => ('${r.kind.label} for ${who.first}', _full ? 'Let go' : (_holding ? 'Keep holding' : 'Ready for the seal'), r.why),
      PaperStatus.sealed => (r.kind.label, 'Sealed', 'In ${who.first}’s papers since ${Fmt.dayTimeIn(r.decidedAt!, now)}.'),
      PaperStatus.refused => (r.kind.label, 'Refused', '${who.first} was told ${Fmt.dayTimeIn(r.decidedAt!, now)}.'),
    };
    final next = papers.pending.where((p) => p.id != r.id).firstOrNull;
    return ScenePage(
      title: r.kind.label,
      ink: ink,
      edge: SceneEdge.flat,
      height: 200,
      picture: MediaQuery.sizeOf(context).height * .47,
      headline: SceneTitle(line, above: above, below: below, ink: ink, size: 32),
      scene: (context, clear) => Stack(fit: StackFit.expand, children: [
        RepaintBoundary(child: CustomPaint(painter: DeskTopPainter(light, clear))),
        Positioned.fill(top: clear + 22, bottom: 14, left: 16, right: 16, child: _paper(context, r)),
      ]),
      footer: _footer(context, r, next),
      children: [
        _FileCheck(who, r),
        if (r.studentId == Cast.student && r.status == PaperStatus.sealed) ...[
          const SizedBox(height: 18),
          Handoff(to: Role.student, doing: 'to pick it up', link: AppLink(LinkKind.paper, r.id)),
        ],
      ],
    );
  }

  /// The certificate at its natural size, made to fit the desk.
  Widget _paper(BuildContext context, PaperRequest r) {
    const spot = 112.0, over = 30.0;
    final sealed = r.status == PaperStatus.sealed;
    return FittedBox(
      child: MediaQuery.withNoTextScaling(
        child: SizedBox(
          width: 346,
          child: Stack(clipBehavior: Clip.none, children: [
            PaperSlip(r, lift: 1.4),
            if (sealed) Positioned(right: 22, bottom: 24, child: GoldSeal(key: _seal)),
            if (r.status == PaperStatus.asked || (sealed && _down.value > 0))
              Positioned(
                right: 25 - over,
                bottom: 25 - over,
                width: spot + over * 2,
                height: spot + over * 2,
                child: IgnorePointer(
                  ignoring: sealed,
                  child: EagerDrag(
                    onStart: (_) => _press(),
                    onEnd: (_) => _release(),
                    child: RepaintBoundary(child: CustomPaint(painter: PressPainter(down: _down, away: _away, dark: context.hues.dark))),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
  }

  Widget _footer(BuildContext context, PaperRequest r, PaperRequest? next) => switch (r.status) {
        PaperStatus.asked => Row(children: [
            Expanded(flex: 2, child: CampusButton('Refuse', tone: Tone.quiet, onTap: () => showRefuse(context, r))),
            const SizedBox(width: 10),
            Expanded(flex: 3, child: _HoldBar(label: _full ? 'Let go' : (_holding ? 'Keep holding' : 'Hold to seal'), fill: _down, onDown: _press, onUp: _release, onAll: _sealNow)),
          ]),
        _ when next != null => CampusButton(
            'Next, ${next.kind.label.toLowerCase()} for ${context.campus.people.byId(next.studentId).first}',
            onTap: () => Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => SealPage(next.id))),
          ),
        _ => CampusButton('Back', tone: Tone.quiet, onTap: () => Navigator.of(context).maybePop()),
      };
}

/// The same press, for thumbs that rest at the bottom of the phone.
class _HoldBar extends StatelessWidget {
  const _HoldBar({required this.label, required this.fill, required this.onDown, required this.onUp, required this.onAll});
  final String label;
  final Animation<double> fill;
  final VoidCallback onDown;
  final VoidCallback onUp;
  final VoidCallback onAll;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    return Semantics(
      button: true,
      label: 'Seal it',
      onTap: onAll,
      excludeSemantics: true,
      child: Listener(
        onPointerDown: (_) => onDown(),
        onPointerUp: (_) => onUp(),
        onPointerCancel: (_) => onUp(),
        child: ClipPath(
          clipper: ShapeBorderClipper(shape: Corners.soft(Corners.control)),
          child: ColoredBox(
            color: h.bloom,
            child: Stack(children: [
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: fill,
                  builder: (context, _) => FractionallySizedBox(alignment: Alignment.centerLeft, widthFactor: fill.value, child: ColoredBox(color: Color.lerp(h.bloom, h.onBloom, .2)!)),
                ),
              ),
              Container(
                constraints: const BoxConstraints(minHeight: 54),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Text(label, textAlign: TextAlign.center, style: T.label.size(16).tint(h.onBloom)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// What the registrar looks up before signing anything.
class _FileCheck extends StatelessWidget {
  const _FileCheck(this.who, this.request);
  final Person who;
  final PaperRequest request;

  @override
  Widget build(BuildContext context) {
    final c = context.campus, now = context.watchNow();
    final late = context.watch<FinanceStore>().of(who.id).where((i) => i.overdue(now)).length;
    final books = context.watch<LibraryStore>().openLoansOf(who.id).where((l) => l.daysLate(now) > 0).length;
    final rate = c.attendance.tallies(who.id).isEmpty ? null : c.attendance.overall(who.id);
    final fine = rate == null || rate >= University.attendanceBar;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionHead('In the file'),
      CampusRow(leading: FaceAvatar.of(who), title: who.name, sub: '${who.title}${who.section == null ? '' : ', ${who.section}'}. Asked ${Fmt.ago(request.at, now)}.', onTap: () => context.showPerson(who), trailing: Icon(Icons.chevron_right_rounded, color: context.hues.inkFaint)),
      _Check(who.active, who.active ? 'On the roll, card ${who.cardNo}' : 'Access is paused'),
      _Check(late == 0, late == 0 ? 'No bill is late' : '${Fmt.plural(late, 'bill')} past the day'),
      _Check(books == 0, books == 0 ? 'No library book is late' : '${Fmt.plural(books, 'library book')} late'),
      if (rate != null) _Check(fine, 'Came to ${Fmt.percent(rate)} of classes'),
    ]);
  }
}

class _Check extends StatelessWidget {
  const _Check(this.good, this.text);
  final bool good;
  final String text;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(children: [
        SizedBox(width: 44, child: Icon(good ? Icons.check_circle_rounded : Icons.error_rounded, size: 22, color: good ? h.good : h.warn, semanticLabel: good ? 'In order' : 'Look at this')),
        const SizedBox(width: 12),
        Expanded(child: Text(text, style: T.body)),
      ]),
    );
  }
}
