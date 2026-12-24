import 'package:flutter/physics.dart';

import '../../../core/core.dart';
import '../jobs/parts_used.dart';
import 'cabinet.dart';
import 'drawer.dart';
import 'part_art.dart';

/// The store of spare parts: a cabinet of small drawers. Pull one out to see
/// what lies in it, take some or put some in.
class StorePage extends StatefulWidget {
  const StorePage({super.key});

  @override
  State<StorePage> createState() => _StorePageState();
}

class _StorePageState extends State<StorePage> with SingleTickerProviderStateMixin {
  /// How far the open drawer is out.
  late final _pull = AnimationController.unbounded(vsync: this);
  final _scroll = ScrollController();
  String? _open;

  @override
  void dispose() {
    _pull.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _slide(double to, {double speed = 0}) async {
    if (context.calm) {
      _pull.value = to;
    } else {
      await _pull.animateWith(SpringSimulation(SpringDescription(mass: 1, stiffness: 170, damping: to == 0 ? 27 : 19), _pull.value, to, speed)).orCancel.catchError((_) {});
    }
    if (mounted && to == 0 && _pull.value.abs() < .02) setState(() => _open = null);
  }

  void _toggle(String part) {
    Buzz.tap(context);
    if (_open == part) {
      _slide(0);
      return;
    }
    // One at a time: the other goes back in while this one comes out.
    setState(() => _open = part);
    _pull.value = 0;
    _slide(1);
    if (_scroll.hasClients && _scroll.offset > 0) _scroll.animateTo(0, duration: const Duration(milliseconds: 380), curve: Moves.ease);
  }

  void _drag(String part, double by) {
    if (_open != part) {
      Buzz.tick(context);
      setState(() => _open = part);
      _pull.value = 0;
    }
    _pull.value = (_pull.value + by / OpenDrawer.depth).clamp(0.0, 1.06);
  }

  void _drop(double speed) {
    if (_open == null) return;
    final out = _pull.value + speed / OpenDrawer.depth * .12 > .45;
    if (out) Buzz.tap(context);
    _slide(out ? 1 : 0, speed: (speed / OpenDrawer.depth).clamp(-8, 8));
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<JobStore>();
    final now = context.watchNow();
    final parts = store.parts;
    final low = [for (final e in parts.entries) if (e.value <= lowMark) e.key];
    final light = IndoorLight.of(context);
    final title = SceneTitle(
      switch (low.length) { 0 => 'Enough of everything', 1 => '${low.first} is low', _ => '${low.length} drawers run low' },
      above: 'The store',
      below: low.length < 2 ? 'Pull a drawer to look inside' : (low.length == 2 ? '${low.first} and ${partName(low.last)}' : '${low.first} and ${low.length - 1} more'),
      ink: light.ink,
      size: 31,
    );
    final open = _open;
    final notes = [for (final j in store.assignedTo(context.me.id)) if (j.doneAt != null && now.difference(j.doneAt!).inDays < 7 && (j.fixNote ?? '').isNotEmpty) j]..sort((a, b) => b.doneAt!.compareTo(a.doneAt!));
    return SceneHome(
      title: 'Store',
      height: 456,
      ink: light.ink,
      edge: SceneEdge.flat,
      controller: _scroll,
      headline: IgnorePointer(child: title),
      scene: Cabinet(parts: parts, clear: SceneTitle.clearOf(context, title), open: open, pull: _pull, onPull: _drag, onDrop: _drop, onTap: _toggle),
      children: [
        if (open != null) ...[
          OpenDrawer(part: open, count: parts[open] ?? 0, pull: _pull, onPull: (by) => _drag(open, by), onDrop: _drop),
          AnimatedBuilder(
            animation: _pull,
            builder: (context, child) => ClipRect(child: Align(alignment: Alignment.topCenter, heightFactor: _pull.value.clamp(0.0, 1.0), child: Opacity(opacity: _pull.value.clamp(0.0, 1.0), child: child))),
            child: _Handling(part: open, count: parts[open] ?? 0, onChanged: (n) => store.restock(open, n - (parts[open] ?? 0)), onShut: () => _toggle(open)),
          ),
        ],
        SectionHead('All drawers', top: open == null ? 22 : Gap.section),
        for (final (i, e) in parts.entries.indexed)
          CampusRow(
            title: e.key,
            sub: stockWord(e.value),
            leading: _PartIcon(e.key),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              if (e.value <= lowMark) Padding(padding: const EdgeInsets.only(right: 10), child: Icon(Icons.error_rounded, size: 21, color: context.hues.bad)),
              RollingNumber(e.value, style: T.figure.size(25)),
            ]),
            onTap: () => _open == e.key ? _slide(1) : _toggle(e.key),
            rule: i < parts.length - 1,
          ),
        if (notes.isNotEmpty) ...[
          const SectionHead('On your cards this week'),
          for (final (i, j) in notes.indexed)
            CampusRow(title: j.fixNote!, sub: '${j.title}, ${j.place}', onTap: () => context.openLink(AppLink(LinkKind.job, j.id)), rule: i < notes.length - 1),
        ],
      ],
    );
  }
}

/// Under the open drawer: how many there are, take out, put in.
class _Handling extends StatelessWidget {
  const _Handling({required this.part, required this.count, required this.onChanged, required this.onShut});
  final String part;
  final int count;
  final ValueChanged<int> onChanged;
  final VoidCallback onShut;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final low = count <= lowMark;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 4),
      Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(part, style: T.title.size(22)),
            const SizedBox(height: 2),
            Row(children: [
              if (low) Padding(padding: const EdgeInsets.only(right: 5), child: Icon(Icons.error_rounded, size: 18, color: h.bad)),
              Flexible(child: Text(stockWord(count), style: T.body.weight(low ? 620 : 440).tint(low ? h.bad : h.inkSoft))),
            ]),
          ]),
        ),
        const SizedBox(width: 12),
        Counter(value: count, max: 999, what: part, onChanged: (n) {
          Buzz.tick(context);
          onChanged(n);
        }),
      ]),
      const SizedBox(height: 14),
      Row(children: [
        Expanded(child: CampusButton('Put in 10', icon: Icons.add_rounded, tone: Tone.quiet, onTap: () {
          Buzz.tap(context);
          onChanged(count + 10);
        })),
        const SizedBox(width: 10),
        Expanded(child: CampusButton('Shut it', icon: Icons.keyboard_arrow_up_rounded, tone: Tone.quiet, onTap: onShut)),
      ]),
    ]);
  }
}

class _PartIcon extends StatelessWidget {
  const _PartIcon(this.part);
  final String part;

  @override
  Widget build(BuildContext context) => CustomPaint(size: const Size.square(48), painter: _PartIconPainter(PartLook.of(part), IndoorLight.of(context), context.hues.well));
}

class _PartIconPainter extends CustomPainter {
  _PartIconPainter(this.look, this.light, this.back);
  final PartLook look;
  final IndoorLight light;
  final Color back;

  @override
  void paint(Canvas canvas, Size size) {
    final long = look.size.longestSide;
    canvas
      ..save()
      ..clipRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(9)))
      ..drawRect(Offset.zero & size, Paint()..color = back);
    // A tube only fits across the corner, and not all of it.
    paintPart(canvas, look, size.center(Offset.zero), light, scale: (look == PartLook.tube ? 60 : 36) / long, turn: look == PartLook.tube ? -.78 : 0);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PartIconPainter old) => old.look != look || old.light != light || old.back != back;
}
