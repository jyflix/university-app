import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'app/app.dart';
import 'core/campus/campus.dart';
import 'core/campus/session.dart';

/// Restores the campus and whoever was signed in last, then starts the app.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
  final campus = Campus();
  final session = Session(campus);
  final newDay = await campus.open();
  await session.open();
  runApp(CampusApp(campus: campus, session: session, newDay: newDay));
}
