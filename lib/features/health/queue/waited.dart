import '../../../core/core.dart';

/// How many minutes somebody has waited since the time of their visit. It is 0
/// for whoever came early.
int waited(Visit v, DateTime now) {
  final m = now.difference(v.at).inMinutes;
  return m < 0 ? 0 : m;
}

/// The same in words: `waiting 18 min`, or `just came`.
String waitedLine(Visit v, DateTime now) =>
    waited(v, now) == 0 ? 'just came' : 'waiting ${Fmt.span(Duration(minutes: waited(v, now)))}';
