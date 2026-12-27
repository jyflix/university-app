import '../../../core/core.dart';
import '../../shared/me/help/alert_strip.dart';
import 'book_page.dart';
import 'callers.dart';
import 'gate_ticket.dart';
import 'gate_words.dart';
import 'late.dart';
import 'ledger.dart';
import 'punch_tool.dart';
import 'queue.dart';
import 'read_page.dart';
import 'scene/banyan.dart';
import 'scene/gate_scene.dart';

/// The first tab of the guard: the gate at the present hour. Whoever is next
/// stands at the bar and their pass lies below. Punch it, and the bar goes up.
class GatePage extends StatefulWidget {
  const GatePage({super.key});

  @override
  State<GatePage> createState() => _GatePageState();
}

class _GatePageState extends State<GatePage> {
  final _scroll = PageScroll();

  /// The key of the caller who was called to the bar before their turn.
  String? _picked;

  /// Whoever is on the way through while the bar is up.
  Caller? _passing;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _pass(Caller caller) {
    final campus = context.campus;
    final id = caller.link.id!;
    setState(() => _passing = caller);
    if (_scroll.hasClients && _scroll.offset > 0) {
      context.calm
          ? _scroll.jumpTo(0)
          : _scroll.animateTo(0, duration: Moves.brisk, curve: Moves.ease);
    }
    if (caller.link.kind == LinkKind.visitor) {
      Buzz.thud(context);
      campus.gate.checkIn(id);
    } else if (caller.out) {
      campus.outpass.punchOut(id);
    } else {
      campus.outpass.punchIn(id);
    }
  }

  void _through(Caller c) {
    // Without motion nobody walks, and the headline is already about the next
    // one. So a message says who has passed.
    if (context.calm) {
      final (words, _) = _say(context, c, context.campus.clock.now);
      say(context, '${words.line}. ${words.below}.');
    }
    setState(() {
      _passing = null;
      // Somebody else may have been called up in the meantime.
      if (_picked == c.key) _picked = null;
    });
  }

  /// The picture has room for one at the bar and two behind.
  static const _seen = 3;

  Future<void> _everybody(List<Caller> waiting) async {
    final next = await showQueue(context, waiting);
    if (next != null && mounted) setState(() => _picked = next.key);
  }

  @override
  Widget build(BuildContext context) {
    context.watch<OutpassStore>();
    final gate = context.watch<GateStore>();
    final now = context.watchNow();
    final campus = context.campus;
    final waiting = [
      for (final c in callersNow(campus))
        if (c.key != _passing?.key) c,
    ];
    final first = waiting.indexWhere((c) => c.key == _picked);
    if (first > 0) waiting.insert(0, waiting.removeAt(first));
    final at = _passing ?? waiting.firstOrNull;
    final (words, stuck) = _say(context, at, now);
    final tiny = MediaQuery.sizeOf(context).height < 700;
    final headline = SceneTitle(
      words.line,
      above: tiny ? null : '${University.mainGate}, ${Fmt.time(now)}',
      below: words.below,
      ink: BanyanCrown.ink,
      oneLine: true,
    );
    return SceneHome(
      title: 'Gate',
      height: 438,
      picture: tiny ? 150 : (_short(context) ? 162 : 176),
      controller: _scroll,
      ink: headline.ink,
      headline: headline,
      scene: GateScene(
        clear: SceneTitle.clearOf(context, headline),
        callers: waiting.take(_seen).toList(),
        more: waiting.length - _seen,
        passing: _passing,
        alarm: stuck,
        entry: gate.book.firstOrNull,
        onThrough: _through,
        onPick: (c) {
          Buzz.tap(context);
          setState(() => _picked = c.key);
        },
        onMore: () => _everybody(waiting),
        onRattle: () => say(
          context,
          at == null
              ? 'Nobody is waiting'
              : 'The bar opens when you ${at.paper == Paper.canary ? 'punch the pass' : 'let them in'}',
          icon: Icons.lock_rounded,
        ),
      ),
      children: [
        const AlertStrip(),
        const OutageLine('gate'),
        const SizedBox(height: 10),
        Swap(
          alignment: Alignment.topCenter,
          child: KeyedSubtree(
            key: ValueKey(at?.key),
            child: at == null
                ? const _Quiet()
                : _Next(at, busy: _passing != null, stuck: stuck, onPass: () => _pass(at)),
          ),
        ),
        const _Missing(),
        const SizedBox(height: 14),
        const _Codes(),
        const _OutNow(),
        const _Book(),
      ],
    );
  }

