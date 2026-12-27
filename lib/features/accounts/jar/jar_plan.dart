import 'dart:math' as math;

import '../../../core/core.dart';

/// Where everything on the counter stands, for a scene of one size.
@immutable
class JarPlan {
  JarPlan(this.size, {required this.clear});
  final Size size;

  /// Where the headline ends, in pixels from the top.
  final double clear;

  /// The line where things at the back of the counter stand.
  late final double counter = size.height - (size.height < 400 ? 52 : 62);

  /// The front edge of the counter.
  double get edge => size.height - 20;

  late final double tall = math.min(counter + 16 - clear - 10, size.width * .6);
  late final double wide = tall * .82;

  /// Middle of the jar's foot when nobody touches it.
  late final Offset foot = Offset(size.width * .565, counter + 16);

  /// How far the jar slides before it starts to tip.
  double get slide => size.width * .115;

  // Heights on the glass, measured from the foot: negative is up.
  double get floor => -tall * .035;
  double get shoulder => -tall * .76;
  double get mouth => -tall * .96;

  /// Height of the liquid when every rupee is in.
  double get full => tall * .64;
  double get neck => wide * .3;

  Rect get window => Rect.fromLTRB(
    size.width * .05,
    clear + (size.height < 400 ? 14 : 20),
    size.width * .445,
    counter - 34,
  );
  Offset get spike => Offset(size.width * .1, counter + 10);
  Rect get calculator =>
      Rect.fromLTWH(size.width * .165, counter - 4, math.min(74, size.width * .18), 34);
  Rect get till => Rect.fromLTRB(size.width * .845, counter - 40, size.width * 1.1, counter + 12);

  Rect get jarBox =>
      Rect.fromCenter(center: foot + Offset(0, -tall / 2), width: wide + 12, height: tall + 8);

  /// The inside of the glass, measured from the middle of the jar's foot.
  late final Path inside = _outline(wide / 2 - 5, neck - 4, floor);
  late final Path glass = _outline(wide / 2, neck, 0);

  Path _outline(double half, double neck, double foot) {
    final low = foot - tall * .1, high = shoulder;
    return Path()
      ..moveTo(-half * .8, foot)
      ..quadraticBezierTo(-half * .98, foot, -half, low)
      ..lineTo(-half, high + tall * .06)
      ..cubicTo(-half, high - tall * .08, -neck, high - tall * .05, -neck, mouth + tall * .07)
      ..lineTo(-neck, mouth)
      ..lineTo(neck, mouth)
      ..lineTo(neck, mouth + tall * .07)
      ..cubicTo(neck, high - tall * .05, half, high - tall * .08, half, high + tall * .06)
      ..lineTo(half, low)
      ..quadraticBezierTo(half * .98, foot, half * .8, foot)
      ..close();
  }

  @override
  bool operator ==(Object other) => other is JarPlan && other.size == size && other.clear == clear;

  @override
  int get hashCode => Object.hash(size, clear);
}

/// The colours of the accounts office at one [hour] of the day, in the light or
/// the dark theme. The sky in the window follows the hour too.
@immutable
class OfficeLight {
  const OfficeLight(this.hour, {required this.dark});
  final double hour;
  final bool dark;

  SkyTone get sky => SkyTone.at(hour, dim: dark ? .22 : 0);

  /// How brightly the lamp burns, 0 to 1.
  double get lamp => dark ? math.max(.6, SkyTone.at(hour).night) : SkyTone.at(hour).night;

  Color get wall => _in(const Color(0xFF66355F), const Color(0xFF2F1838));
  Color get wallDeep => _in(const Color(0xFF542A50), const Color(0xFF26132F));
  Color get wood => _in(const Color(0xFFC87A45), const Color(0xFF8A4F36));
  Color get woodLight => _in(const Color(0xFFE39A60), const Color(0xFFA96644));
  Color get woodDark => _in(const Color(0xFF8F4C2C), const Color(0xFF59301F));
  Color get brass => _in(const Color(0xFFE9B949), const Color(0xFFD09A3C));
  Color get brassDark => _in(const Color(0xFFB27F22), const Color(0xFF8C611C));
  Color get cream => _in(const Color(0xFFFFF4E2), const Color(0xFFE6D5BD));

  Color _in(Color day, Color night) => dark ? night : Color.lerp(day, night, lamp * .45)!;

  /// The colour [c] as it looks in the present light.
  Color on(Color c) => Color.lerp(c, const Color(0xFF1E1030), dark ? .24 : lamp * .12)!;

  @override
  bool operator ==(Object other) =>
      other is OfficeLight && other.hour == hour && other.dark == dark;

  @override
  int get hashCode => Object.hash(hour, dark);
}
