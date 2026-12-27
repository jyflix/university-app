import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import '../../../core/core.dart';
import '../kite/ward_day.dart';
import 'pass_paper.dart';
import 'pen_ink.dart';

/// Read the pass, sign it with a finger, and see it off to the warden.
class SignPage extends StatefulWidget {
  const SignPage(this.pass, {super.key});
  final Outpass pass;

  @override
  State<SignPage> createState() => _SignPageState();
}

class _SignPageState extends State<SignPage> with TickerProviderStateMixin {
  late final _dry = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));
  late final _fly = AnimationController(vsync: this, duration: const Duration(milliseconds: 1050));
  final _ink = PenInk();
  final _slip = GlobalKey();
  final _face = GlobalKey();
  final _line = GlobalKey();
  final _scroll = PageScroll();
  Timer? _wait;
  Offset _goal = const Offset(0, -400);

  /// Sunil asked for the name to be written instead of signing.
  bool _auto = false;
  bool _written = false;
  bool _sent = false;

  @override
  void initState() {
    super.initState();
    _ink.addListener(_inked);
    // On a small phone the line to sign on is below the fold.
    _wait = Timer(const Duration(milliseconds: 900), _reveal);
  }

  void _reveal() {
    final line = _line.currentContext;
    if (!mounted || line == null || !line.mounted || !_ink.blank) return;
    Scrollable.ensureVisible(
      line,
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      duration: context.motion(const Duration(milliseconds: 420)),
      curve: Curves.easeOutCubic,
    );
  }

  bool _wasSigned = false;
  bool _wasBlank = true;

  void _inked() {
    if (_ink.signed == _wasSigned && _ink.blank == _wasBlank) return;
    setState(() => (_wasSigned = _ink.signed, _wasBlank = _ink.blank));
  }

  @override
  void dispose() {
    _wait?.cancel();
    _dry.dispose();
    _fly.dispose();
    _scroll.dispose();
    _ink.dispose();
    super.dispose();
  }

  bool get _ready => _auto ? _written : _ink.signed;

  void _again() {
    Buzz.tick(context);
    _ink.clear();
    setState(() => (_auto = false, _written = false));
  }

  Future<void> _sign() async {
    if (_sent || !_ready) return;
    final store = context.campus.outpass, id = widget.pass.id;
    final written = _auto ? null : _ink.strokes;
    setState(() => _sent = true);
    Buzz.tap(context);
    if (!context.calm) await _send();
    // Signed is signed, also when the page was left before the slip was off.
    store.consent(id, ink: written);
  }

  /// The ink dries, then the slip flies to the warden.
  Future<void> _send() async {
    await _dry.forward().orCancel.catchError((_) {});
    if (!mounted) return;
    if (_scroll.hasClients && _scroll.offset > 0) {
      await _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeInOut,
      );
    }
    if (!mounted) return;
    final from = _slip.currentContext?.findRenderObject() as RenderBox?,
        face = _face.currentContext?.findRenderObject() as RenderBox?;
    // Somebody has scrolled on meanwhile.
    if (from == null || face == null) return;
    _goal =
        face.localToGlobal(face.size.center(Offset.zero)) -
        from.localToGlobal(from.size.center(Offset.zero));
    Buzz.thud(context);
    await _fly.forward().orCancel.catchError((_) {});
  }

  Future<void> _refuse() async {
    final store = context.campus.outpass;
    final reason = await askWhy(
      context,
      title: 'Not this time',
      lead: '${context.ward.first} will read your reason.',
      usual: const [
        'Exams are close',
        'Too many nights away',
        'I will come to campus instead',
        'Let us talk first',
      ],
      send: 'Send it back',
    );
    if (reason != null) store.decline(widget.pass.id, by: Role.guardian, reason: reason);
  }

  @override
  Widget build(BuildContext context) {
    final warden = context.campus.people.persona(Role.warden);
    return CampusPage(
      title: '${context.ward.first} asks to go out',
      controller: _scroll,
      footer: Swap(
        child: _ready || _sent
            ? CampusButton('Sign', icon: Icons.draw_rounded, busy: _sent, onTap: _sign)
            : Row(
                key: const ValueKey('ask'),
                children: [
                  Expanded(
                    child: CampusButton('Not this time', tone: Tone.ghost, onTap: _refuse),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: CampusButton(
                      'Sign for me',
                      tone: Tone.quiet,
                      onTap: _auto ? null : () => setState(() => _auto = true),
                    ),
                  ),
                ],
              ),
      ),
      children: [
        Row(
          children: [
            AnimatedBuilder(
              animation: _fly,
              builder: (_, child) => Transform.scale(
                scale: 1 + .24 * math.sin(math.pi * ((_fly.value - .86) / .14).clamp(0.0, 1.0)),
                child: child,
              ),
              child: FaceAvatar.of(warden, key: _face, size: 38),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Text(
                '${warden.styled} stamps it after\u00A0you',
                style: T.body.weight(540).tint(context.hues.inkSoft),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        AnimatedBuilder(
          animation: _fly,
          // Once it is on its way, the slip of the next page is the one that flies between pages.
          child: HeroMode(
            enabled: !_sent,
            child: KeyedSubtree(key: _slip, child: _paper(context)),
          ),
          builder: (context, child) {
            final t = _fly.value;
            final up = Curves.easeOut.transform((t / .26).clamp(0, 1));
            final go = Curves.easeInCubic.transform(((t - .24) / .7).clamp(0, 1));
            return Transform.translate(
              offset: Offset(
                _goal.dx * go + math.sin(go * math.pi) * 54,
                -14 * up * (1 - go) + _goal.dy * go,
              ),
              child: Transform.rotate(
                angle: -.045 * up + go * .5,
                child: Transform.scale(
                  scale: lerpDouble(1 + .025 * up, .07, go),
                  child: Opacity(opacity: 1 - ((go - .88) / .12).clamp(0.0, 1.0), child: child),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 20),
        AnimatedOpacity(
          opacity: _sent ? 0 : 1,
          duration: context.motion(Moves.brisk),
          child: _Clashes(widget.pass),
        ),
      ],
    );
  }

  Widget _paper(BuildContext context) => SlipHero(
    id: '${LinkKind.outpass}-${widget.pass.id}',
    child: Slip(
      paper: Paper.canary,
      bottom: SlipEdge.cut,
      padding: Slip.small,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PassFields(widget.pass),
          const SizedBox(height: 16),
          SignLine(
            key: _line,
            ink: _ink,
            dry: _dry,
            name: context.me.name,
            auto: _auto,
            enabled: !_sent,
            onAuto: () => setState(() => _written = true),
          ),
          SizedBox(
            height: 44,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Guardian, ${context.me.name}',
                    style: T.small.tint(Hues.slipInkSoft),
                  ),
                ),
                if ((!_ink.blank || _written) && !_sent)
                  Press(
                    onTap: _again,
                    give: .94,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 12, 0, 12),
                      child: Text('Start again', style: T.label.tint(Hues.stampInk)),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// What the trip would cost in classes, so nobody has to look it up.
class _Clashes extends StatelessWidget {
  const _Clashes(this.pass);
  final Outpass pass;

  @override
  Widget build(BuildContext context) {
    final table = context.watch<TimetableStore>();
    final now = context.watchNow();
    final section = context.ward.section;
    final missed = <ClassSession>[
      if (section != null)
        for (
          var d = dateOnly(pass.leaveAt);
          !d.isAfter(pass.backBy);
          d = DateTime(d.year, d.month, d.day + 1)
        )
          for (final s in table.sectionDay(section, d))
            if (!s.cancelled && s.end.isAfter(pass.leaveAt) && s.start.isBefore(pass.backBy)) s,
    ];
    final nights = daysBetween(pass.leaveAt, pass.backBy);
    final away = nights == 0 ? 'Back the same day' : '${Fmt.plural(nights, 'night')} away';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          missed.isEmpty
              ? '$away. No\u00A0classes\u00A0missed'
              : '$away. ${missed.length}\u00A0${missed.length == 1 ? 'class' : 'classes'}\u00A0missed',
          style: T.heading,
        ),
        const SizedBox(height: 4),
        Text(
          missed.isEmpty
              ? 'Nothing on the timetable falls inside this trip.'
              : '${Fmt.list([for (final s in missed.take(3)) '${s.course.name} ${Fmt.at(s.start, now)}', if (missed.length > 3) '${missed.length - 3} more'])}.',
          style: T.body.tint(context.hues.inkSoft),
        ),
        const SizedBox(height: 4),
        Text(
          'Asked ${Fmt.dayTimeIn(pass.requestedAt, now)}.',
          style: T.body.tint(context.hues.inkSoft),
        ),
      ],
    );
  }
}
