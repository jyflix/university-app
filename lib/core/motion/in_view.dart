import 'package:flutter/widgets.dart';

/// Tells a widget whether its page is open and on top. While one page changes to
/// another nobody looks at the details, so animations had better wait until the
/// page stands still.
mixin InView<T extends StatefulWidget> on State<T> {
  ModalRoute<Object?>? _route;
  Animation<double>? _comes, _covers;
  bool? _on;
  bool _been = false;

  /// Called when that changes. [on] is true when the page stands still and on
  /// top, false when it is moving or covered.
  void inView(bool on) {}

  /// Called once, when the page stands still for the first time.
  void arrived() {}

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
    if (_route?.animation != _comes || _route?.secondaryAnimation != _covers) {
      _forgetRoute();
      _comes = _route?.animation?..addStatusListener(_look);
      _covers = _route?.secondaryAnimation?..addStatusListener(_look);
    }
    _look();
  }

  void _look([AnimationStatus? _]) {
    // For its first frame a page is laid out unseen, as if it had arrived.
    if (_route?.offstage ?? false) return;
    final on = (_comes?.isCompleted ?? true) && (_covers?.isDismissed ?? true);
    if (on == _on) return;
    inView(_on = on);
    if (!on || _been) return;
    _been = true;
    arrived();
  }

  void _forgetRoute() {
    _comes?.removeStatusListener(_look);
    _covers?.removeStatusListener(_look);
  }

  @override
  void dispose() {
    _forgetRoute();
    super.dispose();
  }
}

/// For things that move by themselves once: waits until the person has scrolled
/// far enough to see them.
mixin InSight<T extends StatefulWidget> on State<T>, InView<T> {
  ScrollPosition? _scroll;
  bool _here = false, _met = false;

  /// Called once, when most of the widget is on the screen for the first time and
  /// the page stands still.
  void sighted() {}

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scroll = Scrollable.maybeOf(context)?.position;
    if (scroll == _scroll) return;
    _scroll?.removeListener(_watch);
    _scroll = scroll?..addListener(_watch);
  }

  @override
  void inView(bool on) {
    super.inView(on);
    _here = on;
    // Its place on the screen is only known when the frame is over.
    if (on && !_met) WidgetsBinding.instance.addPostFrameCallback((_) => _watch());
  }

  void _watch() {
    if (_met || !_here || !mounted) return;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || !box.attached) return;
    final top = box.localToGlobal(Offset.zero).dy;
    if (top + box.size.height * .62 > MediaQuery.sizeOf(context).height ||
        top + box.size.height < 0) {
      return;
    }
    _met = true;
    _scroll?.removeListener(_watch);
    sighted();
  }

  @override
  void dispose() {
    _scroll?.removeListener(_watch);
    super.dispose();
  }
}
