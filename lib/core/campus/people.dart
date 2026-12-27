import 'package:flutter/foundation.dart';

import '../fmt.dart';
import 'store.dart';

/// The thirteen roles somebody can sign in with. Each has its own home screen,
/// colour and flower. [Cast] says who plays them.
enum Role {
  student('Student', 'Classes, food and hostel'),
  teacher('Teacher', 'Registers, marking and messages'),
  guardian('Guardian', 'Your child’s day and bills'),
  cafeteria('Cafeteria', 'Orders, dishes and takings'),
  security('Security', 'Gates, visitors and alerts'),
  warden('Warden', 'Outpasses, rooms and roll call'),
  admin('Admin', 'The whole campus at a glance'),
  admissions('Admissions', 'From first enquiry to first day'),
  librarian('Librarian', 'Loans, returns and seats'),
  transport('Transport', 'Buses, stops and passengers'),
  accounts('Accounts', 'Fees, dues and receipts'),
  health('Health centre', 'Patients, notes and medicines'),
  facilities('Facilities', 'Repairs all over campus');

  const Role(this.label, this.line);

  final String label;

  /// What this role has to do with, in a few words.
  final String line;
}

/// What a drawn [Face] has on its head.
enum Hair { crop, side, curls, bob, long, bun, braid, bald, turban, scarf, cap }

/// What a drawn portrait looks like. `FaceAvatar` paints it. [skin], [hairTone]
/// and [wear] are numbers of colours in its palettes.
@immutable
class Face {
  const Face({
    this.skin = 2,
    this.hair = Hair.crop,
    this.hairTone = 0,
    this.wear = 0,
    this.glasses = false,
    this.beard = false,
    this.bindi = false,
  });

  /// An everyday young face. The same [seed] always gives the same one.
  factory Face.seeded(int seed, {Hair? hair}) {
    final d = Dice(seed * 31 + 7);
    const everyday = [Hair.crop, Hair.side, Hair.curls, Hair.bob, Hair.long, Hair.bun, Hair.braid];
    final picked = d.pick(everyday);
    return Face(
      skin: d.next(5),
      hair: hair ?? picked,
      hairTone: d.chance(.7) ? 0 : 1,
      wear: d.next(8),
      glasses: d.chance(.24),
    );
  }

  factory Face.fromJson(List<Object?> j) => Face(
    skin: j[0] as int,
    hair: enumOf(Hair.values, j[1], Hair.crop),
    hairTone: j[2] as int,
    wear: j[3] as int,
    glasses: j[4] as bool,
    beard: j[5] as bool,
    bindi: j[6] as bool,
  );

  final int skin;
  final Hair hair;
  final int hairTone;
  final int wear;
  final bool glasses;
  final bool beard;
  final bool bindi;

  List<Object> toJson() => [skin, hair.name, hairTone, wear, glasses, beard, bindi];
}

/// Somebody in the directory of the university: a student, a guardian or a
/// member of staff.
class Person {
  Person({
    required this.id,
    required this.name,
    required this.role,
    required this.title,
    required this.face,
    this.honorific,
    this.section,
    this.roll,
    this.room,
    this.guardianId,
    this.wardId,
    this.phone = '',
    this.blood,
    this.allergies = const [],
    this.busRouteId,
  });

  final String id;
  String name;
  final String? honorific;
  final Role role;
  String title;
  final Face face;

  /// The class of a student, for example `CS-2A`. Null for everybody else.
  final String? section;
  final int? roll;

  /// Hostel room number, for example `206`. Null for day scholars and staff.
  /// The warden may move somebody.
  String? room;
  final String? guardianId;

  /// For a guardian: the student they look after.
  final String? wardId;
  final String phone;
  final String? blood;
  final List<String> allergies;
  final String? busRouteId;

  /// False while the registrar has paused their access.
  bool active = true;

  /// How often the campus card was replaced.
  int cardsLost = 0;

  String get first => name.split(' ').first;

  /// The name with the title in front of it, if there is one: `Dr. Menon`.
  String get styled => honorific == null ? name : '$honorific $name';

  /// Whether a search for [typed] finds them, by name, job, section or room.
  bool answersTo(String typed) => finds(typed, '$styled $title ${section ?? ''} ${room ?? ''}');

