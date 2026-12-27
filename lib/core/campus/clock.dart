import 'dart:async';

import 'package:flutter/foundation.dart';

import 'store.dart';

/// The campus clock. Everything that depends on the time reads it, so the whole
/// university can be moved to another hour for a demo or a test. While it runs,
/// it tells its listeners every 15 seconds that time has passed.
class CampusClock extends ChangeNotifier {
  CampusClock({DateTime Function()? source}) : _source = source ?? DateTime.now;

  /// A clock that stands still at [at], for tests.
  CampusClock.fixed(DateTime at) : _source = (() => at);

  final DateTime Function() _source;
  Duration _shift = Duration.zero;
  Timer? _timer;

  DateTime get now => _source().add(_shift);
  DateTime get today => dateOnly(now);

  /// Hour of day as a fraction: 13.5 is half past one.
  double get hour => now.hour + now.minute / 60 + now.second / 3600;

  /// Whether it is dark outside: from five in the afternoon until six.
  bool get dark => now.hour >= 17 || now.hour < 6;

  /// Whether most of the campus sleeps: from ten in the evening until six.
  bool get night => now.hour >= 22 || now.hour < 6;

  /// Whether the campus has the same time as the phone.
  bool get followsDevice => _shift == Duration.zero;

  /// How far the campus is ahead of the phone, negative when it is behind.
  /// Setting it does not call [onTurn], which is right for a saved campus.
  Duration get shift => _shift;
  set shift(Duration value) {
    if (value == _shift) return;
    _shift = value;
    notifyListeners();
  }

  /// Called with the difference when somebody turns the clock by hand. [Campus]
  /// passes it on to every store.
  void Function(Duration by)? onTurn;

  /// Turns the clock to [hour], a fraction as in [CampusClock.hour], on the day
  /// the phone has. It runs on from there.
  void jumpTo(double hour) {
    final real = _source();
    _turn(dayPlus(real, 0, (hour * 60).round()).difference(real));
  }

  /// Turns the clock back to the time of the phone.
  void followDevice() => _turn(Duration.zero);

  void _turn(Duration to) {
    final by = to - _shift;
    shift = to;
    if (by != Duration.zero) onTurn?.call(by);
  }

  void start() {
    _timer ??= Timer.periodic(const Duration(seconds: 15), (_) => notifyListeners());
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }
}
