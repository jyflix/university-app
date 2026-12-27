import '../../../core/core.dart';
import 'gate_words.dart';

/// Everyone out on a pass, the late ones first, then by when they are due.
List<Outpass> outNow(Campus campus) =>
    campus.outpass.withStatus(PassStatus.out)..sort((a, b) => a.backBy.compareTo(b.backBy));

/// Tells the warden that a student has not come back, and knows whether that
/// message was sent already.
extension LateNews on Campus {
  String _title(Outpass p) => '${people.byId(p.studentId).name} is not back';

  bool wardenKnows(Outpass p) => inbox
      .of(Cast.warden)
      .any((i) => i.title == _title(p) && i.link == AppLink(LinkKind.outpass, p.id));

  void tellWarden(Outpass p) => inbox.sendRole(
    Role.warden,
    glyph: InboxGlyph.pass,
    title: _title(p),
    body:
        'Due ${Fmt.at(p.backBy, clock.now)}, was in ${p.destination}. ${University.mainGate} is watching for them.',
    link: AppLink(LinkKind.outpass, p.id),
  );
}

/// The row of a student who is out: who, and until when.
class OutRow extends StatelessWidget {
  const OutRow(this.pass, {super.key, this.rule = true});
  final Outpass pass;
  final bool rule;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final campus = context.campus;
    context.watch<InboxStore>();
    final who = campus.people.byId(pass.studentId);
    final late = pass.lateAt(now);
    final told = late && campus.wardenKnows(pass);
    return CampusRow(
      leading: FaceAvatar.of(who, ring: late ? context.hues.bad : null),
      title: who.name,
      sub: late
          ? '${Fmt.span(now.difference(pass.backBy))} late, was in ${pass.destination}${told ? '. ${campus.people.persona(Role.warden).first} knows.' : ''}'
          : '${pass.destination}. ${dueBack(pass, now)}',
      trailing: RoundButton(
        Icons.call_rounded,
        label: 'Call ${who.name}',
        fill: late ? context.hues.badWash : null,
        ink: late ? context.hues.bad : null,
        onTap: () => context.call(who),
      ),
      onTap: () => context.openLink(AppLink(LinkKind.outpass, pass.id)),
      rule: rule,
    );
  }
}
