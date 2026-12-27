import '../../../core/core.dart';

/// Builds something for the [hour] of the campus. When the clock is moved, the
/// hour given to [builder] runs there in a few seconds, so that the light
/// changes like a film of a day played fast.
class GlidingHour extends StatefulWidget {
  const GlidingHour(this.hour, {super.key, required this.builder});
  final double hour;
  final Widget Function(double hour) builder;

  @override
  State<GlidingHour> createState() => _GlidingHourState();
}

class _GlidingHourState extends State<GlidingHour> {
  Duration _time = Duration.zero;

  @override
  void didUpdateWidget(GlidingHour old) {
    super.didUpdateWidget(old);
    _time = (old.hour - widget.hour).abs() > .3
        ? const Duration(milliseconds: 2600)
        : Duration.zero;
  }

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: widget.hour),
    duration: context.motion(_time),
    curve: Curves.easeInOutCubic,
    builder: (_, hour, _) => widget.builder(hour),
  );
}