  /// Number printed on the ID card. Every new card has one of its own.
  String get cardNo => 'GU${stableHash(cardsLost == 0 ? id : '$id/$cardsLost') % 900000 + 100000}';
}

/// Ids of the thirteen people you can sign in as.
abstract final class Cast {
  static const student = 's-14';
  static const teacher = 'p-kavya';
  static const guardian = 'p-sunil';
  static const cook = 'p-joseph';
  static const guard = 'p-harpreet';
  static const warden = 'p-meera';
  static const admin = 'p-vikram';
  static const admissions = 'p-tashi';
  static const librarian = 'p-leela';
  static const driver = 'p-ganesh';
  static const accounts = 'p-priya';
  static const doctor = 'p-samuel';
  static const fixer = 'p-suraj';

  static const byRole = {
    Role.student: student,
    Role.teacher: teacher,
    Role.guardian: guardian,
    Role.cafeteria: cook,
    Role.security: guard,
    Role.warden: warden,
    Role.admin: admin,
    Role.admissions: admissions,
    Role.librarian: librarian,
    Role.transport: driver,
    Role.accounts: accounts,
    Role.health: doctor,
    Role.facilities: fixer,
  };

  /// The role in which somebody can be played. Null for everyone who cannot.
  static Role? roleOf(String? personId) =>
      byRole.entries.where((e) => e.value == personId).firstOrNull?.key;
}

/// The directory: everybody who studies, works or has a child here.
///
/// All other stores refer to people by their id and look them up here. The
/// registrar corrects names, replaces cards and pauses access. The admissions
/// desk adds new students, and [HostelStore] changes their rooms. Nobody gets a
/// message from here: whoever calls an action sends it.
class PeopleStore extends CampusStore {
  @override
  String get key => 'people';

  final Map<String, Person> _byId = {};

  Iterable<Person> get all => _byId.values;
  List<Person> get students => [
    for (final p in all)
      if (p.role == Role.student) p,
  ];
  List<Person> get staff => [
    for (final p in all)
      if (p.role != Role.student && p.role != Role.guardian) p,
  ];

  Person byId(String id) => _byId[id]!;

  /// Like [byId], but null when there is nobody with that id.
  Person? find(String? id) => id == null ? null : _byId[id];

  /// The person you are when you sign in as [role].
  Person persona(Role role) => byId(Cast.byRole[role]!);

  List<Person> section(String section) => [
    for (final p in all)
      if (p.section == section) p,
  ]..sort((a, b) => a.roll!.compareTo(b.roll!));

  /// The people who walk in and out through the gate on their own, for
  /// [LiveCampus]. Leaves out those who live in the hostel and need an outpass,
  /// guardians, guards, drivers, and everybody you can sign in as.
  List<Person> get commuters => [
    for (final p in all)
      if (p.room == null &&
          !const {Role.guardian, Role.security, Role.transport}.contains(p.role) &&
          !Cast.byRole.containsValue(p.id))
        p,
  ];

  List<Person> inRoom(String room) => [
    for (final p in all)
      if (p.room == room) p,
  ];

  List<Person> ofRole(Role role) => [
    for (final p in all)
      if (p.role == role) p,
  ];

  /// Everybody whose name, job, section or room matches [query]. Nobody when it
  /// is empty.
  List<Person> search(String query) => query.trim().isEmpty
      ? const []
      : [
          for (final p in all)
            if (p.answersTo(query)) p,
        ];

  /// Pauses somebody's access, or gives it back.
  void setActive(String id, bool active) {
    byId(id).active = active;
    commit();
  }

  /// Gives somebody a new campus card. It has a new number, and the old one stops
  /// being valid.
  void newCard(String id) {
    byId(id).cardsLost++;
    commit();
  }

  /// Corrects a name. The title of their guardian, which contains it, changes too.
  void rename(String id, String name) {
    _names[id] = name;
    _write(id, name);
    commit();
  }

  void _write(String id, String name) {
    byId(id).name = name;
    all.where((p) => p.wardId == id).firstOrNull?.title = 'Guardian of $name';
  }

  /// The corrected names, by the id of the person.
  final Map<String, String> _names = {};

  /// Writes down the room somebody lives in. Call [HostelStore.moveTo] instead:
  /// it checks that a bed is free and tells everybody concerned.
  void setRoom(String id, String room) {
    byId(id).room = _rooms[id] = room;
    commit();
  }

