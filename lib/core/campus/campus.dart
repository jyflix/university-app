import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'admissions.dart';
import 'attendance.dart';
import 'blackboards.dart';
import 'board.dart';
import 'canteen.dart';
import 'chat.dart';
import 'clock.dart';
import 'exams.dart';
import 'finance.dart';
import 'gate.dart';
import 'grove.dart';
import 'health.dart';
import 'hostel.dart';
import 'inbox.dart';
import 'jobs.dart';
import 'leave.dart';
import 'library.dart';
import 'link.dart';
import 'outages.dart';
import 'outpass.dart';
import 'papers.dart';
import 'people.dart';
import 'polls.dart';
import 'safety.dart';
import 'store.dart';
import 'timetable.dart';
import 'transit.dart';
import 'wallet.dart';
import 'work.dart';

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
    this.clock.onTurn = (by) {
      for (final s in stores) {
        s.turned(by);
      }
      scheduleSave();
    };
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
  final blackboards = BlackboardStore();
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
  final outages = OutageStore();
  final chat = ChatStore();
  final papers = PaperStore();
  final grove = GroveStore();

  /// People come first: the others look them up while seeding. The doctor comes
  /// before the registers, for they know who has to rest. The inbox comes last,
  /// for it writes about the others.
  late final List<CampusStore> stores = [
    people,
    timetable,
    leave,
    health,
    attendance,
    work,
    exams,
    polls,
    blackboards,
    outpass,
    hostel,
    jobs,
    gate, //
    safety,
    canteen,
    wallet,
    finance,
    library,
    transit,
    admissions,
    board,
    outages,
    chat,
    papers,
    grove,
    inbox,
  ];

  /// The number goes up whenever the example day changes so much that a day
  /// saved by an older app would not fit any more.
  static const _saveKey = 'campus.v2';
  int _ids = 0;

  /// The day this campus was made for. Null before the first.
  DateTime? _day;

  /// Runs while something is not saved yet.
  Timer? _saveTimer;

  /// Whether midnight has passed since. The campus goes on as it is until
  /// somebody calls [reset].
  bool get over => _day != null && !sameDay(_day!, clock.now);

  String nextId(String prefix) => '$prefix-n${++_ids}';

  /// Whether the thing [link] points at is still there.
  bool has(AppLink link) {
    final id = link.id;
    if (id == null) return true;
    return switch (link.kind) {
      LinkKind.outpass => outpass.all.any((p) => p.id == id),
      LinkKind.order => canteen.orders.any((o) => o.id == id),
      LinkKind.register => timetable.sessionById(id) != null,
      LinkKind.work => work.all.any((a) => a.id == id),
      LinkKind.result => ExamStore.terms.any((t) => t.id == id),
      LinkKind.invoice => finance.all.any((i) => i.id == id),
      LinkKind.visitor => gate.visitors.any((v) => v.id == id),
      LinkKind.parcel => gate.parcels.any((p) => p.id == id),
      LinkKind.alert => safety.alerts.any((a) => a.id == id),
      LinkKind.job => jobs.all.any((j) => j.id == id),
      LinkKind.applicant => admissions.all.any((a) => a.id == id),
      // A reservation that is over leads to the desk.
      LinkKind.loan =>
        id.startsWith(Hold.mark) ||
            id.startsWith(BookWish.mark) ||
            library.loans.any((l) => l.id == id),
      LinkKind.trip => TransitStore.routes.any((r) => r.id == id),
      LinkKind.visit => health.visits.any((v) => v.id == id),
      LinkKind.notice => board.notices.any((n) => n.id == id),
      LinkKind.event => board.events.any((e) => e.id == id),
      LinkKind.thread => chat.threads.any((t) => t.id == id),
      LinkKind.leave => leave.all.any((l) => l.id == id),
      LinkKind.paper => papers.all.any((p) => p.id == id),
      LinkKind.found => board.found.any((f) => f.id == id),
      LinkKind.poll => polls.all.any((p) => p.id == id),
      LinkKind.bed => hostel.beds.any((b) => b.id == id),
      LinkKind.person || LinkKind.call || LinkKind.write => people.find(id) != null,
      _ => true,
    };
  }

  /// Opens today's campus: the saved one if it is from today, a fresh one
  /// otherwise. The example day always starts with something to do. Returns
  /// whether an older day was put away for it.
  Future<bool> open() async {
    String? raw;
    if (persist) {
      try {
        raw = (await SharedPreferences.getInstance()).getString(_saveKey);
      } catch (e) {
        debugPrint('Could not look for a saved campus: $e');
      }
    }
    if (raw != null && _load(raw)) return false;
    reset();
    return raw != null;
  }

  /// Starts the example day from the beginning.
  void reset() {
    _day = clock.today;
    _ids = 0;
    for (final s in stores) {
      s.seed();
    }
    scheduleSave();
  }

  /// All or nothing: the desks know each other's things, so one that cannot be
  /// read makes a fresh day of it.
  bool _load(String raw) {
    try {
      final json = jsonDecode(raw) as Json;
      final day = fromMs(json['day'])!;
      clock.shift = Duration(milliseconds: json['shift'] as int? ?? 0);
      if (!sameDay(day, clock.now)) throw const FormatException('it is from another day');
      _ids = json['ids'] as int;
      for (final s in stores) {
        s.fromJson((json[s.key] as Map).cast<String, dynamic>());
      }
      _day = day;
      return true;
    } catch (e) {
      debugPrint('Did not open the saved campus: $e');
      clock.shift = Duration.zero;
      return false;
    }
  }

  String encode() => jsonEncode({
    'day': toMs(_day),
    'shift': clock.shift.inMilliseconds,
    'ids': _ids,
    for (final s in stores) s.key: s.toJson(),
  });

  /// Restores a campus written by [encode]. Returns false if it cannot.
  @visibleForTesting
  bool decode(String raw) => _load(raw);

  /// On a living campus something changes every few seconds, and the whole text
  /// is written each time. So changes are collected for a while. The app calls
  /// [saveNow] before it goes to sleep.
  void scheduleSave() {
    if (persist && _day != null) _saveTimer ??= Timer(const Duration(seconds: 15), saveNow);
  }

  /// Writes down what has changed since the last time, if anything has. When
  /// that fails, the day goes on and is saved with the next change.
  Future<void> saveNow() async {
    if (_saveTimer == null) return;
    _saveTimer!.cancel();
    _saveTimer = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.setString(_saveKey, encode())) throw Exception('the phone refused');
    } catch (e) {
      debugPrint('Could not save the campus: $e');
    }
  }

  void dispose() {
    _saveTimer?.cancel();
    clock.dispose();
    for (final s in stores) {
      s.dispose();
    }
  }
}
