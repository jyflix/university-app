import '../../../core/core.dart';
import 'alert_plan.dart';

/// The Rounds tab while an SOS is open: the alert takes the place of the round.
class AlertHome extends StatelessWidget {
  const AlertHome(this.alert, {super.key, this.more = 0});
  final SosAlert alert;

  /// How many other alerts are open.
  final int more;

  @override
  Widget build(BuildContext context) {
    final headline = _headline(context, alert);
    return SceneHome(
      title: 'SOS',
      height: 455,
      ink: headline.ink,
      headline: headline,
      scene: AlertPlan(alert: alert, clear: SceneTitle.clearOf(context, headline)),
      children: [
        const SizedBox(height: 14),
        _Act(alert),
        const SizedBox(height: 22),
        ..._facts(context, alert),
        if (more > 0) ...[
          const SizedBox(height: 18),
          Text(
            '${Fmt.plural(more, 'more alert')} after this one.',
            style: T.body.tint(context.hues.inkSoft),
          ),
        ],
      ],
    );
  }
}

/// The page of one SOS, whether it is still open or was dealt with long ago.
class AlertPage extends StatelessWidget {
  const AlertPage(this.id, {super.key});
  final String id;

  @override
  Widget build(BuildContext context) {
    final alert = context.watch<SafetyStore>().alerts.where((a) => a.id == id).firstOrNull;
    if (alert == null) {
      return const GonePage(
        title: 'SOS',
        line: 'This alert is not in the list any more.',
        action: 'Back to the gate',
        link: AppLink(LinkKind.outpass),
      );
    }
    final headline = _headline(context, alert);
    return ScenePage(
      title: 'SOS',
      height: 440,
      picture: 220,
      ink: headline.ink,
      headline: headline,
      scene: (context, clear) => AlertPlan(alert: alert, clear: clear),
      footer: alert.status == AlertStatus.resolved ? null : _Act(alert),
      children: [const SizedBox(height: 14), ..._facts(context, alert)],
    );
  }
}

SceneTitle _headline(BuildContext context, SosAlert a) {
  final who = context.campus.people.byId(a.personId);
  final now = context.watchNow();
  final helper = context.campus.people.find(a.responderId);
  final short = MediaQuery.sizeOf(context).height < 740;
  final since = '${a.place}, ${Fmt.ago(a.at, now)}';
  return SceneTitle(
    switch (a.status) {
      AlertStatus.open => '${who.first} needs help',
      AlertStatus.responding =>
        helper?.id == context.me.id
            ? 'You are on the way'
            : '${helper?.first ?? 'Help'} is on the way',
      AlertStatus.resolved => '${who.first} is safe',
    },
    above: short
        ? null
        : (a.status == AlertStatus.resolved ? 'SOS, ${Fmt.dayIn(a.at, now)}' : 'SOS'),
    below: since,
    ink: const Color(0xFFFFF4E2),
    size: 31,
  );
}

List<Widget> _facts(BuildContext context, SosAlert a) {
  final who = context.campus.people.byId(a.personId);
  final h = context.hues;
  final place = AlertPlan.placeOf(a.place);
  final body = [
    if (who.blood != null) 'Blood group ${who.blood}',
    if (who.allergies.isNotEmpty) 'allergic to ${who.allergies.join(' and ').toLowerCase()}',
  ].join(', ');
  return [
    Row(
      children: [
        Press(
          onTap: () => context.showPerson(who),
          label: who.name,
          child: FaceAvatar.of(who, size: 96, radius: 24),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(who.styled, style: T.title.size(22)),
              const SizedBox(height: 3),
              Text(
                a.what,
                style: T.lead.tint(a.status == AlertStatus.resolved ? h.inkSoft : h.bad),
              ),
              Text(
                who.room == null ? who.title : '${who.title}, room ${who.room}',
                style: T.small.tint(h.inkSoft),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        RoundButton(
          Icons.call_rounded,
          label: 'Call ${who.name}',
          size: 52,
          onTap: () => context.call(who),
        ),
      ],
    ),
    const SizedBox(height: 12),
    if (body.isNotEmpty)
      CampusRow(
        leading: SizedBox(width: 34, child: Icon(Icons.bloodtype_rounded, color: h.bad)),
        title: body,
        pad: 11,
      ),
    CampusRow(
      leading: SizedBox(width: 34, child: Icon(Icons.place_rounded, color: h.bloomText)),
      title: a.place,
      sub: place == null && a.status != AlertStatus.resolved
          ? 'This is not on the plan. Call ${who.first} and ask for the way.'
          : 'The place the phone gave, at ${Fmt.time(a.at)}',
      onTap: place == null ? null : () => context.openLink(AppLink(LinkKind.map, place.id)),
      trailing: place == null ? null : Icon(Icons.chevron_right_rounded, color: h.inkFaint),
      pad: 11,
      rule: false,
    ),
    if (a.resolvedAt case final done?)
      Text(
        'It was over after ${Fmt.span(done.difference(a.at))}.${a.responderId == null ? '' : ' ${context.campus.people.byId(a.responderId!).name} went there.'}',
        style: T.body.tint(h.inkSoft),
      ),
  ];
}

/// The buttons of an alert: first to set out, then to say that it is over, and
/// always one to call the doctor.
class _Act extends StatelessWidget {
  const _Act(this.alert);
  final SosAlert alert;

  @override
  Widget build(BuildContext context) {
    final safety = context.campus.safety;
    final doctor = context.campus.people.persona(Role.health),
        who = context.campus.people.byId(alert.personId);
    final h = context.hues;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Swap(
          alignment: Alignment.center,
          child: alert.status == AlertStatus.open
              ? CampusButton(
                  'I am on my way',
                  key: const ValueKey('go'),
                  icon: Icons.directions_run_rounded,
                  tone: Tone.bad,
                  onTap: () {
                    Buzz.thud(context);
                    safety.respond(alert.id, context.me.id);
                  },
                )
              : HoldButton(
                  key: const ValueKey('done'),
                  label: '${who.first} is safe now',
                  icon: Icons.task_alt_rounded,
                  color: h.good,
                  ink: Hues.on(h.good),
                  onDone: () {
                    safety.resolve(alert.id, by: context.me.id);
                    say(
                      context,
                      '${who.first} is safe. Well done.',
                      icon: Icons.task_alt_rounded,
                      paper: Paper.mint,
                    );
                  },
                ),
        ),
        const SizedBox(height: 8),
        CampusButton(
          'Call ${doctor.styled}',
          icon: Icons.medical_services_rounded,
          tone: Tone.quiet,
          onTap: () => context.call(doctor),
        ),
      ],
    );
  }
}
