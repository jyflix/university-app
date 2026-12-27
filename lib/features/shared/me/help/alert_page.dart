import '../../../../core/core.dart';
import 'alert_scene.dart';
import 'call_page.dart';

/// One call for help, for whoever raised it and for everyone who was told.
class AlertPage extends StatelessWidget {
  const AlertPage({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context) {
    final safety = context.watch<SafetyStore>();
    final alert = safety.alerts.where((a) => a.id == id).firstOrNull;
    if (alert == null) {
      return const CampusPage(
        title: 'Help',
        children: [
          EmptyState(
            title: 'This call is gone',
            line: 'The day was started again, and the call for help went with it.',
          ),
        ],
      );
    }
    return _AlertView(alert, alert.status);
  }
}

class _AlertView extends StatelessWidget {
  const _AlertView(this.alert, this.status);
  final SosAlert alert;
  final AlertStatus status;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final hour = now.hour + now.minute / 60;
    final dim = context.hues.dark ? .22 : 0.0;
    final sky = SkyTone.at(hour, dim: dim);
    final me = context.me;
    final people = context.campus.people;
    final who = people.byId(alert.personId);
    final helper = switch (alert.responderId) {
      final id? => people.byId(id),
      _ => null,
    };
    final mine = who.id == me.id;
    final (line, below) = _words(who, helper, now, mine: mine, going: helper?.id == me.id);
    final title = SceneTitle(line, below: below, ink: sky.ink);
    return ScenePage(
      title: line,
      headline: SceneHeadline(
        like: title,
        child: Semantics(
          liveRegion: true,
          child: Swap(
            child: KeyedSubtree(key: ValueKey(line), child: title),
          ),
        ),
      ),
      ink: sky.barInk,
      height: 456,
      picture: 214,
      scene: (context, clear) => Stack(
        fit: StackFit.expand,
        children: [
          Sky(hour: hour, dim: dim, clouds: 3, horizon: .85, peak: .5),
          // The scene is painted less dark than the sky, so that people and houses
          // can still be seen at night.
          AlertScene(
            alert: alert,
            status: status,
            hour: hour,
            tone: SkyTone(sky.top, sky.middle, sky.low, sky.night * .62, glow: sky.glow),
            clear: clear,
          ),
        ],
      ),
      footer: _action(context, who, helper, mine: mine),
      children: [
        if (_turn(helper) case final role? when role != me.role) ...[
          Handoff(
            to: role,
            doing: helper == null ? 'to set out' : 'to reach ${mine ? 'you' : who.first}',
            link: AppLink(LinkKind.alert, alert.id),
          ),
          const SizedBox(height: 6),
        ],
        _Told(alert, status, helper: helper),
      ],
    );
  }

  /// The role that has to act next, or null once the call is closed.
  Role? _turn(Person? helper) => switch (status) {
    AlertStatus.open => Role.security,
    AlertStatus.responding => Cast.roleOf(helper?.id),
    AlertStatus.resolved => null,
  };

  (String, String) _words(
    Person who,
    Person? helper,
    DateTime now, {
    required bool mine,
    required bool going,
  }) {
    // What is said in the first person is quoted.
    final what = alert.what.startsWith('I ') ? '“${alert.what}”' : alert.what;
    final where = '${alert.place}. $what';
    if (status == AlertStatus.resolved) {
      final at = Fmt.at(alert.resolvedAt ?? alert.at, now);
      return (
        mine ? 'You are safe' : '${who.first} is safe',
        'Closed $at. Everyone who was told knows.',
      );
    }
    if (status == AlertStatus.responding) {
      if (going) return ('Go to ${who.first}', where);
      return (
        '${helper?.first ?? 'Help'} is on the way',
        mine ? 'Stay where you are if you can.' : where,
      );
    }
    return mine
        ? ('Help is called', 'The gate knows you are at ${alert.place}.')
        : ('${who.first} needs help', where);
  }

  Widget _action(BuildContext context, Person who, Person? helper, {required bool mine}) {
    final me = context.me;
    final safety = context.campus.safety;
    if (status == AlertStatus.resolved) {
      final to = mine ? helper : who;
      return to == null || to.id == me.id
          ? CampusButton('Close', tone: Tone.quiet, onTap: () => Navigator.of(context).maybePop())
          : CampusButton(
              'Write to ${to.first}',
              icon: Icons.forum_rounded,
              tone: Tone.quiet,
              onTap: () => context.writeTo(to),
            );
    }
    if (mine) {
      return CampusButton(
        'I am safe now',
        icon: Icons.favorite_rounded,
        onTap: () => safety.resolve(alert.id, by: me.id),
      );
    }
    if (status == AlertStatus.open) {
      return CampusButton(
        'I am on my way',
        icon: Icons.directions_run_rounded,
        onTap: () => safety.respond(alert.id, me.id),
      );
    }
    if (helper?.id == me.id) {
      return HoldButton(
        label: '${who.first} is safe now',
        icon: Icons.favorite_rounded,
        onDone: () => safety.resolve(alert.id, by: me.id),
      );
    }
    return CampusButton(
      'Write to ${who.first}',
      icon: Icons.forum_rounded,
      onTap: () => context.writeTo(who),
    );
  }
}

/// Everyone who knows, what they are doing about it, and a way to ring them.
class _Told extends StatelessWidget {
  const _Told(this.alert, this.status, {required this.helper});
  final SosAlert alert;
  final AlertStatus status;
  final Person? helper;

  @override
  Widget build(BuildContext context) {
    final people = context.campus.people;
    final told = context.campus.safety.helpersOf(alert.personId);
    final rows = [if (helper case final p? when !told.contains(p)) p, ...told];
    return GlideColumn(
      children: [
        const SectionHead('Who knows', top: 14),
        for (final (i, p) in rows.indexed)
          CampusRow(
            key: ValueKey(p.id),
            leading: FaceAvatar.of(p),
            title: p.styled,
            sub: p.id != helper?.id
                ? 'Told ${Fmt.at(alert.at, context.watchNow())}'
                : status == AlertStatus.responding
                ? 'On the way'
                : 'Went to ${people.byId(alert.personId).first}',
            trailing: p.id == context.me.id
                ? null
                : RoundButton(
                    Icons.call_rounded,
                    label: 'Call ${p.styled}',
                    onTap: () =>
                        Navigator.of(context)
                            .push(MaterialPageRoute<void>(builder: (_) => CallPage(p))),
                  ),
            rule: i < rows.length - 1,
          ),
      ],
    );
  }
}
