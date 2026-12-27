import '../../../core/core.dart';
import '../gate/callers.dart';
import '../gate/gate_words.dart';
import '../gate/scene/banyan.dart';
import '../gate/scene/gate_scene.dart';

/// One guest at the gate: let them in, see them out, or turn them away.
class GuestPage extends StatefulWidget {
  const GuestPage(this.id, {super.key});
  final String id;

  @override
  State<GuestPage> createState() => _GuestPageState();
}

class _GuestPageState extends State<GuestPage> {
  final _scroll = PageScroll();
  Caller? _passing;
  Caller? _away;

  /// Whether the pass comes out of the printer. It does so once, right after the
  /// guest is let in.
  bool _print = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _pass(Visitor v) {
    final caller = Caller.guest(v);
    setState(() {
      _passing = caller;
      _print = !caller.out;
    });
    if (_scroll.hasClients) {
      _scroll.animateTo(
        0,
        duration:
            context.motion(const Duration(milliseconds: 380)) + const Duration(milliseconds: 1),
        curve: Moves.ease,
      );
    }
    Buzz.thud(context);
    caller.out ? context.campus.gate.checkOut(v.id) : context.campus.gate.checkIn(v.id);
  }

  Future<void> _turnAway(Visitor v, Person host) async {
    final gate = context.campus.gate;
    final caller = Caller.guest(v);
    final yes = await confirm(
      context,
      title: 'Turn ${v.short} away?',
      line:
          'The bar stays down and the pass is no longer good. ${v.welcome == false ? '${host.first} does not expect them.' : 'Call ${host.first} first if you are not sure.'}',
      yes: 'Turn away',
      no: 'Keep waiting',
    );
    if (!yes || !mounted) return;
    setState(() => _away = caller);
    gate.turnAway(v.id);
  }

  @override
  Widget build(BuildContext context) {
    final gate = context.watch<GateStore>();
    final now = context.watchNow();
    final v = gate.visitors.where((v) => v.id == widget.id).firstOrNull;
    if (v == null) {
      return const GonePage(
        title: 'Visitor',
        line: 'This pass was taken back.',
        action: 'See all visitors',
        link: AppLink(LinkKind.visitor),
      );
    }
    final host = context.campus.people.find(v.hostId) ?? context.campus.people.persona(Role.admin);
    final words = wordsForGuest(context, v, now);
    // On the smallest phones the pass itself comes up sooner.
    final tiny = MediaQuery.sizeOf(context).height < 700;
    final headline = SceneTitle(
      words.line,
      above: tiny ? null : 'Visitor ${v.code}',
      below: words.below,
      ink: BanyanCrown.ink,
      oneLine: true,
    );
    final caller = Caller.guest(v);
    final waits = v.status == VisitorStatus.expected || v.status == VisitorStatus.inside;
    return ScenePage(
      title: v.name,
      height: 430,
      picture: tiny ? 150 : 200,
      ink: BanyanCrown.ink,
      headline: headline,
      controller: _scroll,
      scene: (context, clear) => GateScene(
        clear: clear,
        callers: [if (_passing == null && _away == null && waits) caller],
        passing: _passing,
        sentAway: _away,
        alarm: v.status == VisitorStatus.turnedAway,
        onThrough: (_) => setState(() => _passing = null),
        onRattle: () => say(
          context,
          'The bar opens when you let them ${caller.out ? 'out' : 'in'}',
          icon: Icons.lock_rounded,
        ),
      ),
      footer: switch (v.status) {
        _ when _passing != null => CampusButton(
          _passing!.out ? 'The bar is up' : 'Printing the pass',
          onTap: null,
        ),
        VisitorStatus.expected when v.welcome == false => CampusButton(
          'Turn away',
          icon: Icons.block_rounded,
          onTap: () => _turnAway(v, host),
        ),
        VisitorStatus.expected => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CampusButton(
              'Let ${v.short} in',
              icon: Icons.door_front_door_rounded,
              onTap: () => _pass(v),
            ),
            const SizedBox(height: 6),
            CampusButton('Turn away', tone: Tone.ghost, onTap: () => _turnAway(v, host)),
          ],
        ),
        VisitorStatus.inside => CampusButton(
          'See ${v.short} out',
          icon: Icons.logout_rounded,
          onTap: () => _pass(v),
        ),
        _ => null,
      },
      children: [
        const SizedBox(height: 18),
        if (_print)
          PrintOut(child: VisitorSlip(v))
        else
          SlipHero(id: '${LinkKind.visitor}-${v.id}', child: VisitorSlip(v)),
        const SizedBox(height: 14),
        if (v.status == VisitorStatus.expected && v.asked && v.welcome == null)
          if (Cast.roleOf(v.hostId) case final host?) ...[
            Handoff(to: host, doing: 'to say yes or no', link: AppLink(LinkKind.visitor, v.id)),
            const SizedBox(height: 14),
          ],
        CampusRow(
          leading: FaceAvatar.of(host),
          title: host.styled,
          sub: switch (v.status) {
            VisitorStatus.expected when v.asked => switch (v.welcome) {
              null => 'Has not answered yet',
              true => 'Says yes, let them in',
              false => 'Says no, turn them away',
            },
            VisitorStatus.expected => 'Expects them ${Fmt.dayTimeIn(v.expectedAt, now)}',
            VisitorStatus.inside => 'Is meeting them',
            _ => 'Has been told',
          },
          trailing: RoundButton(
            Icons.call_rounded,
            label: 'Call ${host.name}',
            onTap: () => context.call(host),
          ),
          onTap: () => context.showPerson(host),
        ),
        CampusRow(
          leading: SizedBox(
            width: 44,
            child: Icon(Icons.phone_iphone_rounded, color: context.hues.inkSoft),
          ),
          title: v.phone,
          sub: v.sent ? '${v.short} has the pass on the phone' : 'The pass is on paper only',
          rule: false,
        ),
      ],
    );
  }
}
