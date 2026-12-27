import '../../../core/core.dart';
import 'callers.dart';
import 'gate_ticket.dart';
import 'gate_words.dart';
import 'late.dart';
import 'punch_tool.dart';
import 'scene/banyan.dart';
import 'scene/gate_scene.dart';

/// One outpass at the gate: compare the face, check the signature and the
/// stamp, and punch it.
class PassPage extends StatefulWidget {
  const PassPage(this.id, {super.key, this.here = false});
  final String id;

  /// Whether the student is known to stand at the bar, because their code was
  /// just read.
  final bool here;

  @override
  State<PassPage> createState() => _PassPageState();
}

class _PassPageState extends State<PassPage> {
  final _desk = GlobalKey<PunchDeskState>();
  final _scroll = PageScroll();
  Caller? _passing;
  late bool _here =
      widget.here ||
      callersNow(context.campus).any((c) => c.link.id == widget.id) ||
      context.campus.outpass.all.any((p) => p.id == widget.id && p.status != PassStatus.out);

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _punch(Outpass p, Caller caller) {
    final campus = context.campus;
    setState(() => _passing = caller);
    _scroll.animateTo(
      0,
      duration: context.motion(const Duration(milliseconds: 420)) + const Duration(milliseconds: 1),
      curve: Moves.ease,
    );
    caller.out ? campus.outpass.punchOut(p.id) : campus.outpass.punchIn(p.id);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<OutpassStore>();
    final now = context.watchNow();
    final campus = context.campus;
    final p = store.all.where((p) => p.id == widget.id).firstOrNull;
    if (p == null) {
      return const GonePage(
        title: 'Outpass',
        line: 'This pass is not in the book any more.',
        action: 'Back to the gate',
        link: AppLink(LinkKind.outpass),
      );
    }
    final who = campus.people.byId(p.studentId);
    final caller = Caller.pass(p, who);
    final snag = snagOf(p, who, now);
    final going = p.status == PassStatus.approved, coming = p.status == PassStatus.out;
    // Once they are back, or the pass was cancelled, nobody is at the bar.
    final there =
        _here &&
        _passing == null &&
        p.status != PassStatus.returned &&
        p.status != PassStatus.cancelled;
    final gone = p.status == PassStatus.out && !_here;
    final words = _passing == null
        ? wordsForPass(p, who, now, here: _here)
        : (
            line: _passing!.out ? '${who.first} is off' : '${who.first} is in',
            below: _passing!.out ? dueBack(p, now) : latenessOf(p, now) ?? 'In time',
          );
    // On the smallest phones the face to compare comes up sooner.
    final tiny = MediaQuery.sizeOf(context).height < 700;
    final headline = SceneTitle(
      words.line,
      above: tiny ? null : 'Outpass ${p.code}',
      below: words.below,
      ink: BanyanCrown.ink,
      oneLine: true,
    );
    final late = coming && p.lateAt(now);
    final early = going && snag != null && now.isBefore(p.leaveAt);
    return ScenePage(
      title: who.name,
      height: 430,
      picture: tiny ? 150 : 200,
      ink: BanyanCrown.ink,
      headline: headline,
      controller: _scroll,
      scene: (context, clear) => GateScene(
        clear: clear,
        callers: [if (there) caller],
        passing: _passing,
        alarm: _passing == null && (snag != null && p.status != PassStatus.cancelled || late),
        onThrough: (c) => setState(() {
          _passing = null;
          _here = false;
        }),
        onRattle: () =>
            say(context, 'The bar opens when you punch the pass', icon: Icons.lock_rounded),
      ),
      footer: _footer(context, p, who, caller, snag: snag, early: early, gone: gone),
      children: [
        const SizedBox(height: 16),
        _Compare(who),
        const SizedBox(height: 20),
        PunchDesk(
          key: _desk,
          pass: OutpassSlip(p),
          idle: _passing != null,
          hole: _passing == null && (!(going || coming) || gone)
              ? null
              : (slip) => GateTicket.holeOf(context, slip, out: _passing?.out ?? going, foot: 16),
          locked: _passing == null && snag != null,
          onLocked: () => say(context, snag!.why, icon: Icons.lock_rounded, paper: Paper.canary),
          onBite: () => _punch(p, caller),
          hint: _passing != null
              ? 'Punched. The bar comes down by itself.'
              : snag != null
              ? 'The punch stays locked until the pass is good.'
              : 'Push it into the pass, or tap it. The bar opens.',
          label: going ? 'Punch ${who.name} out' : 'Punch ${who.name} in',
        ),
        ..._more(context, p, who, late: late),
      ],
    );
  }

