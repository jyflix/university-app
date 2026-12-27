import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';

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
  /// How far the open drawer is out, 0 to 1. It may swing a little past 1.
  late final _pull = AnimationController.unbounded(vsync: this);
  final _scroll = PageScroll();
  String? _open;

  /// The buttons under the open drawer.
  final _deeds = GlobalKey();

  @override
  void dispose() {
    _pull.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _slide(double to, {double speed = 0}) async {
    // The buttons under the drawer must be laid out before the page can scroll
    // to them.
    afterFrame(this, () => _look(to == 1));
    if (context.calm) {
      _pull.value = to;
    } else {
      await _pull
          .animateWith(
            SpringSimulation(
              SpringDescription(mass: 1, stiffness: 170, damping: to == 0 ? 27 : 19),
              _pull.value,
              to,
              speed,
            ),
          )
          .orCancel
          .catchError((_) {});
    }
    if (mounted && to == 0 && _pull.value.abs() < .02) setState(() => _open = null);
  }

  void _toggle(String part) {
    Buzz.tap(context);
    if (_open == part) {
      _slide(0);
      return;
    }
    // Only one drawer is open at a time. Another one is shut at once.
    setState(() => _open = part);
    _pull.value = 0;
    _slide(1);
  }

  /// Scrolls down until the buttons under an open drawer show, or back up to
  /// the cabinet when the drawer shuts.
  void _look(bool out) {
    final deeds = _deeds.currentContext?.findRenderObject();
    if (!_scroll.hasClients) return;
    final under = out && deeds != null
        ? Glide.atRest(() => RenderAbstractViewport.of(deeds).getOffsetToReveal(deeds, 1)).offset +
              (1 - _pull.value) * OpenDrawer.depth +
              18
        : 0.0;
    final to = math.max(0.0, under);
    if ((to - _scroll.offset).abs() < 1) return;
    context.calm
        ? _scroll.jumpTo(to)
        : _scroll.animateTo(to, duration: const Duration(milliseconds: 460), curve: Moves.ease);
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
    final low = [
      for (final e in parts.entries)
        if (e.value <= lowMark) e.key,
    ];
    final light = IndoorLight.of(context);
    final title = SceneTitle(
      switch (low.length) {
        0 => 'Enough of everything',
        1 => '${low.first} is low',
        _ => '${low.length} drawers run low',
      },
      above: 'The store',
      below: low.length < 2
          ? 'Pull a drawer to look inside'
          : (low.length == 2
                ? '${low.first} and ${Fmt.inside(low.last)}'
                : '${low.first} and ${low.length - 1} more'),
      ink: light.ink,
      size: 31,
    );
    final open = _open;
    final notes = [
      for (final j in store.assignedTo(context.me.id))
        if (j.doneAt != null && now.difference(j.doneAt!).inDays < 7 && j.fixed != null) j,
    ]..sort((a, b) => b.doneAt!.compareTo(a.doneAt!));
    return SceneHome(
      title: 'Store',
      height: 456,
      ink: light.ink,
      edge: SceneEdge.flat,
      controller: _scroll,
      headline: title,
      scene: Cabinet(
        parts: parts,
        clear: SceneTitle.clearOf(context, title),
        open: open,
        pull: _pull,
        onPull: _drag,
        onDrop: _drop,
        onTap: _toggle,
      ),
      children: [
        if (open != null) ...[
          OpenDrawer(
            key: const ValueKey('drawer'),
            part: open,
            count: parts[open] ?? 0,
            pull: _pull,
            onPull: (by) => _drag(open, by),
            onDrop: _drop,
          ),
          AnimatedBuilder(
            key: const ValueKey('handling'),
            animation: _pull,
            builder: (context, child) => ClipRect(
              child: Align(
                alignment: Alignment.topCenter,
                heightFactor: _pull.value.clamp(0.0, 1.0),
                child: Opacity(opacity: _pull.value.clamp(0.0, 1.0), child: child),
              ),
            ),
            child: _Handling(
              deeds: _deeds,
              part: open,
              count: parts[open] ?? 0,
              went: wentTo(open, store.all),
              onChanged: (n) => store.restock(open, n - (parts[open] ?? 0)),
              onShut: () => _toggle(open),
            ),
          ),
        ],
        if (low.isNotEmpty) ...[
          SectionHead(
            'Running low',
            key: const ValueKey('low'),
            top: open == null ? 22 : Gap.section,
          ),
          for (final part in low)
            CampusRow(
              // Keeps each rolling number with its part when the rows move.
              key: ValueKey(part),
              title: part,
              sub: switch (wentTo(part, store.all).firstOrNull?.job) {
                final job? => 'The last one went to ${job.place}',
                null => 'None went out lately',
              },
              leading: PartPicture(part),
              trailing: RollingNumber(parts[part]!, style: T.figure.size(25)),
              onTap: () => _open == part ? _slide(1) : _toggle(part),
              rule: part != low.last,
            ),
        ],
        if (notes.isNotEmpty) ...[
          const SectionHead('On your cards this week'),
          for (final (i, j) in notes.indexed)
            CampusRow(
              key: ValueKey(j.id),
              title: j.fixed!,
              sub: '${j.title}, ${j.place}',
              onTap: () => context.openLink(AppLink(LinkKind.job, j.id)),
              rule: i < notes.length - 1,
            ),
        ],
      ],
    );
  }
}

/// Under the open drawer: how many there are, take out, put in, and where the
/// last ones went.
class _Handling extends StatelessWidget {
  const _Handling({
    required this.deeds,
    required this.part,
    required this.count,
    required this.went,
    required this.onChanged,
    required this.onShut,
  });
  final Key deeds;
  final String part;
  final int count;
  final List<({Job job, int n})> went;
  final ValueChanged<int> onChanged;
  final VoidCallback onShut;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final low = count <= lowMark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(part, style: T.title.size(22)),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      if (low)
                        Padding(
                          padding: const EdgeInsets.only(right: 5),
                          child: Icon(Icons.error_rounded, size: 18, color: h.bad),
                        ),
                      Flexible(
                        child: Text(
                          stockWord(count),
                          style: T.body.weight(low ? 620 : 440).tint(low ? h.bad : h.inkSoft),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Counter(
              value: count,
              max: 999,
              what: part,
              onChanged: (n) {
                Buzz.tick(context);
                onChanged(n);
              },
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          key: deeds,
          children: [
            Expanded(
              child: CampusButton(
                'Put in 10',
                icon: Icons.add_rounded,
                tone: Tone.quiet,
                onTap: () {
                  Buzz.tap(context);
                  onChanged(count + 10);
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: CampusButton(
                'Shut it',
                icon: Icons.keyboard_arrow_up_rounded,
                tone: Tone.quiet,
                onTap: onShut,
              ),
            ),
          ],
        ),
        if (went.isNotEmpty) ...[
          const SectionHead('Where they went'),
          for (final (i, (:job, :n)) in went.take(3).indexed)
            CampusRow(
              title: '$n for ${job.place}',
              sub: '${job.title}, ${Fmt.dayIn(job.doneAt!, context.watchNow())}',
              onTap: () => context.openLink(AppLink(LinkKind.job, job.id)),
              rule: i < math.min(3, went.length) - 1,
            ),
        ],
      ],
    );
  }
}
