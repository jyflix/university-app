import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../ui/rows.dart' show SectionHead;
import 'glide_box.dart';
import 'motion.dart';

/// Moves its child to its new place when the things around it come, go or
/// change their size at one stroke. A newcomer, or something that has grown,
/// opens room for itself, and what has gone is seen a moment longer while the
/// others close over it. What moves or grows by itself, a little on every frame,
/// is only followed.
///
/// Pages, piles, headings and rows of the kit are made of these. A list needs
/// nothing but a key for every row, so that it is known again in its new place.
class Glide extends StatefulWidget {
  const Glide({super.key, this.fresh, required this.child});

  /// It has just come to a page that was there before. When null, that is found
  /// out from the [Glide] around it.
  final bool? fresh;
  final Widget child;

  /// Whether something that is built now comes to a page that was there before.
  /// Then it is brought in by a [Glide], and needs no beginning of its own.
  static bool comes(BuildContext context) =>
      context.findAncestorStateOfType<_GlideState>()?._comes ?? false;

  /// Measures where things will lie once they have come to rest, for scrolling
  /// to one of them.
  static R atRest<R>(R Function() measure) => RenderGlide.atRest(measure);

  @override
  State<Glide> createState() => _GlideState();
}

/// What lies on a page, from top to bottom, as a sliver. Each part is a [Glide],
/// so when one comes, goes or grows, the others move out of its way. Headings
/// are known by their words, whatever they count. Other parts of the same kind
/// that come and go want a key.
class GlideList extends StatefulWidget {
  const GlideList({super.key, required this.children});
  final List<Widget> children;

  @override
  State<GlideList> createState() => _GlideListState();
}

class _GlideListState extends State<GlideList> with _Parts {
  // The boundary of a Glide is inside of it: from outside it would never be
  // painted when only its place has changed.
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

  /// How often something has changed its place among the others.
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

/// The most of [now] that has followed each other in the same order [before].
/// Anything else would have to pass over the others, so it goes there and comes
/// here instead.
Set<Object> _inOrder(List<Object> before, List<Object> now) {
  final at = {for (final (i, one) in before.indexed) one: i};
  final both = [
    for (final one in now)
      if (at.containsKey(one)) one,
  ];
  // The longest row that ends with each of them: how many are in it, and which
  // comes before.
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

  /// It, or something that it lies on, has just come.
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
