import '../fmt.dart';
import 'board.dart';
import 'inbox.dart';
import 'link.dart';
import 'people.dart';
import 'store.dart';
import 'university.dart';

/// Something that a building is supplied with and that can fail.
enum Supply {
  water('Water', 'No water'),
  power('Power', 'No power'),
  wifi('Wi-Fi', 'No Wi-Fi');

  const Supply(this.label, this.gone);
  final String label;

  /// The words for its absence: `No water`.
  final String gone;
}

/// One supply that is off in one building for a while.
class Outage {
  Outage({
    required this.id,
    required this.supply,
    required this.placeId,
    required this.why,
    required this.byId,
    required this.from,
    required this.until,
    this.noticeId,
  });
  final String id;
  final Supply supply;
  final String placeId;

  /// The reason: `The tank is being cleaned`.
  final String why;
  final String byId;
  final DateTime from;

  /// When it is back. If it was switched on early, the time when that was done.
  DateTime until;

  /// The notice about it on the board.
  final String? noticeId;

  bool isOff(DateTime now) => !from.isAfter(now) && now.isBefore(until);
  bool isAhead(DateTime now) => from.isAfter(now);
}

/// Water, power and Wi-Fi of the buildings, and when they are off.
///
/// Switching something off puts up a notice ([Campus.board]) for the roles that
/// use the building and for the technician. They hear when it takes longer and
/// when it is back, and then the notice comes down.
class OutageStore extends CampusStore {
  @override
  String get key => 'outages';

  final List<Outage> all = [];

  /// Outages that are on now or still to come, by the time they begin.
  List<Outage> get open => [
    for (final o in all)
      if (now.isBefore(o.until)) o,
  ]..sort((a, b) => a.from.compareTo(b.from));

  Iterable<Outage> offAt(String placeId) => all.where((o) => o.placeId == placeId && o.isOff(now));
  Outage? off(Supply supply, String placeId) =>
      offAt(placeId).where((o) => o.supply == supply).firstOrNull;

  /// The roles that hear about an outage in a building, by the id of the place.
  static const concerns = <String, Set<Role>>{
    'kaveri': {Role.student, Role.warden},
    'banyan': {Role.student, Role.teacher},
    'library': {Role.student, Role.librarian},
    'canteen': {Role.student, Role.cafeteria},
    'clinic': {Role.health},
    'admin': {Role.admin, Role.accounts, Role.admissions},
    'gate': {Role.security},
    'bus': {Role.transport},
  };

  /// Switches [supply] off in a building and puts a notice about it on the board.
  /// If it is off already, that outage is returned and nothing changes.
  Outage switchOff(
    Supply supply,
    String placeId, {
    required DateTime until,
    required String why,
    required String byId,
  }) {
    if (off(supply, placeId) case final o?) return o;
    final place = University.place(placeId).name;
    final n = campus.board.post(
      title: '${supply.gone} in $place',
      body: _word(why, until),
      byId: byId,
      kind: placeId == 'kaveri' ? NoticeKind.hostel : NoticeKind.urgent,
      audience: {...?concerns[placeId], Role.facilities},
    );
    final o = Outage(
      id: campus.nextId('out'),
      supply: supply,
      placeId: placeId,
      why: why,
      byId: byId,
      from: now,
      until: until,
      noticeId: n.id,
    );
    all.insert(0, o);
    commit();
    return o;
  }

  String _word(String why, DateTime until) => '$why. It is back ${Fmt.at(until, now)}.';

  /// Makes an outage last longer. The notice changes, and those concerned hear
  /// about it.
  void extend(String id, Duration by) {
    final o = open.where((o) => o.id == id).firstOrNull;
    if (o == null) return;
    o.until = o.until.add(by);
    if (o.noticeId case final id?) campus.board.rewrite(id, _word(o.why, o.until));
    _tell(
      o,
      '${o.supply.gone} until ${Fmt.time(o.until)}',
      'It takes longer in ${University.place(o.placeId).name}. ${o.why}.',
    );
    commit();
  }

  /// Ends an outage early, or cancels one that has not begun. The notice comes
  /// down, and those concerned hear about it.
  void switchOn(String id) {
    final o = open.where((o) => o.id == id).firstOrNull;
    if (o == null) return;
    final begun = o.isOff(now);
    if (o.noticeId case final id? when campus.board.notices.any((n) => n.id == id)) {
      campus.board.removeNotice(id);
    }
    if (begun) {
      o.until = now;
      _tell(
        o,
        '${o.supply.label} is back',
        'In ${University.place(o.placeId).name}, since ${Fmt.time(now)}.',
      );
    } else {
      all.remove(o);
      _tell(
        o,
        '${o.supply.label} stays on',
        'Nothing is switched off in ${University.place(o.placeId).name} after all.',
      );
    }
    commit();
  }

  void _tell(Outage o, String title, String body) {
    for (final role in concerns[o.placeId] ?? const <Role>{}) {
      if (Cast.byRole[role] != o.byId) {
        campus.inbox.sendRole(
          role,
          glyph: InboxGlyph.job,
          title: title,
          body: body,
          link: AppLink(LinkKind.map, o.placeId),
        );
      }
    }
  }

  /// Takes down the notices about outages whose time is over. The live campus
  /// calls this.
  void runOut() {
    final up = {for (final n in campus.board.notices) n.id};
    for (final o in all) {
      if (!now.isBefore(o.until) && up.contains(o.noticeId)) campus.board.removeNotice(o.noticeId!);
    }
  }

  @override
  void turned(Duration by) {
    runOut();
    notifyListeners();
  }

  @override
  void seed() {
    // The warden's notice about the water tank belongs to this outage.
    final dry = campus.board.waterOff;
    all
      ..clear()
      ..add(
        Outage(
          id: 'out-1',
          supply: Supply.water,
          placeId: 'kaveri',
          why: 'The east tank is being cleaned',
          byId: Cast.fixer,
          from: dayPlus(dry, 0, 11 * 60),
          until: dayPlus(dry, 0, 13 * 60),
          noticeId: 'nt-2',
        ),
      );
    notifyListeners();
  }

  @override
  Json toJson() => {
    'all': [
      for (final o in all)
        {
          'id': o.id,
          's': o.supply.name,
          'p': o.placeId,
          'w': o.why,
          'by': o.byId,
          'f': toMs(o.from),
          'u': toMs(o.until),
          'n': o.noticeId,
        },
    ],
  };

  @override
  void fromJson(Json json) {
    all
      ..clear()
      ..addAll(
        listOf(
          json['all'],
          (j) => Outage(
            id: j['id'] as String,
            supply: enumOf(Supply.values, j['s'], Supply.water),
            placeId: j['p'] as String,
            why: j['w'] as String,
            byId: j['by'] as String,
            from: fromMs(j['f'])!,
            until: fromMs(j['u'])!,
            noticeId: j['n'] as String?,
          ),
        ),
      );
    notifyListeners();
  }
}
