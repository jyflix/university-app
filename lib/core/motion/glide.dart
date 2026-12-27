import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../ui/rows.dart' show SectionHead;
import 'glide_box.dart';
import 'motion.dart';

/// Lets its child glide to its new place when the layout around it jumps because
/// something came, went or changed its size. A child that is new or has grown
/// opens room for itself. One that was removed stays visible for a moment while
/// the others close the gap. A child that already moves or grows a little on
/// every frame is left alone.
///
/// The pages, piles, headings and rows of the kit use this already. All a list
/// has to do is give every row a key, so that it is recognised in its new place.
class Glide extends StatefulWidget {
  const Glide({super.key, this.fresh, required this.child});

  /// Whether the child is new on a page that was there before. When null, the
  /// [Glide] around this one decides it: the child is new if it was built later.
  final bool? fresh;
  final Widget child;

  /// Whether a widget that is being built in this frame is new on a page that was
  /// there before. Then a [Glide] brings it in, and it needs no entrance of its
  /// own.
  static bool comes(BuildContext context) =>
      context.findAncestorStateOfType<_GlideState>()?._comes ?? false;

  /// Runs [measure] as if every glide were over, and returns its result. For
  /// finding the place to scroll to while things still move.
  static R atRest<R>(R Function() measure) => RenderGlide.atRest(measure);

  @override
  State<Glide> createState() => _GlideState();
}

/// The parts of a page, from top to bottom, as a sliver. Each part is a [Glide],
/// so when one comes, goes or grows, the others move out of its way. Headings
/// are recognised by their words, without the numbers in them. Other parts of
/// the same type need a key if they come and go.
class GlideList extends StatefulWidget {
  const GlideList({super.key, required this.children});
  final List<Widget> children;

  @override
  State<GlideList> createState() => _GlideListState();
}

class _GlideListState extends State<GlideList> with _Parts {
  // Every Glide has its repaint boundary inside. With one around it, it would
  // not be painted when only its place changes, and would not notice the move.
  @override
  Widget build(BuildContext context) => GlideFloor(
    child: SliverList(
      delegate: SliverChildListDelegate(_glides(widget.children), addRepaintBoundaries: false),
    ),
  );
}

/// The same as a [GlideList] for a part of a page: a heading and its rows, or
/// what a search has found.
class GlideColumn extends StatefulWidget {
  const GlideColumn({super.key, required this.children});
  final List<Widget> children;

  @override
  State<GlideColumn> createState() => _GlideColumnState();
}

class _GlideColumnState extends State<GlideColumn> with _Parts {
  @override
  Widget build(BuildContext context) => Glide(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: _glides(widget.children),
    ),
  );
}

mixin _Parts<T extends StatefulWidget> on State<T> {
  /// What was there the last time, from top to bottom.
  List<Object>? _before;

  /// How often each part has changed its order among the others. It is in the key,
  /// so a part that jumps over others is built as a new one.
  final _moves = <Object, int>{};

  static final _count = RegExp(r'\d+');

  List<Widget> _glides(List<Widget> children) {
    final alike = <Object, int>{}, before = _before;
    Object name(Widget part) {
      if (part.key case final key?) return (part.runtimeType, key);
      final kind = part is SectionHead ? part.title.replaceAll(_count, '') : part.runtimeType;
      return (kind, alike.update(kind, (n) => n + 1, ifAbsent: () => 0));
    }

    final names = _before = [for (final part in children) name(part)];
    final stays = before == null ? names.toSet() : _inOrder(before, names);
    for (final name in {...?before}.intersection({...names}).difference(stays)) {
      _moves.update(name, (n) => n + 1, ifAbsent: () => 1);
    }
    return [
      for (final (i, part) in children.indexed)
        Glide(
          key: ValueKey((names[i], _moves[names[i]])),
          fresh: !stays.contains(names[i]),
          child: part,
        ),
    ];
  }
}

/// The largest set of things in [now] that stood in the same order [before].
/// These can glide. Anything else would have to pass over the others, so it
/// disappears in its old place and appears in the new one.
Set<Object> _inOrder(List<Object> before, List<Object> now) {
  final at = {for (final (i, one) in before.indexed) one: i};
  final both = [
    for (final one in now)
      if (at.containsKey(one)) one,
  ];
  // For each of them, the longest run in the old order that ends with it: how
  // many are in the run, and which one comes before it.
  final length = <int>[], last = <int>[];
  var end = -1;
  for (var i = 0; i < both.length; i++) {
    var most = 0, from = -1;
    for (var k = i - 1; k >= most; k--) {
      if (length[k] > most && at[both[k]]! < at[both[i]]!) (most, from) = (length[k], k);
    }
    length.add(most + 1);
    last.add(from);
    if (end < 0 || length[i] > length[end]) end = i;
  }
  return {for (var i = end; i >= 0; i = last[i]) both[i]};
}

class _GlideState extends State<Glide> {
  final _born = SchedulerBinding.instance.currentSystemFrameTimeStamp;
  late final _GlideState? _around;
  late final bool _fresh;

  /// Whether this, or a [Glide] around it, is new on the page in this very frame.
  bool get _comes =>
      _born == SchedulerBinding.instance.currentSystemFrameTimeStamp &&
      (_fresh || (_around?._comes ?? false));

  @override
  void initState() {
    super.initState();
    _around = context.findAncestorStateOfType<_GlideState>();
    _fresh = widget.fresh ?? (_around != null && _around._born != _born);
  }

  @override
  Widget build(BuildContext context) => GlideBox(
    calm: context.calm,
    fresh: _fresh,
    letters: MediaQuery.textScalerOf(context),
    scroll: Scrollable.maybeOf(context)?.position,
    child: GlideSheet(child: widget.child),
  );
}
