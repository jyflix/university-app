import '../../../core/core.dart';
import 'callers.dart';

/// `Back by 2:20 pm`, `Back tomorrow at 1:20 am`.
String dueBack(Outpass p, DateTime now) => sameDay(p.backBy, now) ? 'Back by ${Fmt.time(p.backBy)}' : 'Back ${Fmt.dayTimeIn(p.backBy, now)}';

/// What is going on with a pass. [here] is false while somebody is still out.
({String line, String below}) wordsForPass(Outpass p, Person who, DateTime now, {bool here = true}) {
  if (snagOf(p, who, now) case final s?) return (line: s.line, below: s.why);
  final late = latenessOf(p, now);
  return switch (p.status) {
    PassStatus.approved => (line: '${who.first} is leaving', below: dueBack(p, now)),
    PassStatus.out when !here => (line: '${who.first} is out', below: late == null ? dueBack(p, now) : '$late, due at ${Fmt.time(p.backBy)}'),
    PassStatus.out => (line: '${who.first} is back', below: late ?? 'In time, due at ${Fmt.time(p.backBy)}'),
    _ => (line: '${who.first} is in', below: late == null ? 'Came back in time' : 'Came back $late'),
  };
}

({String line, String below}) wordsForGuest(BuildContext context, Visitor v, DateTime now) {
  final host = context.campus.people.find(v.hostId);
  final wait = v.expectedAt.difference(now).inMinutes;
  return switch (v.status) {
    VisitorStatus.expected => (line: wait > 0 ? '${v.short} is early' : '${v.short} is here', below: '${v.purpose}, for ${host?.styled ?? 'the office'}'),
    VisitorStatus.inside => (line: '${v.short} is inside', below: 'Since ${Fmt.time(v.inAt ?? now)}, with ${host?.styled ?? 'the office'}'),
    VisitorStatus.left => (line: '${v.short} went home', below: 'Left at ${Fmt.time(v.outAt ?? now)}'),
    VisitorStatus.turnedAway => (line: 'Turned away', below: '${v.short} was not let in'),
  };
}
