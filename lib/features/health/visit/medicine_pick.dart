import 'dart:async';

import '../../../core/core.dart';
import '../medicines/glass_art.dart';
import '../medicines/medicine.dart';
import 'dose_sky.dart';

/// Where the doctor picks medicines for one patient, from the shelf or from the
/// chemist. It warns when the patient is allergic to one.
class MedicinePick extends StatefulWidget {
  const MedicinePick({
    super.key,
    required this.who,
    required this.picked,
    required this.onToggle,
    required this.onDose,
  });
  final Person who;

  /// The medicines on the note by name, and when each is taken. The times are
  /// null for what is not swallowed.
  final Map<String, Set<Daytime>?> picked;
  final ValueChanged<String> onToggle;
  final void Function(String name, Set<Daytime> times) onDose;

  @override
  State<MedicinePick> createState() => _MedicinePickState();
}

class _MedicinePickState extends State<MedicinePick> {
  /// A medicine that was touched although the patient is allergic to it. It is
  /// not on the note until the doctor confirms it.
  String? _doubt;

  /// Whether the medicines from the chemist show as well.
  late bool _chemist = widget.picked.keys.any((n) => !context.campus.health.shelf.containsKey(n));

  /// The part below the glasses: the warning, what runs low, and the doses.
  final _below = GlobalKey();

  void _touch(String name) {
    final adds = !widget.picked.containsKey(name);
    if (adds) Timer(context.motion(Moves.brisk + const Duration(milliseconds: 60)), _show);
    if (adds && clashOf(name, widget.who) != null) {
      Buzz.thud(context);
      setState(() => _doubt = name);
      return;
    }
    Buzz.tap(context);
    setState(() => _doubt = null);
    widget.onToggle(name);
  }

