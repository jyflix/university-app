import '../../../core/core.dart';

/// The theme for pages that lie on the dark teal top of the warden's desk. It
/// is always a dark theme. With [night] the teal is a little darker.
ThemeData deskTheme({required bool night}) {
  final base = campusTheme(Role.warden, Brightness.dark), h = base.extension<Hues>()!;
  final top = night ? const Color(0xFF0B2A2C) : const Color(0xFF12494B);
  Color over(double share) => Color.lerp(top, const Color(0xFFFFFFFF), share)!;
  return base.copyWith(
    scaffoldBackgroundColor: top,
    bottomSheetTheme: base.bottomSheetTheme.copyWith(modalBackgroundColor: over(.05)),
    inputDecorationTheme: base.inputDecorationTheme.copyWith(
      fillColor: over(.11),
      hintStyle: T.body.tint(const Color(0xFF8FB0AD)),
    ),
    extensions: [
      Hues(
        ground: top,
        paper: over(.08),
        well: over(.11),
        ink: h.ink,
        inkSoft: const Color(0xFFBFD6D3),
        inkFaint: const Color(0xFF8FB0AD),
        line: over(.17),
        bloom: h.bloom,
        onBloom: h.onBloom,
        bloomText: const Color(0xFF7FE0DA),
        bloomWash: over(.12),
        pollen: h.pollen,
        good: h.good,
        goodWash: h.goodWash,
        warn: h.warn,
        warnWash: h.warnWash,
        bad: h.bad,
        badWash: h.badWash,
        dark: true,
      ),
    ],
  );
}