  Widget? _footer(
    BuildContext context,
    Outpass p,
    Person who,
    Caller caller, {
    required Snag? snag,
    required bool early,
    required bool gone,
  }) {
    final campus = context.campus;
    final warden = campus.people.persona(Role.warden);
    if (_passing != null) {
      return CampusButton(caller.out ? 'Punched' : 'The bar is up', onTap: null);
    }
    if (early) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CampusButton(
            'Ask ${warden.first} on the phone',
            icon: Icons.call_rounded,
            onTap: () => context.call(warden),
          ),
          const SizedBox(height: 10),
          HoldButton(
            label: 'Hold to let ${who.first} out early',
            icon: Icons.lock_open_rounded,
            color: context.hues.well,
            ink: context.hues.ink,
            onDone: () => _punch(p, caller),
          ),
        ],
      );
    }
    if (snag != null) {
      return switch (p.status) {
        PassStatus.requested => null,
        PassStatus.consented => null,
        PassStatus.approved => CampusButton(
          'Tell ${who.first} on the phone',
          icon: Icons.call_rounded,
          onTap: () => context.call(who),
        ),
        _ => CampusButton(
          'Back to the gate',
          tone: Tone.quiet,
          onTap: () => Navigator.of(context).maybePop(),
        ),
      };
    }
    if (gone) {
      return CampusButton(
        '${who.first} is here now',
        icon: Icons.directions_walk_rounded,
        onTap: () => setState(() => _here = true),
      );
    }
    if (p.status == PassStatus.approved || p.status == PassStatus.out) {
      return CampusButton(
        p.status == PassStatus.approved ? 'Punch out and open' : 'Punch in and open',
        icon: Icons.sensor_door_rounded,
        onTap: () => _desk.currentState?.punch(),
      );
    }
    return CampusButton(
      'Back to the gate',
      tone: Tone.quiet,
      onTap: () => Navigator.of(context).maybePop(),
    );
  }

  List<Widget> _more(BuildContext context, Outpass p, Person who, {required bool late}) {
    final campus = context.campus;
    context.watch<InboxStore>();
    final warden = campus.people.persona(Role.warden).first;
    final next = switch (p.status) {
      PassStatus.requested when who.guardianId == Cast.guardian => Handoff(
        to: Role.guardian,
        doing: 'to sign it',
        link: AppLink(LinkKind.outpass, p.id),
      ),
      PassStatus.consented => Handoff(
        to: Role.warden,
        doing: 'to stamp it',
        link: AppLink(LinkKind.outpass, p.id),
      ),
      _ => null,
    };
    return [
      if (next != null) ...[const SizedBox(height: 18), next],
      if (late) ...[
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: CampusButton(
                'Call ${who.first}',
                icon: Icons.call_rounded,
                tone: Tone.quiet,
                onTap: () => context.call(who),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: campus.wardenKnows(p)
                  ? Center(child: Text('$warden knows', style: T.label.tint(context.hues.inkSoft)))
                  : CampusButton(
                      'Tell $warden',
                      icon: Icons.send_rounded,
                      tone: Tone.quiet,
                      onTap: () {
                        campus.tellWarden(p);
                        say(
                          context,
                          '$warden knows about ${who.first}',
                          icon: Icons.send_rounded,
                          paper: Paper.canary,
                        );
                      },
                    ),
            ),
          ],
        ),
      ],
    ];
  }
}

/// The face, large enough to compare with the one in front of you.
class _Compare extends StatelessWidget {
  const _Compare(this.who);
  final Person who;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    return Press(
      onTap: () => context.showPerson(who),
      give: .985,
      child: Row(
        children: [
          FaceAvatar.of(who, size: 122, radius: 26),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Is this ${who.first}?', style: T.small.tint(h.inkSoft)),
                const SizedBox(height: 3),
                Text(who.name, style: T.title.size(23)),
                const SizedBox(height: 5),
                Text(who.title, style: T.small.tint(h.inkSoft)),
                Text('Card ${who.cardNo}', style: T.small.tint(h.inkSoft)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
