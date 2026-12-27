import 'dart:async';

import '../fmt.dart';
import 'canteen.dart';
import 'link.dart';
import 'people.dart';
import 'store.dart';

/// Picture shown next to an inbox item.
enum InboxGlyph {
  pass,
  food,
  classes,
  work,
  money,
  visitor,
  parcel,
  alert,
  job,
  book,
  bus,
  health,
  notice,
  event,
  leave,
  paper,
  hostel,
  admission,
}

class InboxItem {
  InboxItem({
    required this.id,
    required this.to,
    required this.title,
    required this.body,
    required this.at,
    required this.glyph,
    this.link,
    this.read = false,
  });
  final String id;
  final String to;
  final String title;
  final String body;
  final DateTime at;
  final InboxGlyph glyph;
  final AppLink? link;
  bool read;
}

/// What each person has been told. Every cross-role action lands here.
class InboxStore extends CampusStore {
  @override
  String get key => 'inbox';

  final List<InboxItem> _all = [];
  final _arrivals = StreamController<InboxItem>.broadcast();

  /// Items as they arrive, for toasts.
  Stream<InboxItem> get arrivals => _arrivals.stream;

  List<InboxItem> of(String personId) => [
    for (final i in _all)
      if (i.to == personId) i,
  ];
  int unread(String personId) => _all.where((i) => i.to == personId && !i.read).length;

  /// Tells [to] something. News about a thing takes the place of what they were
  /// told about it before, so one thing never counts twice on the bell.
  void send({
    required String to,
    required String title,
    required String body,
    required InboxGlyph glyph,
    AppLink? link,
  }) {
    if (link?.id != null) _read((i) => i.to == to && i.link == link);
    final item = InboxItem(
      id: campus.nextId('in'),
      to: to,
      title: title,
      body: body,
      at: now,
      glyph: glyph,
      link: link,
    );
    _all.insert(0, item);
    // Everybody keeps their last forty.
    if (of(to).skip(40).firstOrNull case final old?) _all.remove(old);
    _arrivals.add(item);
    commit();
  }

  /// Tells whoever is signed in as [role].
  void sendRole(
    Role role, {
    required String title,
    required String body,
    required InboxGlyph glyph,
    AppLink? link,
  }) => send(to: Cast.byRole[role]!, title: title, body: body, glyph: glyph, link: link);

  /// [link] was taken back. Whoever has not read about it yet need not. With a
  /// [title], only that news about it was.
  void forget(AppLink link, {String? title}) {
    final had = _all.length;
    _all.removeWhere((i) => i.link == link && !i.read && (title == null || i.title == title));
    if (_all.length < had) commit();
  }

  void markRead(String id) {
    if (_read((i) => i.id == id)) commit();
  }

  /// [personId] has the thing itself in front of them. True when that is how
  /// they find out what happened to it.
  bool markSeen(String personId, AppLink link) {
    final news = _read((i) => i.to == personId && i.link == link);
    if (news) commit();
    return news;
  }

  /// Whether [personId] was told something about [link] and has not looked yet.
  bool hasNews(String personId, AppLink link) =>
      _all.any((i) => !i.read && i.to == personId && i.link == link);

  void markAllRead(String personId) {
    if (_read((i) => i.to == personId)) commit();
  }

  /// Whether there was anything unread among them.
  bool _read(bool Function(InboxItem) which) {
    var any = false;
    for (final i in _all) {
      if (!i.read && which(i)) any = i.read = true;
    }
    return any;
  }

