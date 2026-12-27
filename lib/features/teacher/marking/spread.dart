import '../../../core/core.dart';

/// How a class did in one piece of work: the average in a sentence and the
/// spread as columns.
class Spread extends StatelessWidget {
  const Spread(this.assignment, this.marked, {super.key});
  final Assignment assignment;
  final List<Submission> marked;

  static const _bins = 5;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final max = assignment.points;
    final scores = [for (final s in marked) s.score!];
    final average = scores.fold(0, (a, b) => a + b) / scores.length;
    int bin(int score) => score == 0 ? 0 : ((score * _bins - 1) ~/ max).clamp(0, _bins - 1);
    final counts = List.filled(_bins, 0);
    for (final s in scores) {
      counts[bin(s)]++;
    }
    // Each column covers the scores that fall into it, whatever the total is.
    final labels = [
      for (var b = 0; b < _bins; b++)
        () {
          final all = [
            for (var s = 0; s <= max; s++)
              if (bin(s) == b) s,
          ];
          return all.isEmpty ? '' : (all.length == 1 ? '${all.first}' : '${all.first}-${all.last}');
        }(),
    ];
    final best = [
      for (final s in marked)
        if (s.score == scores.reduce((a, b) => a > b ? a : b))
          context.campus.people.byId(s.studentId).first,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: average.toStringAsFixed(1), style: T.figureLarge.tint(h.ink)),
              TextSpan(text: '  of $max on average', style: T.lead.tint(h.inkSoft)),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Highest: ${scores.reduce((a, b) => a > b ? a : b)}, by ${best.length > 2 ? '${best.first} and ${best.length - 1} others' : best.join(' and ')}.',
          style: T.body.tint(h.inkSoft),
        ),
        const SizedBox(height: 14),
        Columns(
          values: counts,
          labels: labels,
          format: (v) => Fmt.plural(v.round(), 'sheet'),
          height: 120,
          initial: bin(average.round()),
          name: 'Scores in ${assignment.title}',
        ),
      ],
    );
  }
}
