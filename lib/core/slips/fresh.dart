import 'dart:async';

import 'package:flutter/widgets.dart';

import '../motion/motion.dart';

/// Around a page that is opened because of news about the thing on it. The
/// newest mark on the paper is made once more, in front of whoever was told.
class Fresh extends StatefulWidget {
  const Fresh({super.key, required this.child});
  final Widget child;

  @override
  State<Fresh> createState() => _FreshState();
}

class _FreshState extends State<Fresh> {
  /// Marks that wait until the page lies still. Null from then on.
  List<VoidCallback>? _waiting = [];
  late final Timer _still;

  @override
  void initState() {
    super.initState();
    _still = Timer(Moves.settle, () {
      final marks = _waiting!;
      _waiting = null;
      for (final make in marks) {
        make();
      }
    });
  }

  @override
  void dispose() {
    _still.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _News(this, child: widget.child);
}

class _News extends InheritedWidget {
  const _News(this.page, {required super.child});
  final _FreshState page;

  @override
  bool updateShouldNotify(_News old) => false;
}

/// A mark on paper that a [Fresh] page makes again.
mixin FreshMark<T extends StatefulWidget> on State<T> {
  /// From nothing to the finished mark.
  AnimationController get mark;

  /// Whether it is on the paper, and nothing newer is.
  bool get newest;

  bool _looked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_looked) return;
    _looked = true;
    final waiting = context.getInheritedWidgetOfExactType<_News>()?.page._waiting;
    if (waiting == null || !newest || context.calm) return;
    mark.value = 0;
    waiting.add(() {
      if (mounted) mark.forward();
    });
  }
}
