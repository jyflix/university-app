import '../../../core/core.dart';

/// Tells a scene whether its page stands still and on top. While pages change
/// hardly anything is seen, so whatever has to grow had better wait.
mixin InView<T extends StatefulWidget> on State<T> {
  Animation<double>? _comes, _covers;
  bool _on = true;

  /// The page has come to rest on top, or it is on its way or covered.
  void inView(bool on);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route?.animation == _comes && route?.secondaryAnimation == _covers) return;
    _forgetRoute();
    _comes = route?.animation?..addStatusListener(_look);
    _covers = route?.secondaryAnimation?..addStatusListener(_look);
    _look();
  }

  void _look([AnimationStatus? _]) {
    final on = (_comes?.isCompleted ?? true) && (_covers?.isDismissed ?? true);
    if (on != _on) inView(_on = on);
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
