import '../../../core/core.dart';

/// The colours of a blueprint. By night the paper is a deep blue and the lines
/// glow a little less.
@immutable
class PlanInk {
  const PlanInk._(this.paper, this.shade, this.line, this.soft, this.mark, this.ring);
  factory PlanInk.of(BuildContext context) => context.hues.dark ? _night : _day;

  static const _day = PlanInk._(
    Color(0xFF2264AE),
    Color(0xFF184C8C),
    Color(0xFFFFFFFF),
    Color(0xFFB9DAF7),
    Color(0xFFFFD84D),
    Color(0xFF14386B),
  );
  static const _night = PlanInk._(
    Color(0xFF0D2A52),
    Color(0xFF07182F),
    Color(0xFFDCEBFA),
    Color(0xFF7FA6CF),
    Color(0xFFFFD25A),
    Color(0xFF04101F),
  );

  /// The sheet, and its darker corners.
  final Color paper, shade;

  /// For the main lines, and for fainter ones such as measurements.
  final Color line, soft;

  /// For what concerns you: your jobs, and the way to the next one.
  final Color mark;

  /// For the ring that a coffee cup has left on the drawing.
  final Color ring;
}
