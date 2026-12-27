import '../../../core/core.dart';
import 'callers.dart';

/// `Back by 2:20 pm`, `Back tomorrow at 1:20 am`.
String dueBack(Outpass p, DateTime now) => 'Back ${Fmt.by(p.backBy, now)}';

/// What the book has for today: `23 people came in today, 12 went out`.
String countToday(GateStore gate) => switch ((gate.inToday, gate.outToday)) {
  (0, 0) => 'Nobody has come through today',
  (0, final out) => '${Fmt.plural(out, 'person', 'people')} went out today, nobody came in',
  (final come, 0) => '${Fmt.plural(come, 'person', 'people')} came in today, nobody went out',
  (final come, final out) => '${Fmt.plural(come, 'person', 'people')} came in today, $out went out',
};

/// The headline about a pass and the line below it. [here] says whether the
/// student stands at the gate: it tells `is back` from `is out`.
({String line, String below}) wordsForPass(
  Outpass p,
  Person who,
  DateTime now, {
  bool here = true,
}) {
  if (snagOf(p, who, now) case final s?) return (line: s.line, below: s.why);
  final late = latenessOf(p, now);
  return switch (p.status) {
    PassStatus.approved => (line: '${who.first} is leaving', below: dueBack(p, now)),
    PassStatus.out when !here => (
      line: '${who.first} is out',
      below: late == null ? dueBack(p, now) : '$late, due ${Fmt.at(p.backBy, now)}',
    ),
    PassStatus.out => (
      line: '${who.first} is back',
      below: late ?? 'In time, due ${Fmt.at(p.backBy, now)}',
    ),
    _ => (
      line: '${who.first} is in',
      below: late == null ? 'Came back in time' : 'Came back $late',
    ),
  };
}

/// The headline about a guest and the line below it.
({String line, String below}) wordsForGuest(BuildContext context, Visitor v, DateTime now) {
  final host = context.campus.people.find(v.hostId);
  final wait = v.expectedAt.difference(now).inMinutes;
  return switch (v.status) {
    VisitorStatus.expected when v.asked => (
      line: '${v.short} is here',
      below: switch (v.welcome) {
        null => '${host?.first ?? 'The office'} has not answered yet',
        true => '${host?.first ?? 'The office'} says yes',
        false => '${host?.first ?? 'The office'} does not expect them',
      },
    ),
    VisitorStatus.expected => (
      line: wait > 0 ? '${v.short} is early' : '${v.short} is here',
      below: '${v.purpose}, for ${host?.styled ?? 'the office'}',
    ),
    VisitorStatus.inside => (
      line: '${v.short} is inside',
      below: 'Since ${Fmt.time(v.inAt ?? now)}, with ${host?.styled ?? 'the office'}',
    ),
    VisitorStatus.left => (
      line: '${v.short} went home',
      below: 'Left at ${Fmt.time(v.outAt ?? now)}',
    ),
    VisitorStatus.turnedAway => (line: 'Turned away', below: '${v.short} was not let in'),
  };
}
