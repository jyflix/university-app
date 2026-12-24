import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../campus/campus.dart';
import '../campus/clock.dart';
import '../campus/people.dart';
import '../campus/session.dart';
import 'hues.dart';
import 'type.dart';

/// Corner radii. Controls are soft; slips of paper are crisp.
abstract final class Corners {
  static const control = 16.0;
  static const card = 20.0;
  static const sheet = 30.0;
  static const paper = 5.0;

  static ShapeBorder soft([double r = card, BorderSide side = BorderSide.none]) =>
      RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(r), side: side);
}

abstract final class Gap {
  /// Side margin of every page.
  static const page = 20.0;
  static const section = 28.0;
}

ThemeData campusTheme(Role? role, Brightness brightness) {
  final h = Hues.of(role, brightness);
  final scheme = ColorScheme.fromSeed(
    seedColor: h.bloom,
    brightness: brightness,
  ).copyWith(
    primary: h.bloom,
    onPrimary: h.onBloom,
    surface: h.ground,
    onSurface: h.ink,
    onSurfaceVariant: h.inkSoft,
    outline: h.line,
    outlineVariant: h.line,
    error: h.bad,
  );
  final text = TextTheme(
    displayLarge: T.display,
    headlineLarge: T.hero,
    headlineMedium: T.title,
    titleLarge: T.title,
    titleMedium: T.heading,
    titleSmall: T.lead,
    bodyLarge: T.body,
    bodyMedium: T.body,
    bodySmall: T.small,
    labelLarge: T.label,
    labelMedium: T.small,
    labelSmall: T.tiny,
  ).apply(bodyColor: h.ink, displayColor: h.ink);

  return ThemeData(
    brightness: brightness,
    colorScheme: scheme,
    fontFamily: 'Anek',
    textTheme: text,
    scaffoldBackgroundColor: h.ground,
    canvasColor: h.ground,
    dividerColor: h.line,
    splashFactory: InkSparkle.splashFactory,
    highlightColor: Colors.transparent,
    splashColor: h.bloom.withValues(alpha: .12),
    iconTheme: IconThemeData(color: h.ink, size: 22),
    extensions: [h],
    appBarTheme: AppBarTheme(
      backgroundColor: h.ground,
      foregroundColor: h.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: T.heading.tint(h.ink),
      systemOverlayStyle: overlayFor(onDark: h.dark),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: h.paper,
      surfaceTintColor: Colors.transparent,
      modalBackgroundColor: h.paper,
      shape: const RoundedSuperellipseBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(Corners.sheet))),
    ),
    dialogTheme: DialogThemeData(backgroundColor: h.paper, surfaceTintColor: Colors.transparent, shape: Corners.soft(26)),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: h.bloom,
      selectionColor: h.bloom.withValues(alpha: .25),
      selectionHandleColor: h.bloom,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: h.well,
      hintStyle: T.body.tint(h.inkFaint),
      labelStyle: T.body.tint(h.inkSoft),
      floatingLabelStyle: T.small.tint(h.bloomText),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(Corners.control), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(Corners.control), borderSide: BorderSide(color: h.bloom, width: 2)),
      errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(Corners.control), borderSide: BorderSide(color: h.bad, width: 1.5)),
      focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(Corners.control), borderSide: BorderSide(color: h.bad, width: 2)),
      errorStyle: T.small.tint(h.bad),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: h.bloom,
      inactiveTrackColor: h.well,
      thumbColor: h.bloom,
      overlayColor: h.bloom.withValues(alpha: .14),
      trackHeight: 6,
      valueIndicatorTextStyle: T.label.tint(h.onBloom),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? h.onBloom : h.paper),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? h.bloom : h.inkFaint.withValues(alpha: .55)),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
    }),
  );
}

/// Status bar icons that read on a dark or a light top edge.
SystemUiOverlayStyle overlayFor({required bool onDark}) => (onDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
    .copyWith(statusBarColor: Colors.transparent, systemNavigationBarColor: Colors.transparent);

extension CampusContext on BuildContext {
  Hues get hues => Theme.of(this).extension<Hues>()!;

  /// The campus, for calling actions. To rebuild when something changes, watch
  /// its store: `context.watch<OutpassStore>()`.
  Campus get campus => read<Campus>();

  Session get session => read<Session>();

  /// The person signed in.
  Person get me => read<Session>().me;

  /// The campus time now, rebuilding as it moves.
  DateTime watchNow() => watch<CampusClock>().now;
}
