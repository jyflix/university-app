import '../../../core/core.dart';

/// How long somebody has sat on the bench. Whoever came before their time
/// has not waited at all.
int waited(Visit v, DateTime now) {
  final m = now.difference(v.at).inMinutes;
  return m < 0 ? 0 : m;
}

/// `waiting 18 min`, `just came`.
String waitedLine(Visit v, DateTime now) =>
    waited(v, now) == 0 ? 'just came' : 'waiting ${Fmt.span(Duration(minutes: waited(v, now)))}';