  /// Rooms that were given out since the day began.
  final Map<String, String> _rooms = {};

  /// Adds a new student to the directory and returns them. Without a [face] or a
  /// [phone] they get made-up ones.
  Person enrol({required String name, required String title, Face? face, String? phone}) {
    final n = _byId.length + 100;
    final p = Person(
      id: 'n-$n',
      name: name,
      role: Role.student,
      title: title,
      face: face ?? Face.seeded(n),
      phone: phone ?? _phone(n),
    );
    _byId[p.id] = p;
    _enrolled.add(p);
    commit();
    return p;
  }

  final List<Person> _enrolled = [];

  /// A number for [seed] that belongs to nobody: in India none begins with a 1.
  static String _phone(int seed) =>
      '12${(seed * 7919 + 10007) % 90 + 10}0 555${(seed * 37) % 90 + 10}';

  @override
  void seed() {
    _byId.clear();
    _enrolled.clear();
    _names.clear();
    _rooms.clear();
    void add(Person p) => _byId[p.id] = p;

    add(
      Person(
        id: Cast.student,
        name: 'Ira Sen',
        role: Role.student,
        title: '2nd year, Computer Science',
        face: const Face(skin: 2, hair: Hair.bob, hairTone: 0, wear: 0),
        section: 'CS-2A',
        roll: 14,
        room: '206',
        guardianId: Cast.guardian,
        phone: '12300 55514',
        blood: 'B+',
        allergies: const ['Peanuts'],
        busRouteId: 'r-lake',
      ),
    );
    add(
      Person(
        id: Cast.teacher,
        name: 'Kavya Raman',
        honorific: 'Dr.',
        role: Role.teacher,
        title: 'Associate professor, Computer Science',
        face: const Face(skin: 3, hair: Hair.bun, hairTone: 0, wear: 3, glasses: true, bindi: true),
        phone: '12840 55521',
        blood: 'O+',
      ),
    );
    add(
      Person(
        id: Cast.guardian,
        name: 'Sunil Sen',
        role: Role.guardian,
        title: 'Guardian of Ira Sen',
        face: const Face(skin: 2, hair: Hair.side, hairTone: 2, wear: 5, glasses: true),
        wardId: Cast.student,
        phone: '12310 55508',
      ),
    );
    add(
      Person(
        id: Cast.cook,
        name: 'Joseph D’Souza',
        role: Role.cafeteria,
        title: 'Head cook, Annapurna Canteen',
        face: const Face(skin: 3, hair: Hair.cap, hairTone: 0, wear: 7, beard: true),
        phone: '12220 55533',
        blood: 'A+',
      ),
    );
    add(
      Person(
        id: Cast.guard,
        name: 'Harpreet Singh',
        role: Role.security,
        title: 'Shift lead, Banyan Gate',
        face: const Face(skin: 1, hair: Hair.turban, hairTone: 0, wear: 4, beard: true),
        phone: '12150 55540',
        blood: 'O-',
      ),
    );
    add(
      Person(
        id: Cast.warden,
        name: 'Meera Kurup',
        role: Role.warden,
        title: 'Warden, Kaveri House',
        face: const Face(skin: 3, hair: Hair.long, hairTone: 0, wear: 2, bindi: true),
        phone: '12470 55562',
        blood: 'AB+',
      ),
    );
    add(
      Person(
        id: Cast.admin,
        name: 'Vikram Nayar',
        honorific: 'Dr.',
        role: Role.admin,
        title: 'Registrar',
        face: const Face(skin: 1, hair: Hair.side, hairTone: 1, wear: 6, beard: true),
        phone: '12990 55501',
        blood: 'A-',
      ),
    );
    add(
      Person(
        id: Cast.admissions,
        name: 'Tashi Bhutia',
        role: Role.admissions,
        title: 'Admissions counsellor',
        face: const Face(skin: 1, hair: Hair.crop, hairTone: 0, wear: 1),
        phone: '13330 55575',
        blood: 'B-',
      ),
    );
    add(
      Person(
        id: Cast.librarian,
        name: 'Leela Pinto',
        role: Role.librarian,
        title: 'Chief librarian, Peepal Library',
        face: const Face(skin: 2, hair: Hair.curls, hairTone: 2, wear: 3, glasses: true),
        phone: '12230 55518',
        blood: 'O+',
      ),
    );
    add(
      Person(
        id: Cast.driver,
        name: 'Ganesh Patil',
        role: Role.transport,
        title: 'Driver, Lake Road route',
        face: const Face(skin: 4, hair: Hair.crop, hairTone: 0, wear: 4, beard: true),
        phone: '12600 55529',
        blood: 'B+',
        busRouteId: 'r-lake',
      ),
    );
    add(
      Person(
        id: Cast.accounts,
        name: 'Priya Bansal',
        role: Role.accounts,
        title: 'Accounts officer',
        face: const Face(skin: 1, hair: Hair.braid, hairTone: 1, wear: 6),
        phone: '12290 55566',
        blood: 'A+',
      ),
    );
    add(
      Person(
        id: Cast.doctor,
        name: 'Samuel Ao',
        honorific: 'Dr.',
        role: Role.health,
        title: 'Resident doctor, Neem House',
        face: const Face(skin: 1, hair: Hair.side, hairTone: 0, wear: 7, glasses: true),
        phone: '14360 55537',
        blood: 'O+',
      ),
    );
    add(
      Person(
        id: Cast.fixer,
        name: 'Suraj Sawant',
        role: Role.facilities,
        title: 'Facilities technician',
        face: const Face(skin: 3, hair: Hair.curls, hairTone: 0, wear: 1, beard: true),
        phone: '12250 55544',
        blood: 'AB-',
      ),
    );

    const more = [
      (
        'p-arvind',
        'Arvind Bhosale',
        'Prof.',
        Role.teacher,
        'Professor, Computer Science',
        Face(skin: 2, hair: Hair.bald, hairTone: 2, wear: 4, glasses: true, beard: true),
      ),
      (
        'p-nalini',
        'Nalini Apte',
        'Dr.',
        Role.teacher,
        'Assistant professor, Mathematics',
        Face(skin: 1, hair: Hair.bun, wear: 1, glasses: true),
      ),
      (
        'p-thomas',
        'Thomas Varghese',
        'Prof.',
        Role.teacher,
        'Professor, Economics',
        Face(skin: 3, hair: Hair.side, hairTone: 2, wear: 5, beard: true),
      ),
      (
        'p-anjali',
        'Anjali Shenoy',
        'Dr.',
        Role.teacher,
        'Assistant professor, English',
        Face(skin: 2, hair: Hair.bob, hairTone: 1, wear: 6),
      ),
      (
        'p-devika',
        'Devika Pillai',
        null,
        Role.cafeteria,
        'Cook, Annapurna Canteen',
        Face(skin: 3, hair: Hair.cap, wear: 7),
      ),
      (
        'p-babu',
        'Babu Reddy',
        null,
        Role.security,
        'Guard, Banyan Gate',
        Face(skin: 4, hair: Hair.crop, hairTone: 2, wear: 4, beard: true),
      ),
      (
        'p-lalita',
        'Lalita Kumari',
        null,
        Role.security,
        'Guard, Palash Gate',
        Face(skin: 3, hair: Hair.bun, wear: 4),
      ),
      (
        'p-roshni',
        'Roshni Das',
        null,
        Role.health,
        'Nurse, Neem House',
        Face(skin: 2, hair: Hair.bun, hairTone: 1, wear: 7),
      ),
      (
        'p-vinay',
        'Vinay Solanki',
        null,
        Role.facilities,
        'Electrician',
        Face(skin: 3, hair: Hair.crop, wear: 5, beard: true),
      ),
      (
        'p-nisha',
        'Nisha Rawal',
        null,
        Role.warden,
        'Warden, Narmada House',
        Face(skin: 1, hair: Hair.braid, wear: 3),
      ),
      (
        'p-dilip',
        'Dilip Mahato',
        null,
        Role.transport,
        'Driver, Old Town route',
        Face(skin: 4, hair: Hair.side, hairTone: 2, wear: 4),
      ),
      (
        'p-esther',
        'Esther Lalrinpui',
        null,
        Role.transport,
        'Driver, Station route',
        Face(skin: 1, hair: Hair.braid, wear: 4),
      ),
    ];
    for (final (i, m) in more.indexed) {
      add(
        Person(
          id: m.$1,
          name: m.$2,
          honorific: m.$3,
          role: m.$4,
          title: m.$5,
          face: m.$6,
          phone: _phone(500 + i),
          blood: _bloods[i % _bloods.length],
        ),
      );
    }

    var n = 1;
    for (final (section, size, title) in const [
      ('CS-2A', 36, '2nd year, Computer Science'),
      ('CS-2B', 32, '2nd year, Computer Science'),
      ('CS-4A', 28, '4th year, Computer Science'),
    ]) {
      for (var roll = 1; roll <= size; roll++, n++) {
        if (section == 'CS-2A' && roll == 14) continue;
        final d = Dice(n * 97);
        final name = _students[n - 1];
        add(
          Person(
            id: 's-$n',
            name: name,
            role: Role.student,
            title: title,
            face: Face.seeded(n, hair: _hair[name.split(' ').first]),
            section: section,
            roll: roll,
            room: _roomFor(n),
            phone: _phone(n),
            blood: d.pick(_bloods),
            allergies: d.chance(.08)
                ? [
                    d.pick(const ['Peanuts', 'Dust', 'Penicillin', 'Shellfish']),
                  ]
                : const [],
            busRouteId: d.chance(.3) ? d.pick(const ['r-lake', 'r-town', 'r-station']) : null,
          ),
        );
      }
    }
    notifyListeners();
  }

