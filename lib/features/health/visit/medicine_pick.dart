import '../../../core/core.dart';
import '../medicines/glass_art.dart';
import '../medicines/medicine.dart';

/// Takes medicines off the shelf for one patient, with a word of warning when
/// it is needed.
class MedicinePick extends StatefulWidget {
  const MedicinePick({super.key, required this.who, required this.picked, required this.onToggle});
  final Person who;
  final Set<String> picked;
  final ValueChanged<String> onToggle;

  @override
  State<MedicinePick> createState() => _MedicinePickState();
}

class _MedicinePickState extends State<MedicinePick> {
  /// Touched, but not given yet: the patient is allergic to it.
  String? _doubt;

  void _touch(String name) {
    if (!widget.picked.contains(name) && clashOf(name, widget.who) != null) {
      Buzz.thud(context);
      setState(() => _doubt = name);
      return;
    }
    Buzz.tap(context);
    setState(() => _doubt = null);
    widget.onToggle(name);
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues, who = widget.who;
    final shelf = context.watch<HealthStore>().shelf;
    final names = shelf.keys.toList();
    final allergies = [for (final a in who.allergies) a.toLowerCase()].join(' and ');
    final low = [for (final n in widget.picked) if ((shelf[n] ?? 0) < HealthStore.lowStock) n];
    final doubt = _doubt;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (who.allergies.isNotEmpty && doubt == null)
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Text('${who.first} is allergic to $allergies.${names.any((n) => clashOf(n, who) != null) ? ' It is marked below.' : ' Nothing on the shelf is marked for that. Check the leaflet all the same.'}', style: T.body.weight(600).tint(h.bad)),
        ),
      Fold(
        open: doubt != null,
        child: doubt == null
            ? const SizedBox.shrink()
            : Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('$doubt is a problem: ${who.first} is allergic to ${clashOf(doubt, who)?.toLowerCase()}.', style: T.lead.weight(680).tint(h.bad)),
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(child: CampusButton('Leave it', small: true, onTap: () => setState(() => _doubt = null))),
                    const SizedBox(width: 10),
                    Expanded(
                      child: CampusButton('Give it anyway', small: true, tone: Tone.quiet, onTap: () {
                        setState(() => _doubt = null);
                        widget.onToggle(doubt);
                      }),
                    ),
                  ]),
                ]),
              ),
      ),
      LayoutBuilder(builder: (context, box) {
        final across = box.maxWidth < 330 ? 3 : 4, wide = (box.maxWidth - 8 * (across - 1)) / across;
        return Wrap(spacing: 8, runSpacing: 10, children: [
          for (final n in names)
            SizedBox(width: wide, child: _Choice(n, shelf[n]!, on: widget.picked.contains(n), clash: clashOf(n, who) != null, onTap: shelf[n] == 0 && !widget.picked.contains(n) ? null : () => _touch(n))),
        ]);
      }),
      Fold(
        open: low.isNotEmpty,
        child: Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Text('Running low: ${[for (final n in low) '${n.split(',').first}, ${shelf[n]} left'].join('; ')}.', style: T.body.tint(h.inkSoft)),
        ),
      ),
    ]);
  }
}

class _Choice extends StatelessWidget {
  const _Choice(this.name, this.left, {required this.on, required this.clash, required this.onTap});
  final String name;
  final int left;
  final bool on;
  final bool clash;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    return Press(
      onTap: onTap,
      give: .94,
      label: '$name, ${left == 0 ? 'none left' : '$left left'}${clash ? ', allergy' : ''}${on ? ', on the note' : ''}',
      child: Opacity(
        opacity: onTap == null ? .45 : 1,
        child: Column(children: [
          AnimatedContainer(
            duration: context.motion(Moves.brisk),
            curve: Moves.ease,
            height: 92,
            padding: const EdgeInsets.fromLTRB(6, 6, 6, 9),
            decoration: ShapeDecoration(
              color: on ? Color.alphaBlend(h.bloom.withValues(alpha: .24), h.ground) : h.well,
              shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(17), side: BorderSide(color: clash ? h.bad : (on ? h.bloom : Colors.transparent), width: 2)),
            ),
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned.fill(child: CustomPaint(painter: GlassPainter(name, left, IndoorLight.of(context)))),
              if (on || clash)
                Positioned(
                  right: -1,
                  top: -1,
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(color: on ? h.bloom : h.bad, shape: BoxShape.circle),
                    child: Icon(on ? Icons.check_rounded : Icons.priority_high_rounded, size: 16, color: on ? h.onBloom : h.ground),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 5),
          Text(name.split(',').first, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: T.tiny.weight(on ? 700 : 560).tint(h.ink)),
        ]),
      ),
    );
  }
}
