import '../../../core/core.dart';
import '../store/part_art.dart';

/// The name of a part inside a sentence: `fan capacitor`, but `LED tube`.
String partName(String part) => part.startsWith(RegExp('[A-Z]{2}')) ? part : part[0].toLowerCase() + part.substring(1);

/// `2 tap washers`, `1 box of bolts`, `3 network cables of 5 m`.
String partCount(int n, String part) {
  final [name, ...more] = partName(part).split(', ');
  if (more.firstOrNull == 'box') return '$n ${n == 1 ? 'box' : 'boxes'} of $name';
  return ['$n $name${n == 1 ? '' : 's'}', ...more].join(' of ');
}

/// `Used 2 tap washers and 1 door hinge.` Nothing when [used] is empty. A card
/// has only its note to say this, so [wentTo] reads it back from there.
String usedLine(Map<String, int> used) {
  final all = [for (final MapEntry(:key, :value) in used.entries) if (value > 0) partCount(value, key)];
  if (all.isEmpty) return '';
  return 'Used ${all.length == 1 ? all.single : '${all.take(all.length - 1).join(', ')} and ${all.last}'}.';
}

/// The jobs that took some of [part], the latest first.
List<({Job job, int n})> wentTo(String part, Iterable<Job> jobs) {
  final one = RegExp.escape(partCount(1, part).substring(2)), many = RegExp.escape(partCount(2, part).substring(2));
  final said = RegExp('Used .*?\\b(\\d+) (?:$many|$one)\\b');
  return [
    for (final job in jobs)
      if (job.doneAt != null)
        if (said.firstMatch(job.fixNote ?? '')?.group(1) case final n?) (job: job, n: int.parse(n)),
  ]..sort((a, b) => b.job.doneAt!.compareTo(a.job.doneAt!));
}

/// Steppers for the parts a job took. The likely ones come first; the rest of
/// the store is one tap away.
class PartsUsed extends StatefulWidget {
  const PartsUsed({super.key, required this.kind, required this.stock, required this.used, required this.onChanged});
  final JobKind kind;
  final Map<String, int> stock, used;
  final void Function(String part, int n) onChanged;

  @override
  State<PartsUsed> createState() => _PartsUsedState();
}

class _PartsUsedState extends State<PartsUsed> {
  bool _all = false;

  static const _words = {
    JobKind.water: ['washer', 'geyser', 'pipe', 'tap'],
    JobKind.power: ['tube', 'capacitor', 'bulb', 'switch', 'fuse'],
    JobKind.furniture: ['bolt', 'hinge', 'screw'],
    JobKind.network: ['cable', 'router'],
    JobKind.cleaning: ['broom', 'bag'],
    JobKind.other: ['hinge', 'bolt', 'lock'],
  };

  bool _likely(String part) => _words[widget.kind]!.any(part.toLowerCase().contains) || (widget.used[part] ?? 0) > 0;

  @override
  Widget build(BuildContext context) {
    final all = widget.stock.keys.toList();
    final likely = [for (final p in all) if (_likely(p)) p], rest = [for (final p in all) if (!likely.contains(p)) p];
    final shown = [...likely, if (_all) ...rest];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final (i, p) in shown.indexed) _row(p, i < shown.length - 1),
      if (!_all && rest.isNotEmpty)
        Align(
          alignment: Alignment.centerLeft,
          child: CampusButton(likely.isEmpty ? 'Took something from the store' : 'Something else', small: true, wide: false, tone: likely.isEmpty ? Tone.quiet : Tone.ghost, icon: Icons.add_rounded, onTap: () => setState(() => _all = true)),
        ),
    ]);
  }

  Widget _row(String part, bool rule) {
    final n = widget.used[part] ?? 0, stock = widget.stock[part] ?? 0;
    return CampusRow(
      title: part,
      leading: PartPicture(part),
      sub: stock == 0 ? 'None left in the store' : '${stock - n} left in the store',
      rule: rule,
      pad: 9,
      trailing: stock == 0 ? null : Counter(value: n, max: stock, small: true, what: part, onChanged: (v) => widget.onChanged(part, v)),
    );
  }
}