  /// The hostel room of student number [n], or null for a day scholar. Kaveri
  /// House has five floors of eight rooms with two beds each. The first 79
  /// numbers live there, and one bed stays free.
  static String? _roomFor(int n) {
    if (n > 79) return null;
    final bed = n < 14 ? n - 1 : n - 2; // 0..77, Ira is placed by hand
    var room = 0;
    var seat = 0;
    // Skip one bed in room 206 for Ira and leave one empty bed in 508.
    for (var i = 0; i < 80; i++) {
      final r = i ~/ 2;
      if (r == 13 && i.isOdd) continue; // 206, second bed
      if (r == 39 && i.isOdd) continue; // 508, second bed
      if (seat == bed) {
        room = r;
        break;
      }
      seat++;
    }
    return '${room ~/ 8 + 1}0${room % 8 + 1}';
  }

  static const _bloods = ['O+', 'B+', 'A+', 'AB+', 'O-', 'B-', 'A-'];

  /// The names of the students, class after class. Number 14 is Ira, the student
  /// you can sign in as.
  static const _students = [
    // CS-2A
    'Tara Bose',
    'Karan Malhotra',
    'Jhanvi Desai',
    'Harini Iyer',
    'Ishita Ghosh',
    'Kedar Kulkarni',
    'Diya Banerjee',
    'Ishaan Tripathi',
    'Lakshmi Warrier',
    'Yatin Sharma',
    'Joel Mathew',
    'Jai Shetty',
    'Rukmini Hegde',
    'Ira Sen',
    'Nandini Rao',
    'Neel Chatterjee',
    'Megha Chauhan',
    'Bhavna Parmar',
    'Kiran Saxena',
    'Sagar Pawar',
    'Ananya Das',
    'Arjun Nair',
    'Pooja Thakur',
    'Siddharth Deshmukh',
    'Chirag Patel',
    'Leena Lobo',
    'Trisha Sinha',
    'Rohan Hegde',
    'Falguni Mehta',
    'Rajan Naidu',
    'Riya Suri',
    'Esha Agarwal',
    'Manav Ghosh',
    'Uday Rathore',
    'Juhi Srivastava',
    'Dev Mishra',
    // CS-2B
    'Simran Gill',
    'Omkar Jadhav',
    'Gautam Saxena',
    'Naina Bisht',
    'Veda Acharya',
    'Vihaan Reddy',
    'Sneha Mohanty',
    'Aditya Barua',
    'Tenzin Norbu',
    'Hema Krishnan',
    'Pranav Iyer',
    'Aarav Khanna',
    'Tara Kaul',
    'Karan Ahluwalia',
    'Jhanvi Vyas',
    'Harini Raghavan',
    'Ishita Sengupta',
    'Kedar Gokhale',
    'Diya Bhatia',
    'Ishaan Dubey',
    'Lakshmi Prasad',
    'Yatin Khatri',
    'Joel Kurian',
    'Jai Rathi',
    'Rukmini Nayak',
    'Kartik Bhat',
    'Nandini Gowda',
    'Neel Barve',
    'Megha Tyagi',
    'Bhavna Joshi',
    'Kiran Shinde',
    'Sagar Naik',
    // CS-4A
    'Ananya Chakraborty',
    'Arjun Menon',
    'Pooja Negi',
    'Siddharth Jain',
    'Chirag Pawar',
    'Leena George',
    'Trisha Dutta',
    'Rohan Gupta',
    'Falguni Patel',
    'Rajan Thampi',
    'Riya Saxena',
    'Esha Mathur',
    'Manav Sethi',
    'Uday Chettri',
    'Juhi Bhandari',
    'Dev Rathod',
    'Simran Sandhu',
    'Omkar Sathe',
    'Gautam Sinha',
    'Naina Tiwari',
    'Veda Murthy',
    'Vihaan Yadav',
    'Sneha Lepcha',
    'Aditya Pradhan',
    'Tenzin Wangdi',
    'Hema Rangan',
    'Pranav Kashyap',
    'Aarav Goel',
  ];

