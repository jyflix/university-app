import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'campus.dart';
import 'link.dart';
import 'people.dart';
import 'store.dart';

/// Who is signed in on this phone, and the settings of the app. It is saved
/// apart from the [Campus], so both outlast a new example day.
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
  bool _met = false;
  AppLink? _pending;

  Role? get role => _role;
  bool get signedIn => _role != null;

  /// Whoever was signed in most recently.
  Role? get last => _last;

  /// The person signed in. After [leave] it is still whoever that was, for pages
  /// that are just closing. Fails when nobody has ever signed in.
  Person get me => campus.people.persona((_role ?? _last)!);

  /// Whether they have found out that touching their own face leads to the other
  /// roles. Until then the app gives a hint. See [meet].
  bool get met => _met;

  ThemeMode get look => _look;
  set look(ThemeMode v) => _set(() => _look = v);

  /// Fewer and simpler animations, on top of the system setting.
  bool get calm => _calm;
  set calm(bool v) => _set(() => _calm = v);

  bool get haptics => _haptics;
  set haptics(bool v) => _set(() => _haptics = v);

  /// Whether the campus moves on its own: orders arrive, buses roll, people
  /// reply. See [LiveCampus].
  bool get live => _live;
  set live(bool v) => _set(() => _live = v);

  /// Notes that the hint about the face is not needed again, see [met].
  void meet() {
    if (!_met) _set(() => _met = true);
  }

  /// Signs in as [role]. With [open], the new home opens that item first.
  void enter(Role role, {AppLink? open}) => _set(() {
    _role = _last = role;
    _pending = open;
  });

  /// Signs out. The app then shows the list of roles.
  void leave() => _set(() {
    _role = null;
    _pending = null;
  });

  /// The link that was given to [enter], for the new home to open. The second
  /// call returns null.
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

  /// Reads the saved session. Whatever is missing or cannot be read keeps its
  /// default.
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
          'met': _met,
        }),
      );
    } catch (e) {
      debugPrint('Could not save the session: $e');
    }
  }
}
