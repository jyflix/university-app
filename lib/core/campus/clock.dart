import 'dart:async';

import 'package:flutter/foundation.dart';

import 'store.dart';

/// The campus clock. Everything on screen that depends on "now" reads it, so
/// the whole university can be moved to another hour for a demo or a test.
class CampusClock extends ChangeNotifier {
  CampusClock({DateTime Function()? source}) : _source = source ?? DateTime.now;

  CampusClock.fixed(DateTime at) : _source = (() => at);

  final DateTime Function() _source;
  Duration _shift = Duration.zero;
  Timer? _timer;

  DateTime get now => _source().add(_shift);
  DateTime get today => dateOnly(now);

  /// Hour of day as a fraction: 13.5 is half past one.
  double get hour => now.hour + now.minute / 60 + now.second / 3600;

  /// After the last class and before the first light.
  bool get dark => now.hour >= 17 || now.hour < 6;

  bool get followsDevice => _shift == Duration.zero;

  Duration get shift => _shift;
  set shift(Duration value) {
    if (value == _shift) return;
    _shift = value;
    notifyListeners();
  }

  /// Moves the campus to [hour] today. The clock keeps running from there.
  void jumpTo(double hour) {
    final real = _source();
    final target = dateOnly(real).add(Duration(seconds: (hour * 3600).round()));
    shift = target.difference(real);
  }

  void followDevice() => shift = Duration.zero;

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
