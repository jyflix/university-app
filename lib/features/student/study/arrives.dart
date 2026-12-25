import '../../../core/core.dart';

/// For a page on which something grows. While it comes in, a page is only a
/// picture of itself and nothing on it is seen to move, so the growing waits.
mixin Arrives<T extends StatefulWidget> on State<T> {
  Animation<double>? _way;
  bool _here = false;

  /// The page is in its place. Runs once.
  void arrived();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final way = ModalRoute.of(context)?.animation;
    if (way != _way) {
      _way?.removeStatusListener(_look);
      _way = way?..addStatusListener(_look);
    }
    _look();
  }

  void _look([AnimationStatus? _]) {
    // For its first frame a page is laid out unseen, as if it had arrived.
    if (_here || (ModalRoute.of(context)?.offstage ?? false) || !(_way?.isCompleted ?? true)) return;
    _here = true;
    arrived();
  }

  @override
  void dispose() {
    _way?.removeStatusListener(_look);
    super.dispose();
  }
}
