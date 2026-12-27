import 'dart:io';

import 'package:campus/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'shots.dart';

/// How the phone is set up, from the environment variable `LOOK`. So the same
/// journeys can be run for people with other needs:
///
///     LOOK=calm,dark,small flutter test test/flows
///
/// - `calm`: motion is turned down in the settings of the app.
/// - `still`: animations are turned off in the settings of the phone. Flutter
///   then runs them twenty times as fast.
/// - `dark`: the phone is in dark mode.
/// - `small`: a small screen with large text.
/// - `iphone`: the phone is an iPhone, and not one with Android.
///
/// `iphone` counts for every test, through the `testWidgets` in `tests.dart`.
/// `Journey` knows the others as well, [stage] only `calm`.
final looks = {...?Platform.environment['LOOK']?.split(',')};

/// A campus for tests, with the example day and nothing saved to disk. Its clock
/// stands still at [at], or else on Tuesday, 14 July 2026, at 10:20. [role] is
/// signed in, or nobody when it is null.
({Campus campus, Session session}) testCampus({DateTime? at, Role? role}) {
  final campus = Campus(
    clock: CampusClock.fixed(at ?? DateTime(2026, 7, 14, 10, 20)),
    persist: false,
  )..reset();
  final session = Session(campus, persist: false);
  if (role != null) session.enter(role);
  addTearDown(campus.dispose);
  return (campus: campus, session: session);
}

/// Wraps [child] in everything a page expects, without the tabs and the rest of
/// the app. For tests of a single page:
///
///     usePhone(tester);
///     final t = testCampus(role: Role.student);
///     await tester.pumpWidget(
///       stage(campus: t.campus, session: t.session, child: const MenuPage()),
///     );
///     await settle(tester);
///
/// [calm] turns motion down. Links do nothing unless [onLink] takes them. For
/// the whole app, and for more than one role, there is `Journey`.
Widget stage({
  required Campus campus,
  required Session session,
  required Widget child,
  Brightness brightness = Brightness.light,
  bool calm = false,
  double textScale = 1,
  void Function(BuildContext, AppLink)? onLink,
}) => RepaintBoundary(
  key: shotKey,
  child: CampusScope(
    campus: campus,
    session: session,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: campusTheme(session.role, brightness),
      builder: (context, page) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: calm || looks.contains('calm'),
          textScaler: TextScaler.linear(textScale),
        ),
        child: Ambient(
          child: LinkScope(
            open: onLink ?? (_, _) {},
            child: Material(
              type: MaterialType.transparency,
              child: ToastHost(person: session.me, child: page!),
            ),
          ),
        ),
      ),
      home: child,
    ),
  ),
);

/// Lets the app run for [by], which is enough for a page to open. Use it instead
/// of `pumpAndSettle`, which would never return: clouds, faces and other small
/// motion never stop.
Future<void> settle(WidgetTester tester, [Duration by = const Duration(seconds: 2)]) async {
  await tester.pump();
  for (var t = Duration.zero; t < by; t += const Duration(milliseconds: 100)) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Moves [page] up by [by] pixels, or down when it is negative, the way a thumb
/// does: from near its lower edge. In the middle there may be a scene that
/// reacts to the finger itself.
Future<void> scrollOn(WidgetTester tester, Finder page, double by) =>
    tester.dragFrom(tester.getRect(page).bottomCenter - const Offset(0, 40), Offset(0, -by));