  /// Scrolls to the part below the glasses, which may be off the screen on a small
  /// phone.
  void _show() {
    final at = _below.currentContext;
    if (!mounted || at == null) return;
    Scrollable.ensureVisible(
      at,
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      duration: context.motion(const Duration(milliseconds: 380)),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues, who = widget.who;
    final shelf = context.watch<HealthStore>().shelf;
    final bought = [
      for (final n in {...atTheChemist, ...widget.picked.keys})
        if (!shelf.containsKey(n)) n,
    ];
    final names = [...shelf.keys, if (_chemist) ...bought];
    final allergies = [for (final a in who.allergies) a.toLowerCase()].join(' and ');
    final low = [
      for (final n in widget.picked.keys)
        if ((shelf[n] ?? HealthStore.lowStock) < HealthStore.lowStock) n,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (who.allergies.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Text(
              '${who.first} is allergic to $allergies.${names.any((n) => clashOf(n, who) != null) ? ' It is marked below.' : ' Nothing here is marked for that. Check the leaflet all the same.'}',
              style: T.body.weight(600).tint(h.bad),
            ),
          ),
        LayoutBuilder(
          builder: (context, box) {
            final across = box.maxWidth < 330 ? 3 : 4,
                wide = (box.maxWidth - 8 * (across - 1)) / across;
            return Wrap(
              spacing: 8,
              runSpacing: 10,
              children: [
                for (final n in names)
                  SizedBox(
                    width: wide,
                    child: _Choice(
                      n,
                      shelf[n],
                      on: widget.picked.containsKey(n),
                      clash: clashOf(n, who) != null,
                      onTap: shelf[n] == 0 && !widget.picked.containsKey(n)
                          ? null
                          : () => _touch(n),
                    ),
                  ),
                if (!_chemist && bought.isNotEmpty)
                  SizedBox(
                    width: wide,
                    child: _Chemist(onTap: () => setState(() => _chemist = true)),
                  ),
              ],
            );
          },
        ),
        Resize(
          key: _below,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_doubt case final doubt?) _warning(doubt),
              if (low.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Text(leftLine(low, shelf), style: T.body.tint(h.inkSoft)),
                ),
              for (final MapEntry(key: name, value: times) in widget.picked.entries)
                if (times != null)
                  _Dose(
                    name,
                    times,
                    key: ValueKey(name),
                    onChanged: (to) => widget.onDose(name, to),
                  ),
              if (_doubt != null || widget.picked.isNotEmpty) const SizedBox(height: 14),
            ],
          ),
        ),
      ],
    );
  }

  Widget _warning(String doubt) => Appear(
    key: ValueKey(doubt),
    child: Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '$doubt is a problem: ${widget.who.first} is allergic to ${clashOf(doubt, widget.who)?.toLowerCase()}.',
            style: T.lead.weight(680).tint(context.hues.bad),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: CampusButton(
                  'Leave it',
                  small: true,
                  onTap: () => setState(() => _doubt = null),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: CampusButton(
                  'Give it anyway',
                  small: true,
                  tone: Tone.quiet,
                  onTap: () {
                    setState(() => _doubt = null);
                    widget.onToggle(doubt);
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

/// One medicine on the note, and when to take it.
class _Dose extends StatelessWidget {
  const _Dose(this.name, this.times, {super.key, required this.onChanged});
  final String name;
  final Set<Daytime> times;
  final ValueChanged<Set<Daytime>> onChanged;

  @override
  Widget build(BuildContext context) {
    final h = context.hues, line = doseLine(times);
    return Appear(
      child: Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: T.body.weight(700).tint(h.ink)),
                  Swap(
                    child: Text(
                      '${line[0].toUpperCase()}${line.substring(1)}',
                      key: ValueKey(line),
                      style: T.small.tint(h.inkSoft),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            DoseSky(name: name, times: times, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}

/// The button that shows the medicines from the chemist.
class _Chemist extends StatelessWidget {
  const _Chemist({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    return Press(
      onTap: onTap,
      give: .94,
      label: 'Something from the chemist',
      child: Column(
        children: [
          Container(
            height: 92,
            decoration: ShapeDecoration(
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(17),
                side: BorderSide(color: h.line, width: 2),
              ),
            ),
            child: Center(child: Icon(Icons.add_rounded, size: 30, color: h.inkSoft)),
          ),
          const SizedBox(height: 5),
          Text(
            'From the chemist',
            maxLines: 2,
            textAlign: TextAlign.center,
            style: T.tiny.weight(560).tint(h.ink),
          ),
        ],
      ),
    );
  }
}

/// One medicine to pick. [on] means it is on the note, [clash] that the patient
/// is allergic to it.
class _Choice extends StatelessWidget {
  const _Choice(this.name, this.left, {required this.on, required this.clash, required this.onTap});
  final String name;

  /// How much the shelf has. Null for what comes from the chemist.
  final int? left;
  final bool on;
  final bool clash;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final h = context.hues, light = IndoorLight.of(context);
    final stock = switch (left) {
      null => 'from the chemist',
      0 => 'none left',
      final n => '$n left',
    };
    return Press(
      onTap: onTap,
      give: .94,
      label: '$name, $stock${clash ? ', allergy' : ''}${on ? ', on the note' : ''}',
      child: Opacity(
        opacity: onTap == null ? .45 : 1,
        child: Column(
          children: [
            AnimatedContainer(
              duration: context.motion(Moves.brisk),
              curve: Moves.ease,
              height: 92,
              padding: const EdgeInsets.fromLTRB(6, 6, 6, 9),
              decoration: ShapeDecoration(
                color: on ? Color.alphaBlend(h.bloom.withValues(alpha: .24), h.ground) : h.well,
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(17),
                  side: BorderSide(
                    color: clash ? h.bad : (on ? h.bloom : Colors.transparent),
                    width: 2,
                  ),
                ),
              ),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: left == null
                          ? CartonPainter(name, light)
                          : GlassPainter(name, left!, light),
                    ),
                  ),
                  if (on || clash)
                    Positioned(
                      right: -1,
                      top: -1,
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: on ? h.bloom : h.bad,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          on ? Icons.check_rounded : Icons.priority_high_rounded,
                          size: 16,
                          color: on ? h.onBloom : h.ground,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 5),
            Text(
              name.split(',').first,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: T.tiny.weight(on ? 700 : 560).tint(h.ink),
            ),
          ],
        ),
      ),
    );
  }
}