  /// How they wear their hair, by first name.
  static const _hair = {
    'Aarav': Hair.crop,
    'Aditya': Hair.crop,
    'Ananya': Hair.braid,
    'Arjun': Hair.side,
    'Bhavna': Hair.long,
    'Chirag': Hair.side,
    'Dev': Hair.crop,
    'Diya': Hair.long,
    'Esha': Hair.bob,
    'Falguni': Hair.long,
    'Gautam': Hair.crop,
    'Harini': Hair.braid,
    'Hema': Hair.braid,
    'Ishaan': Hair.curls,
    'Ishita': Hair.bob,
    'Jai': Hair.crop,
    'Jhanvi': Hair.bun,
    'Joel': Hair.curls,
    'Juhi': Hair.bob,
    'Karan': Hair.side,
    'Kartik': Hair.curls,
    'Kedar': Hair.crop,
    'Kiran': Hair.curls,
    'Lakshmi': Hair.braid,
    'Leena': Hair.bun,
    'Manav': Hair.side,
    'Megha': Hair.bob,
    'Naina': Hair.long,
    'Nandini': Hair.long,
    'Neel': Hair.curls,
    'Omkar': Hair.crop,
    'Pooja': Hair.long,
    'Pranav': Hair.curls,
    'Rajan': Hair.side,
    'Riya': Hair.long,
    'Rohan': Hair.side,
    'Rukmini': Hair.braid,
    'Sagar': Hair.crop,
    'Siddharth': Hair.side,
    'Simran': Hair.long,
    'Sneha': Hair.braid,
    'Tara': Hair.bob,
    'Tenzin': Hair.crop,
    'Trisha': Hair.bob,
    'Uday': Hair.side,
    'Veda': Hair.bun,
    'Vihaan': Hair.crop,
    'Yatin': Hair.crop,
  };