  (({String line, String below}), bool) _say(BuildContext context, Caller? c, DateTime now) {
    final campus = context.campus;
    if (c == null) return ((line: 'The gate is quiet', below: countToday(campus.gate)), false);
    if (c.link.kind == LinkKind.visitor) {
      final v = campus.gate.visitor(c.link.id!);
      if (_passing != null) {
        return (
          (
            line: '${v.short} is in',
            below: '${campus.people.find(v.hostId)?.styled ?? 'The office'} has been told',
          ),
          false,
        );
      }
      return (wordsForGuest(context, v, now), false);
    }
    final p = campus.outpass.byId(c.link.id!);
    final who = campus.people.byId(p.studentId);
    if (_passing != null) {
      return (
        (
          line: c.out ? '${who.first} is off' : '${who.first} is in',
          below: c.out ? dueBack(p, now) : latenessOf(p, now) ?? 'In time',
        ),
        false,
      );
    }
    return (wordsForPass(p, who, now), snagOf(p, who, now) != null || p.lateAt(now));
  }
}

/// The slip of whoever is at the bar, and what lets them through.
class _Next extends StatelessWidget {
  const _Next(this.caller, {required this.busy, required this.stuck, required this.onPass});
  final Caller caller;
  final bool busy;
  final bool stuck;
  final VoidCallback onPass;

  @override
  Widget build(BuildContext context) {
    final campus = context.campus;
    final now = context.watchNow();
    final id = caller.link.id!;
    if (caller.link.kind == LinkKind.visitor) {
      final v = campus.gate.visitor(id);
      return Column(
        children: [
          Press(
            onTap: () => context.openLink(caller.link),
            give: .985,
            child: SlipHero(id: '${LinkKind.visitor}-$id', child: VisitorSlip(v, compact: true)),
          ),
          const SizedBox(height: 14),
          CampusButton(
            'Let ${caller.short} in',
            icon: Icons.door_front_door_rounded,
            onTap: busy ? null : onPass,
          ),
        ],
      );
    }
    final p = campus.outpass.byId(id);
    final who = campus.people.byId(p.studentId);
    final locked = !busy && snagOf(p, who, now) != null, short = _short(context);
    return PunchDesk(
      small: short,
      pass: Press(
        onTap: () => context.openLink(caller.link),
        give: .985,
        hint: 'Opens the whole pass',
        child: GateTicket(p, short: short),
      ),
      idle: busy,
      hole: (slip) => GateTicket.holeOf(context, slip, out: caller.out),
      locked: locked,
      onLocked: () => context.openLink(caller.link),
      onBite: onPass,
      hint: busy
          ? 'Punched. The bar comes down by itself.'
          : locked
          ? 'The punch is locked. Tap the pass to see what helps.'
          : (caller.out
                ? 'Push the punch into the pass, or tap it. The bar opens.'
                : '${stuck ? 'Late, so ${campus.people.persona(Role.warden).first} gets a note. ' : ''}Punch them in.'),
      label: caller.out ? 'Punch ${caller.name} out' : 'Punch ${caller.name} in',
    );
  }
}

/// The punch has to be in sight without scrolling, so the pass says less where
/// the screen is short or the letters are large.
bool _short(BuildContext context) =>
    MediaQuery.sizeOf(context).height < 660 + 130 * MediaQuery.textScalerOf(context).scale(1);

class _Quiet extends StatelessWidget {
  const _Quiet();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Text(
      'Nobody is due in the next half hour. If someone comes up with a pass, type its code or scan it.',
      style: T.body.size(16.5).tint(context.hues.inkSoft),
    ),
  );
}

