import 'package:material_ui/material_ui.dart';

import '../campus/people.dart';
import 'role_look.dart';

/// Every colour a screen may use. Read it with `context.hues`.
@immutable
class Hues extends ThemeExtension<Hues> {
  const Hues({
    required this.ground,
    required this.paper,
    required this.well,
    required this.ink,
    required this.inkSoft,
    required this.inkFaint,
    required this.line,
    required this.bloom,
    required this.onBloom,
    required this.bloomText,
    required this.bloomWash,
    required this.pollen,
    required this.good,
    required this.goodWash,
    required this.warn,
    required this.warnWash,
    required this.bad,
    required this.badWash,
    required this.dark,
  });

  factory Hues.of(Role? role, Brightness brightness) {
    final look = RoleLook.of(role ?? Role.student);
    if (brightness == Brightness.dark) {
      return Hues(
        ground: const Color(0xFF14101B),
        paper: const Color(0xFF211B2B),
        well: const Color(0xFF2D2639),
        ink: const Color(0xFFF5F1FA),
        inkSoft: const Color(0xFFBDB4CD),
        inkFaint: const Color(0xFF968CA8),
        line: const Color(0xFF373044),
        bloom: look.bloomNight,
        onBloom: const Color(0xFF17101F),
        bloomText: look.bloomNight,
        bloomWash: Color.alphaBlend(
          look.bloomNight.withValues(alpha: .16),
          const Color(0xFF211B2B),
        ),
        pollen: look.pollen,
        good: const Color(0xFF66D39A),
        goodWash: const Color(0xFF1B3A2C),
        warn: const Color(0xFFFFC05A),
        warnWash: const Color(0xFF40301A),
        bad: const Color(0xFFFF8A80),
        badWash: const Color(0xFF45211F),
        dark: true,
      );
    }
    return Hues(
      ground: const Color(0xFFF4F2F7),
      paper: const Color(0xFFFFFFFF),
      well: const Color(0xFFEBE7F0),
      ink: const Color(0xFF1C1726),
      inkSoft: const Color(0xFF574F65),
      inkFaint: const Color(0xFF6A6177),
      line: const Color(0xFFDFD9E7),
      bloom: look.bloom,
      onBloom: look.darkOnBloom ? const Color(0xFF1C1726) : const Color(0xFFFFFFFF),
      bloomText: look.bloomText,
      bloomWash: Color.alphaBlend(look.bloom.withValues(alpha: .11), const Color(0xFFFFFFFF)),
      pollen: look.pollen,
      good: const Color(0xFF1B7A4B),
      goodWash: const Color(0xFFDDF3E6),
      warn: const Color(0xFF8F5600),
      warnWash: const Color(0xFFFFEBC7),
      bad: const Color(0xFFB92B20),
      badWash: const Color(0xFFFFE1DD),
      dark: false,
    );
  }

  /// Page background.
  final Color ground;

  /// Sheets and rows that sit on the ground.
  final Color paper;

  /// Recessed areas: fields, tracks, unselected chips.
  final Color well;

  final Color ink;
  final Color inkSoft;
  final Color inkFaint;
  final Color line;

  /// The signed-in role's colour. Fill with it, put [onBloom] on top.
  final Color bloom;
  final Color onBloom;

  /// The role's colour for text and icons on [ground] or [paper].
  final Color bloomText;
  final Color bloomWash;
  final Color pollen;

  /// Something lying on top of a [well], such as the thumb of a switch.
  Color get raised => dark ? const Color(0xFF4A415B) : paper;

  final Color good;
  final Color goodWash;
  final Color warn;
  final Color warnWash;
  final Color bad;
  final Color badWash;
  final bool dark;

  /// Violet office ink, the colour of every rubber stamp on campus.
  static const stampInk = Color(0xFF4A2DB0);
  static const stampRed = Color(0xFFA91F18);

  /// Text on coloured slip paper is always dark, in both themes.
  static const slipInk = Color(0xFF241C30);
  static const slipInkSoft = Color(0xFF5A4F68);

  /// Eight colours for courses, book spines, posters and other categories.
  /// The order keeps neighbours apart for colour-blind readers in both themes.
  static const _tones = [
    Color(0xFF2F6FE0),
    Color(0xFFE4602A),
    Color(0xFF1E9E86),
    Color(0xFFE0A100),
    Color(0xFFD65A9E),
    Color(0xFF2F8A2F),
    Color(0xFF6D55D8),
    Color(0xFFC93A3A),
  ];
  static const _nightTones = [
    Color(0xFF4C8DF0),
    Color(0xFFE8713C),
    Color(0xFF1FAE94),
    Color(0xFFC79316),
    Color(0xFFE0609E),
    Color(0xFF3FA544),
    Color(0xFF9684F0),
    Color(0xFFE25C56),
  ];

  /// The colour of category [index], always the same one. After the eighth they
  /// begin again.
  Color tone(int index) => (dark ? _nightTones : _tones)[index % _tones.length];

  /// The same category colour in its strong daytime form, for painted objects.
  static Color toneSolid(int index) => _tones[index % _tones.length];

  /// Dark ink or white, whichever reads better on [fill].
  static Color on(Color fill) => fill.computeLuminance() > .24 ? slipInk : const Color(0xFFFFFFFF);

  @override
  Hues copyWith() => this;

  @override
  Hues lerp(Hues? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return Hues(
      ground: c(ground, other.ground),
      paper: c(paper, other.paper),
      well: c(well, other.well),
      ink: c(ink, other.ink),
      inkSoft: c(inkSoft, other.inkSoft),
      inkFaint: c(inkFaint, other.inkFaint),
      line: c(line, other.line),
      bloom: c(bloom, other.bloom),
      onBloom: c(onBloom, other.onBloom),
      bloomText: c(bloomText, other.bloomText),
      bloomWash: c(bloomWash, other.bloomWash),
      pollen: c(pollen, other.pollen),
      good: c(good, other.good),
      goodWash: c(goodWash, other.goodWash),
      warn: c(warn, other.warn),
      warnWash: c(warnWash, other.warnWash),
      bad: c(bad, other.bad),
      badWash: c(badWash, other.badWash),
      dark: t < .5 ? dark : other.dark,
    );
  }
}
