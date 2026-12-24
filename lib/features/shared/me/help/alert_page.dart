import 'package:flutter/services.dart';

import '../../../../core/core.dart';
import '../ground_edge.dart';
import '../hold_then.dart';
import '../messages/thread_page.dart';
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
      return const CampusPage(title: 'Help', children: [EmptyState(title: 'This call is gone', line: 'The day was started again, and the call for help went with it.')]);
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
    final media = MediaQuery.of(context);
    final now = context.watchNow();
    final hour = now.hour + now.minute / 60;
    final dim = context.hues.dark ? .22 : 0.0;
    final ink = SkyTone.at(hour, dim: dim).ink;
    final me = context.me;
    final people = context.campus.people;
    final who = people.byId(alert.personId);
    final helper = switch (alert.responderId) { final id? => people.byId(id), _ => null };
    final mine = who.id == me.id;
    final (line, below) = _words(who, helper, mine: mine, going: helper?.id == me.id);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayFor(onDark: ink.computeLuminance() > .5),
      child: Scaffold(
        body: Column(children: [
          Expanded(
            child: ListView(padding: EdgeInsets.zero, children: [
              SizedBox(
                height: (media.size.height * .54).clamp(372.0, 470.0),
                child: Stack(children: [
                  Positioned.fill(child: Sky(hour: hour, dim: dim, clouds: 3, horizon: .85, peak: .5, seed: 6)),
                  Positioned.fill(child: AlertScene(alert: alert, status: status, hour: hour)),
                  const GroundEdge(),
                  Positioned(
                    left: Gap.page,
                    right: Gap.page,
                    top: media.padding.top + 58,
                    child: Semantics(liveRegion: true, child: SceneTitle(line, below: below, ink: ink)),
                  ),
                  Positioned(
                    left: 14,
                    top: media.padding.top + 6,
                    child: RoundButton(Icons.arrow_back_rounded, label: 'Back', onTap: () => Navigator.of(context).maybePop(), fill: ink.withValues(alpha: .14), ink: ink),
                  ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(Gap.page, 4, Gap.page, 20),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (status == AlertStatus.open && me.role != Role.security && helper == null) ...[
                    Handoff(to: Role.security, doing: 'to set out', link: AppLink(LinkKind.alert, alert.id)),
                    const SizedBox(height: 6),
                  ],
                  _Told(alert, status, helper: helper),
                ]),
              ),
            ]),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(Gap.page, 8, Gap.page, media.padding.bottom + 14),
            child: _action(context, who, helper, mine: mine),
          ),
        ]),
      ),
    );
  }

  (String, String) _words(Person who, Person? helper, {required bool mine, required bool going}) {
    // Somebody's own words stay their own words.
    final what = alert.what.startsWith('I ') ? '“${alert.what}”' : alert.what;
    final where = '${alert.place}. $what';
    if (status == AlertStatus.resolved) {
      final at = Fmt.time(alert.resolvedAt ?? alert.at);
      return (mine ? 'You are safe' : '${who.first} is safe', 'Closed at $at. The gate can see that.');
    }
    if (status == AlertStatus.responding) {
      if (going) return ('Go to ${who.first}', where);
      return ('${helper?.first ?? 'Help'} is coming', mine ? 'Stay where you are if you can.' : where);
    }
    return mine ? ('Help is called', 'The gate knows you are at ${alert.place}.') : ('${who.first} needs help', where);
  }

  Widget _action(BuildContext context, Person who, Person? helper, {required bool mine}) {
    final me = context.me;
    final safety = context.campus.safety;
    void write(Person p) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ThreadPage(withId: p.id)));
    if (status == AlertStatus.resolved) {
      final to = mine ? helper : who;
      return to == null || to.id == me.id
          ? CampusButton('Close', tone: Tone.quiet, onTap: () => Navigator.of(context).maybePop())
          : CampusButton('Write to ${to.first}', icon: Icons.forum_rounded, tone: Tone.quiet, onTap: () => write(to));
    }
    if (mine) return CampusButton('I am safe now', icon: Icons.favorite_rounded, onTap: () => safety.resolve(alert.id));
    if (status == AlertStatus.open) return CampusButton('I am going there', icon: Icons.directions_run_rounded, onTap: () => safety.respond(alert.id, me.id));
    if (helper?.id == me.id) return HoldThen(label: '${who.first} is safe now', icon: Icons.favorite_rounded, onDone: () => safety.resolve(alert.id));
    return CampusButton('Write to ${who.first}', icon: Icons.forum_rounded, onTap: () => write(who));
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
    final at = Fmt.time(alert.at);
    final rows = [
      (people.persona(Role.security), 'Told at $at'),
      (people.persona(Role.warden), 'Told at $at'),
      (people.persona(Role.health), 'Not told. Ring if someone is hurt'),
    ];
    if (helper case final p? when rows.every((r) => r.$1.id != p.id)) rows.insert(0, (p, ''));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionHead('Who knows', top: 14),
      for (final (i, (p, line)) in rows.indexed)
        CampusRow(
          leading: FaceAvatar.of(p),
          title: p.styled,
          sub: p.id != helper?.id
              ? line
              : status == AlertStatus.responding
                  ? 'On the way'
                  : 'Went to ${people.byId(alert.personId).first}',
          trailing: p.id == context.me.id ? null : RoundButton(Icons.call_rounded, label: 'Call ${p.styled}', onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CallPage(p)))),
          rule: i < rows.length - 1,
        ),
    ]);
  }
}