/// Two ways to find the pass of somebody who is not expected.
class _Codes extends StatelessWidget {
  const _Codes();

  @override
  Widget build(BuildContext context) {
    final type = CampusButton(
      'Type code',
      icon: Icons.dialpad_rounded,
      tone: Tone.quiet,
      onTap: () => context.push(const ReadPage()),
    );
    final scan = CampusButton(
      'Scan pass',
      icon: Icons.qr_code_scanner_rounded,
      tone: Tone.quiet,
      onTap: () => context.push(const ReadPage(scan: true)),
    );
    // Large letters need a line for each.
    if (MediaQuery.textScalerOf(context).scale(10) > 11.5) {
      return Column(children: [type, const SizedBox(height: 10), scan]);
    }
    return Row(
      children: [
        Expanded(child: type),
        const SizedBox(width: 10),
        Expanded(child: scan),
      ],
    );
  }
}

/// The students who were missing when the warden called the roll, each with a
/// button for when they come in.
class _Missing extends StatelessWidget {
  const _Missing();

  @override
  Widget build(BuildContext context) {
    final campus = context.campus, gone = context.watch<HostelStore>().missing;
    void isIn(Person p) {
      Buzz.tap(context);
      final pass = campus.outpass.activeOf(p.id);
      pass != null && pass.status == PassStatus.out
          ? campus.outpass.punchIn(pass.id)
          : campus.gate.log(personId: p.id, into: true);
      say(
        context,
        '${campus.people.persona(Role.warden).first} knows that ${p.first} is back',
        icon: Icons.how_to_reg_rounded,
        paper: Paper.canary,
      );
    }

    return GlideColumn(
      children: [
        if (gone.isNotEmpty) const SectionHead('Not in at roll call'),
        for (final (i, p) in gone.indexed)
          CampusRow(
            key: ValueKey(p.id),
            leading: FaceAvatar.of(p, ring: context.hues.warn),
            title: p.name,
            sub: 'Room ${p.room}',
            trailing: CampusButton(
              'Came in',
              small: true,
              wide: false,
              tone: Tone.quiet,
              onTap: () => isIn(p),
            ),
            onTap: () => context.showPerson(p),
            rule: i < gone.length - 1,
          ),
      ],
    );
  }
}

class _OutNow extends StatelessWidget {
  const _OutNow();

  @override
  Widget build(BuildContext context) {
    final campus = context.campus;
    context.watch<InboxStore>();
    final out = outNow(campus);
    final now = context.watchNow();
    final untold = [
      for (final p in out)
        if (p.lateAt(now) && !campus.wardenKnows(p)) p,
    ];
    final warden = campus.people.persona(Role.warden).first;
    return GlideColumn(
      children: [
        SectionHead(
          'Out on a pass',
          action: untold.isEmpty ? null : 'Tell $warden',
          onAction: () {
            untold.forEach(campus.tellWarden);
            Buzz.tap(context);
            say(
              context,
              '$warden knows about ${untold.length == 1 ? campus.people.byId(untold.first.studentId).first : '${untold.length} people'}',
              icon: Icons.send_rounded,
              paper: Paper.canary,
            );
          },
        ),
        if (out.isEmpty)
          Text('Everyone with a pass is back.', style: T.body.tint(context.hues.inkSoft)),
        for (final (i, p) in out.indexed) OutRow(p, key: ValueKey(p.id), rule: i < out.length - 1),
      ],
    );
  }
}

/// The last lines of the gate book.
class _Book extends StatelessWidget {
  const _Book();

  @override
  Widget build(BuildContext context) {
    final gate = context.watch<GateStore>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHead(
          'Gate book',
          action: 'Whole book',
          onAction: () => context.push(const BookPage()),
        ),
        Text('${countToday(gate)}.', style: T.body.tint(context.hues.inkSoft)),
        const SizedBox(height: 14),
        if (gate.book.isNotEmpty)
          Press(
            onTap: () => context.push(const BookPage()),
            give: .985,
            label: 'Open the gate book',
            child: Ledger(gate.book.take(5).toList()),
          ),
      ],
    );
  }
}
