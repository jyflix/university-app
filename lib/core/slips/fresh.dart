import 'dart:async';

import 'package:flutter/widgets.dart';

import '../motion/motion.dart';

/// Goes around a page that is opened from a piece of news. The newest mark on
/// the paper, such as a stamp, is made once more, so that the reader sees what
/// has happened.
class Fresh extends StatefulWidget {
  const Fresh({super.key, required this.child});
  final Widget child;

  @override
  State<Fresh> createState() => _FreshState();
}

class _FreshState extends State<Fresh> {
  /// What starts each mark, kept until the page has finished opening. Null from
  /// then on.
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

/// For the state of a mark on paper, such as a stamp or a punched hole, that a
/// [Fresh] page makes again.
mixin FreshMark<T extends StatefulWidget> on State<T> {
  /// Runs from 0, no mark at all, to 1, the finished mark.
  AnimationController get mark;

  /// Whether the mark is on the paper and is the latest one there.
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