  /// Comes after the other desks: every message fits what is on theirs.
  @override
  void seed() {
    _all.clear();
    final finance = campus.finance, late = finance.overdue.length;
    final soon = finance.outstanding.where((i) => i.due.isBefore(dayPlus(now, 7))).length - late;
    final enquiry = campus.admissions.all.first;
    final meal = Meal.around(campus.clock.hour);
    var n = 0;
    void add(
      String to,
      int minutesAgo,
      InboxGlyph glyph,
      String title,
      String body, [
      AppLink? link,
      bool read = false,
    ]) {
      _all.add(
        InboxItem(
          id: 'in-s${n++}',
          to: to,
          title: title,
          body: body,
          at: ago(minutesAgo),
          glyph: glyph,
          link: link,
          read: read,
        ),
      );
    }

    add(
      Cast.student,
      12,
      InboxGlyph.parcel,
      'A parcel is waiting at Banyan Gate',
      'Hoopoe. Read out the code to collect it.',
      const AppLink(LinkKind.parcel, 'pc-1'),
    );
    add(
      Cast.student,
      95,
      InboxGlyph.work,
      'Semester 3 results are out',
      'Open them when you are ready.',
      const AppLink(LinkKind.result, 't3'),
    );
    add(
      Cast.student,
      1500,
      InboxGlyph.book,
      'A library book is due on ${Fmt.weekday(campus.library.loan('ln-1').dueAt)}',
      'Renew it from the library page.',
      const AppLink(LinkKind.loan, 'ln-1'),
      true,
    );
    add(
      Cast.guardian,
      40,
      InboxGlyph.pass,
      'Ira asked to go out',
      'Weekend at home. It needs your signature.',
      const AppLink(LinkKind.outpass, 'op-2'),
    );
    add(
      Cast.guardian,
      1300,
      InboxGlyph.money,
      'Mess fee is due on ${Fmt.date(finance.byId('iv-2').due)}',
      '₹9,800 for this quarter.',
      const AppLink(LinkKind.invoice, 'iv-2'),
    );
    add(
      Cast.teacher,
      180,
      InboxGlyph.work,
      '21 stack machines are waiting for marks',
      'CS201, section 2A.',
      const AppLink(LinkKind.work, 'w-2'),
    );
    add(
      Cast.warden,
      25,
      InboxGlyph.pass,
      'Two outpasses need your stamp',
      'Both already signed by a guardian.',
      const AppLink(LinkKind.outpass, 'op-3'),
    );
    add(
      Cast.warden,
      70,
      InboxGlyph.job,
      'Leaking tap in room 304',
      'It drips all night, and the drain is slow.',
      const AppLink(LinkKind.job, 'jb-1'),
    );
    add(
      Cast.guard,
      30,
      InboxGlyph.visitor,
      'Three visitors are expected',
      'Dr. Radhika Menon comes first.',
      const AppLink(LinkKind.visitor),
    );
    add(
      Cast.admin,
      300,
      InboxGlyph.leave,
      'Dr. Nalini Apte asked for leave',
      '2 days. Statistics conference in Kochi.',
      const AppLink(LinkKind.leave, 'lv-1'),
    );
    add(
      Cast.admissions,
      50,
      InboxGlyph.admission,
      'New enquiry from ${enquiry.city}',
      '${enquiry.name}, ${campus.admissions.programme(enquiry.programmeId).name}.',
      const AppLink(LinkKind.applicant),
    );
    add(
      Cast.librarian,
      90,
      InboxGlyph.book,
      'Four loans are overdue',
      'Send one reminder to all of them.',
      const AppLink(LinkKind.loan),
    );
    add(
      Cast.driver,
      45,
      InboxGlyph.bus,
      'Diversion at Lake Road',
      'Work on the water main. Three minutes longer.',
      const AppLink(LinkKind.trip, 'r-lake'),
    );
    add(
      Cast.accounts,
      65,
      InboxGlyph.money,
      '$late bills are late',
      'Another $soon fall due this week.',
      const AppLink(LinkKind.invoice),
    );
    add(
      Cast.doctor,
      10,
      InboxGlyph.health,
      'Two people are in the waiting room',
      'Token 7 has a fever and came first.',
      const AppLink(LinkKind.visit),
    );
    add(
      Cast.fixer,
      60,
      InboxGlyph.job,
      'Three jobs assigned to you',
      'One is marked urgent.',
      const AppLink(LinkKind.job),
    );
    add(
      Cast.cook,
      120,
      InboxGlyph.food,
      '${meal.label} headcount is in',
      '${campus.canteen.headcount(meal)} people eat in the mess.',
    );
    notifyListeners();
  }

  /// Nobody can hold the phone of the others, so what they were told is not
  /// kept for another time.
  @override
  Json toJson() => {
    'all': [
      for (final i in _all)
        if (Cast.byRole.containsValue(i.to))
          {
            'id': i.id,
            'to': i.to,
            't': i.title,
            'b': i.body,
            'at': toMs(i.at),
            'g': i.glyph.name,
            'l': i.link?.toString(),
            'r': i.read,
          },
    ],
  };

  @override
  void fromJson(Json json) {
    _all
      ..clear()
      ..addAll(
        listOf(
          json['all'],
          (j) => InboxItem(
            id: j['id'] as String,
            to: j['to'] as String,
            title: j['t'] as String,
            body: j['b'] as String,
            at: fromMs(j['at'])!,
            glyph: enumOf(InboxGlyph.values, j['g'], InboxGlyph.notice),
            link: j['l'] == null ? null : AppLink.parse(j['l'] as String),
            read: j['r'] as bool,
          ),
        ),
      );
    notifyListeners();
  }

  @override
  void dispose() {
    _arrivals.close();
    super.dispose();
  }
}
