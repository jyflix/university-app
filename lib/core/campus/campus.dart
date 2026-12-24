import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'admissions.dart';
import 'board.dart';
import 'canteen.dart';
import 'classroom.dart';
import 'clock.dart';
import 'gate.dart';
import 'health.dart';
import 'hostel.dart';
import 'inbox.dart';
import 'library.dart';
import 'people.dart';
import 'store.dart';
import 'timetable.dart';
import 'transit.dart';

/// The whole university: one clock, one set of desks, one save file.
///
/// Every desk holds a reference back here, so an action at one of them can
/// reach the others. When the warden stamps a pass, the student, the guardian
/// and the gate all hear about it.
class Campus {
  Campus({CampusClock? clock, this.persist = true}) : clock = clock ?? CampusClock() {
    for (final s in stores) {
      s.campus = this;
    }
  }

  final CampusClock clock;

  /// Turned off in tests.
  final bool persist;

  final people = PeopleStore();
  final inbox = InboxStore();
  final timetable = TimetableStore();
  final leave = LeaveStore();
  final attendance = AttendanceStore();
  final work = WorkStore();
  final exams = ExamStore();
  final polls = PollStore();
  final outpass = OutpassStore();
  final hostel = HostelStore();
  final jobs = JobStore();
  final gate = GateStore();
  final safety = SafetyStore();
  final canteen = CanteenStore();
  final wallet = WalletStore();
  final finance = FinanceStore();
  final library = LibraryStore();
  final transit = TransitStore();
  final health = HealthStore();
  final admissions = AdmissionStore();
  final board = BoardStore();
  final chat = ChatStore();
  final papers = PaperStore();
  final grove = GroveStore();

  /// People come first: the others look them up while seeding.
  late final List<CampusStore> stores = [
    people, inbox, timetable, leave, attendance, work, exams, polls, outpass, hostel, jobs, gate, //
    safety, canteen, wallet, finance, library, transit, health, admissions, board, chat, papers, grove,
  ];

  static const _saveKey = 'campus.v1';
  int _ids = 0;
  Timer? _saveTimer;
  bool _ready = false;

  String nextId(String prefix) => '$prefix-n${++_ids}';

  /// Opens today's campus: the saved one if it is from today, a fresh one
  /// otherwise. The demo day always starts with something to do.
  Future<void> open() async {
    if (persist) {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_saveKey);
      if (raw != null && _load(raw)) {
        _ready = true;
        return;
      }
    }
    reset();
  }

  void reset() {
    _ids = 0;
    for (final s in stores) {
      s.seed();
    }
    _ready = true;
    scheduleSave();
  }

  bool _load(String raw) {
    try {
      final json = jsonDecode(raw) as Json;
      if (!sameDay(fromMs(json['day'])!, clock.now)) return false;
      _ids = json['ids'] as int;
      for (final s in stores) {
        s.fromJson((json[s.key] as Map).cast<String, dynamic>());
      }
      return true;
    } catch (e) {
      debugPrint('Could not read the saved campus, starting fresh: $e');
      return false;
    }
  }

  String encode() => jsonEncode({
        'day': toMs(clock.today),
        'ids': _ids,
        for (final s in stores) s.key: s.toJson(),
      });

  /// Restores a campus written by [encode]. Returns false if it cannot.
  @visibleForTesting
  bool decode(String raw) => _load(raw);

  void scheduleSave() {
    if (!persist || !_ready) return;
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 700), saveNow);
  }

  Future<void> saveNow() async {
    if (!persist || !_ready) return;
    _saveTimer?.cancel();
    _saveTimer = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_saveKey, encode());
  }

  void dispose() {
    _saveTimer?.cancel();
    clock.dispose();
    for (final s in stores) {
      s.dispose();
    }
  }
}
