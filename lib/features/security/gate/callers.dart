import '../../../core/core.dart';

/// Somebody at the bar: a student with an outpass, or a guest.
@immutable
class Caller {
  const Caller._({required this.key, required this.name, required this.short, required this.face, required this.seed, required this.out, required this.due, required this.paper, required this.link});

  factory Caller.pass(Outpass p, Person who) => Caller._(
        key: 'pass-${p.id}',
        name: who.name,
        short: who.first,
        face: who.face,
        seed: stableHash(who.id),
        out: p.status != PassStatus.out,
        due: p.status == PassStatus.out ? p.backBy : p.leaveAt,
        paper: Paper.canary,
        link: AppLink(LinkKind.outpass, p.id),
      );

  factory Caller.guest(Visitor v) => Caller._(
        key: 'guest-${v.id}',
        name: v.name,
        short: v.short,
        face: v.face,
        seed: stableHash(v.id),
        out: v.status == VisitorStatus.inside,
        due: v.expectedAt,
        paper: Paper.lilac,
        link: AppLink(LinkKind.visitor, v.id),
      );

  final String key;
  final String name;

  /// How they are called on a small tag: `Meera`, but `Dr. Menon`.
  final String short;
  final Face face;
  final int seed;

  /// On the way out. Everybody else is on the way in.
  final bool out;
  final DateTime due;
  final Paper paper;
  final AppLink link;
}

/// Whoever stands at the gate now or is about to, soonest first. Late passes
/// are not here: nobody knows where those people are.
List<Caller> callersNow(Campus campus) {
  final now = campus.clock.now;
  int mins(DateTime t) => t.difference(now).inMinutes;
  return [
    for (final p in campus.outpass.all)
      if ((p.status == PassStatus.approved && mins(p.leaveAt) <= 45 && now.isBefore(p.backBy)) || (p.status == PassStatus.out && mins(p.backBy) <= 30 && mins(p.backBy) > -20)) Caller.pass(p, campus.people.byId(p.studentId)),
    for (final v in campus.gate.visitorsWith(VisitorStatus.expected))
      if (mins(v.expectedAt) <= 45 && mins(v.expectedAt) > -90) Caller.guest(v),
  ]..sort((a, b) => a.due.compareTo(b.due));
}

/// Why the bar stays down for a pass, in one line, and what helps.
typedef Snag = ({String line, String why});

/// Leaving a little before the time on the pass is fine.
const _grace = Duration(minutes: 10);

/// Null when the pass is good.
Snag? snagOf(Outpass p, Person who, DateTime now) => switch (p.status) {
      PassStatus.requested => (line: 'No signature yet', why: 'A guardian signs it first, then the warden stamps it.'),
      PassStatus.consented => (line: 'No stamp yet', why: 'Signed at home. The warden’s stamp is missing.'),
      PassStatus.approved when now.isBefore(p.leaveAt.subtract(_grace)) => (line: '${who.first} is early', why: sameDay(p.leaveAt, now) ? 'The pass starts at ${Fmt.time(p.leaveAt)}.' : 'The pass is for ${Fmt.dayTimeIn(p.leaveAt, now)}.'),
      PassStatus.approved when now.isAfter(p.backBy) => (line: 'This pass is over', why: 'It ran until ${Fmt.dayTimeIn(p.backBy, now)}. ${who.first} needs a new one.'),
      PassStatus.declined => (line: 'Declined', why: p.declineReason ?? 'It was turned down. ${who.first} stays in.'),
      PassStatus.cancelled => (line: 'Called off', why: '${who.first} took this request back.'),
      _ => null,
    };

/// `50 min late`, or null when they are in time.
String? latenessOf(Outpass p, DateTime now) => p.lateAt(now) ? '${Fmt.span((p.inAt ?? now).difference(p.backBy))} late' : null;

/// `Prof.` and `Dr.` stay with the last name.
extension GuestAtGate on Visitor {
  String get short {
    final parts = name.split(' ');
    return parts.first.endsWith('.') && parts.length > 1 ? '${parts.first} ${parts.last}' : parts.first;
  }

  /// Nobody has a photograph of a guest, so they keep one drawn face. Hair and
  /// beard go by the first names the campus knows.
  Face get face {
    final d = Dice(stableHash(id) + 5);
    final first = name.replaceFirst(RegExp(r'^\w+\.\s*'), '').split(' ').first;
    final long = RegExp(r'(a|i|ee|en|ar)$').hasMatch(first.toLowerCase());
    final older = d.chance(.4);
    return Face(
      skin: d.next(5),
      hair: long ? d.pick(const [Hair.bun, Hair.bob, Hair.long, Hair.braid]) : d.pick(const [Hair.side, Hair.crop, Hair.bald]),
      hairTone: older ? 2 : 0,
      wear: d.next(8),
      glasses: d.chance(.45),
      beard: !long && d.chance(.5),
      bindi: long && d.chance(.4),
    );
  }
}
