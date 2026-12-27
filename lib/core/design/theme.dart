import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoPageTransition, CupertinoPageTransitionsBuilder;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../campus/campus.dart';
import '../campus/clock.dart';
import '../campus/people.dart';
import '../campus/session.dart';
import '../motion/motion.dart';
import 'hues.dart';
import 'type.dart';

/// Corner radii. Controls are soft; slips of paper have corners of their own.
abstract final class Corners {
  static const control = 16.0;
  static const card = 20.0;
  static const sheet = 30.0;

  static ShapeBorder soft([double r = card, BorderSide side = BorderSide.none]) =>
      RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(r), side: side);
}

/// Distances that are the same on every page.
abstract final class Gap {
  /// Side margin of every page.
  static const page = 20.0;
  static const section = 28.0;
}

/// The theme of the app in the colours of [role]. Null is for the pages before
/// anybody has signed in.
ThemeData campusTheme(Role? role, Brightness brightness) {
  final h = Hues.of(role, brightness);
  final scheme = ColorScheme.fromSeed(seedColor: h.bloom, brightness: brightness).copyWith(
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
      shape: const RoundedSuperellipseBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(Corners.sheet)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: h.paper,
      surfaceTintColor: Colors.transparent,
      shape: Corners.soft(26),
    ),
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
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Corners.control),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Corners.control),
        borderSide: BorderSide(color: h.bloom, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Corners.control),
        borderSide: BorderSide(color: h.bad, width: 1.5),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Corners.control),
        borderSide: BorderSide(color: h.bad, width: 2),
      ),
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
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? h.onBloom : h.paper,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? h.bloom : h.inkFaint.withValues(alpha: .55),
      ),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: _Passage(_Sheets()),
        TargetPlatform.iOS: _Passage(CupertinoPageTransitionsBuilder()),
      },
    ),
  );
}

/// Goes from page to page with the transition [own]. With motion switched off a
/// page only fades in, unless a finger pulls it.
class _Passage extends PageTransitionsBuilder {
  const _Passage(this.own);
  final PageTransitionsBuilder own;

  @override
  Duration get transitionDuration => own.transitionDuration;

  @override
  Duration get reverseTransitionDuration => own.reverseTransitionDuration;

  @override
  DelegatedTransitionBuilder? get delegatedTransition =>
      (context, animation, secondary, snapshots, child) => context.calm
      ? child
      : own.delegatedTransition?.call(context, animation, secondary, snapshots, child);

  @override
  Widget buildTransitions<R>(
    PageRoute<R> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final fades = context.calm && !route.popGestureInProgress;
    if (fades && animation.isAnimating) return FadeTransition(opacity: animation, child: child);
    return own.buildTransitions(
      route,
      context,
      animation,
      fades ? kAlwaysDismissedAnimation : secondaryAnimation,
      child,
    );
  }
}

/// The transition for Android: pages slide over each other as on an iPhone.
/// Android's own transition fades both pages, and for a quarter of a second
/// there is nothing to see. Only the back gesture looks as Android draws it.
class _Sheets extends PageTransitionsBuilder {
  const _Sheets();

  /// Without snapshots, because a page that moves as a still picture hides what
  /// begins on it, and leaves ghosts of the slips that fly out of it.
  static const _pull = PredictiveBackPageTransitionsBuilder(allowSnapshotting: false);

  @override
  Duration get transitionDuration => const Duration(milliseconds: 440);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 380);

  @override
  Widget buildTransitions<R>(
    PageRoute<R> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    // Both transitions are always in the tree, one of them at rest. So the page
    // keeps its place there, and its state, when a finger takes over.
    const open = kAlwaysCompleteAnimation, uncovered = kAlwaysDismissedAnimation;
    final pulled = route.popGestureInProgress;
    return _pull.buildTransitions(
      route,
      context,
      pulled ? animation : open,
      pulled ? secondaryAnimation : uncovered,
      CupertinoPageTransition(
        primaryRouteAnimation: pulled ? open : animation,
        secondaryRouteAnimation: pulled ? uncovered : secondaryAnimation,
        linearTransition: false,
        child: child,
      ),
    );
  }
}

/// The style that keeps the icons of the status bar, and the buttons at the
/// bottom of an Android phone, readable on a dark or a light ground. When it is
/// set around the top of a page only, it counts for the status bar, and the
/// buttons follow the style of the whole app.
SystemUiOverlayStyle overlayFor({required bool onDark}) {
  final ground = onDark ? Brightness.dark : Brightness.light,
      icons = onDark ? Brightness.light : Brightness.dark;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarBrightness: ground,
    statusBarIconBrightness: icons,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: icons,
    // Otherwise Android 15 lays a strip in the colour of the launch screen
    // behind its three buttons.
    systemNavigationBarContrastEnforced: false,
  );
}

/// Short ways from a [BuildContext] to the colours, the campus and the person
/// signed in.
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