  @override
  Json toJson() => {
    'off': [
      for (final p in all)
        if (!p.active) p.id,
    ],
    'cards': {
      for (final p in all)
        if (p.cardsLost > 0) p.id: p.cardsLost,
    },
    'names': _names,
    'rooms': _rooms,
    'new': [
      for (final p in _enrolled)
        {'name': p.name, 'title': p.title, 'face': p.face.toJson(), 'phone': p.phone},
    ],
  };

  @override
  void fromJson(Json json) {
    seed();
    for (final id in (json['off'] as List? ?? const [])) {
      _byId[id]?.active = false;
    }
    for (final e in (json['new'] as List? ?? const [])) {
      enrol(
        name: e['name'] as String,
        title: e['title'] as String,
        face: Face.fromJson(e['face'] as List),
        phone: e['phone'] as String,
      );
    }
    (json['cards'] as Map? ?? const {}).forEach((id, n) => _byId[id]?.cardsLost = n as int);
    (json['names'] as Map? ?? const {}).forEach((id, name) {
      if (_byId.containsKey(id)) _write(id as String, _names[id] = name as String);
    });
    (json['rooms'] as Map? ?? const {}).forEach(
      (id, room) => _byId[id]?.room = _rooms[id as String] = room as String,
    );
  }
}
