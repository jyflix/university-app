import '../../../core/core.dart';
import 'mains_art.dart';
import 'off_sheet.dart';

/// The mains of a building: water, power and Wi-Fi, each with the switch it has
/// in the cellar. Whoever lives or works there reads what is off.
class MainsPage extends StatefulWidget {
  const MainsPage({super.key, this.place = 'kaveri'});
  final String place;

  @override
  State<MainsPage> createState() => _MainsPageState();
}

class _MainsPageState extends State<MainsPage> {
  late String _place = widget.place;

  Future<void> _turn(Supply supply) async {
    final mains = context.campus.outages, me = context.me.id, place = University.place(_place);
    if (mains.off(supply, _place) case final o?) {
      Buzz.thud(context);
      mains.switchOn(o.id);
      return say(
        context,
        '${supply.label} is back in ${place.name}',
        icon: supply.icon,
        paper: Paper.buff,
      );
    }
    final said = await askToSwitchOff(context, supply, place);
    if (said == null || !mounted) return;
    final until = context.campus.clock.now.add(said.$1);
    Buzz.thud(context);
    mains.switchOff(supply, _place, until: until, why: said.$2, byId: me);
    say(
      context,
      '${place.name} knows. It is back at ${Fmt.time(until)}',
      icon: supply.icon,
      paper: Paper.buff,
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final mains = context.watch<OutageStore>();
    final place = University.place(_place);
    final off = {for (final o in mains.offAt(_place)) o.supply: o};
    final others = [
      for (final o in mains.open)
        if (!off.containsValue(o)) o,
    ];
    final first = off.values.firstOrNull;
    return ScenePage(
      title: 'Switches',
      height: 480,
      share: .6,
      picture: 236,
      ink: const Color(0xFFFFF4E2),
      edge: SceneEdge.flat,
      headline: SceneTitle(
        off.isEmpty
            ? 'Everything runs'
            : (off.length == 1 ? first!.supply.gone : '${off.length} things are off'),
        above: place.name,
        below: first == null
            ? 'Tap a switch to turn it off'
            : 'Until ${Fmt.time(first.until)}. ${first.why}.',
        ink: const Color(0xFFFFF4E2),
        oneLine: true,
      ),
      scene: (context, clear) =>
          _Cellar(clear: clear, isOn: (s) => !off.containsKey(s), onTurn: _turn),
      children: [
        const SizedBox(height: 18),
        ChoiceWrap<String>(
          scroll: true,
          options: {for (final id in OutageStore.concerns.keys) id: University.place(id).name},
          isOn: (id) => id == _place,
          onTap: (id) => setState(() => _place = id),
        ),
        for (final o in off.values)
          CampusRow(
            key: ValueKey(o.id),
            leading: GlyphDisc(o.supply.icon, fill: context.hues.warnWash, ink: context.hues.warn),
            title: '${o.supply.label} back at ${Fmt.time(o.until)}',
            sub: o.why,
            trailing: CampusButton(
              '30 min more',
              small: true,
              wide: false,
              tone: Tone.quiet,
              onTap: () => mains.extend(o.id, const Duration(minutes: 30)),
            ),
            rule: o != off.values.last,
          ),
        if (off.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text(
              'Nobody in ${place.name} misses anything.',
              style: T.body.tint(context.hues.inkSoft),
            ),
          ),
        if (others.isNotEmpty) const SectionHead('Elsewhere and later'),
        for (final (i, o) in others.indexed)
          CampusRow(
            key: ValueKey(o.id),
            leading: GlyphDisc(o.supply.icon),
            title: '${o.supply.gone}, ${University.place(o.placeId).name}',
            sub:
                '${o.isAhead(now) ? '${Fmt.day(o.from, now)}, ${Fmt.timeShort(o.from)} to' : 'Until'} ${Fmt.time(o.until)}. ${o.why}',
            trailing: o.isAhead(now)
                ? CampusButton(
                    'Call off',
                    small: true,
                    wide: false,
                    tone: Tone.quiet,
                    onTap: () => mains.switchOn(o.id),
                  )
                : Icon(Icons.chevron_right_rounded, color: context.hues.inkFaint),
            onTap: () => setState(() => _place = o.placeId),
            rule: i < others.length - 1,
          ),
      ],
    );
  }
}

/// The cabinet with three switches side by side.
class _Cellar extends StatelessWidget {
  const _Cellar({required this.clear, required this.isOn, required this.onTurn});
  final double clear;
  final bool Function(Supply supply) isOn;
  final ValueChanged<Supply> onTurn;

  @override
  Widget build(BuildContext context) {
    final light = IndoorLight.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final cabinet = Rect.fromLTRB(16, clear + 12, box.maxWidth - 16, box.maxHeight - 22);
        return Stack(
          children: [
            Positioned.fill(
              child: RepaintBoundary(child: CustomPaint(painter: MainsWallPainter(light, cabinet))),
            ),
            Positioned.fromRect(
              rect: cabinet.deflate(8),
              child: Row(
                children: [
                  for (final s in Supply.values)
                    Expanded(
                      child: _Bay(s, on: isOn(s), light: light, onTap: () => onTurn(s)),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Bay extends StatelessWidget {
  const _Bay(this.supply, {required this.on, required this.light, required this.onTap});
  final Supply supply;
  final bool on;
  final IndoorLight light;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Press(
    onTap: onTap,
    give: .96,
    label: '${supply.label}, ${on ? 'on' : 'off'}',
    hint: on ? 'Switches it off' : 'Switches it on again',
    child: ExcludeSemantics(
      child: Column(
        children: [
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: context.motion(Moves.brisk),
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: on ? const Color(0xFF2F9E63) : const Color(0xFFD9482B),
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.15,
                    child: Text(
                      '${supply.label} ${on ? 'on' : 'off'}',
                      style: T.label.size(14).weight(680).tint(light.on(const Color(0xFF241C30))),
                    ),
                  ),
                ),
              ),
            ],
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 6, 6, 8),
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: on ? 1 : 0),
                duration: context.motion(const Duration(milliseconds: 900)),
                curve: Curves.easeInOutCubic,
                builder: (context, v, _) =>
                    LivePaint(of: (supply, light, v), size: Size.infinite, (canvas, size, time) {
                      final u = size.width / 100 < size.height / 150
                          ? size.width / 100
                          : size.height / 150;
                      canvas
                        ..clipRect(Offset.zero & size)
                        ..translate((size.width - 100 * u) / 2, (size.height - 150 * u) / 2)
                        ..scale(u);
                      paintSupply(canvas, supply, light, v, time);
                    }),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
