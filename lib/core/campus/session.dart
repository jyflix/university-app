import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'campus.dart';
import 'link.dart';
import 'people.dart';
import 'store.dart';

/// Who is holding the phone, and how they like it.
class Session extends ChangeNotifier {
  Session(this.campus, {this.persist = true});

  final Campus campus;
  final bool persist;

  static const _key = 'session.v1';

  Role? _role;
  Role? _last;
  ThemeMode _look = ThemeMode.system;
  bool _calm = false;
  bool _haptics = true;
  bool _live = true;
  bool _welcomed = false;
  bool _met = false;
  AppLink? _pending;

  Role? get role => _role;
  bool get signedIn => _role != null;

  /// Whoever was signed in most recently.
  Role? get last => _last;

  /// The person signed in. A page still on its way out after [leave] goes on
  /// showing whoever that was.
  Person get me => campus.people.persona((_role ?? _last)!);

  /// True once the opening has been seen.
  bool get welcomed => _welcomed;

  /// True once they know that their face opens the way to the other roles.
  bool get met => _met;

  ThemeMode get look => _look;
  set look(ThemeMode v) => _set(() => _look = v);

  /// Fewer and simpler animations, on top of the system setting.
  bool get calm => _calm;
  set calm(bool v) => _set(() => _calm = v);

  bool get haptics => _haptics;
  set haptics(bool v) => _set(() => _haptics = v);

  /// Lets the campus move on its own: orders arrive, buses roll, people reply.
  bool get live => _live;
  set live(bool v) => _set(() => _live = v);

  void finishWelcome() => _set(() => _welcomed = true);

  void meet() {
    if (!_met) _set(() => _met = true);
  }

  /// Signs in as [role]. With [open], the new home opens that item first.
  void enter(Role role, {AppLink? open}) => _set(() {
        _role = _last = role;
        _pending = open;
      });

  /// Back to the garden where you pick a role.
  void leave() => _set(() {
        _role = null;
        _pending = null;
      });

  /// The link a new home should open, handed out once.
  AppLink? takePending() {
    final link = _pending;
    _pending = null;
    return link;
  }

  void _set(VoidCallback change) {
    change();
    notifyListeners();
    _save();
  }

  /// Picks up where the phone was put down. What an older app did not save, or
  /// saved in another way, is as it is at first.
  Future<void> open() async {
    if (!persist) return;
    try {
      final raw = (await SharedPreferences.getInstance()).getString(_key);
      if (raw == null) return;
      final j = jsonDecode(raw) as Json;
      _role = Role.values.asNameMap()[j['role']];
      _last = Role.values.asNameMap()[j['last']] ?? _role;
      _look = enumOf(ThemeMode.values, j['look'], ThemeMode.system);
      _calm = j['calm'] == true;
      _haptics = j['haptics'] != false;
      _live = j['live'] != false;
      _welcomed = j['welcomed'] == true;
      _met = j['met'] == true;
      notifyListeners();
    } catch (e) {
      debugPrint('Could not read the saved session: $e');
    }
  }

  Future<void> _save() async {
    if (!persist) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          _key,
          jsonEncode({
            'role': _role?.name,
            'last': _last?.name,
            'look': _look.name,
            'calm': _calm,
            'haptics': _haptics,
            'live': _live,
            'welcomed': _welcomed,
            'met': _met,
          }));
    } catch (e) {
      debugPrint('Could not save the session: $e');
    }
  }
}
