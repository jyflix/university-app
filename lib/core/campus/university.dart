/// The names, rules and buildings of this one university. Start here to move
/// the app to another campus.
abstract final class University {
  static const name = 'Gulmohar University';
  static const short = 'Gulmohar';
  static const town = 'Vanagiri';
  static const founded = 1961;

  /// The gulmohar is a tree that flowers in the hottest weeks of the year.
  static const motto = 'We bloom in the heat';

  static const hostel = 'Kaveri House';
  static const canteen = 'Annapurna Canteen';
  static const library = 'Peepal Library';
  static const clinic = 'Neem House';
  static const mainGate = 'Banyan Gate';
  static const sideGate = 'Palash Gate';

  /// The share of classes a student must attend to sit an exam, from 0 to 1.
  static const attendanceBar = .75;

  /// The hour by which hostel residents must be back.
  static const curfewHour = 21;

  static const places = [
    Place('gate', 'Banyan Gate', 'Main entrance, security desk', PlaceKind.gate, .50, .93),
    Place('admin', 'Clock Tower', 'Registrar, accounts, admissions', PlaceKind.office, .50, .66),
    Place(
      'banyan',
      'Banyan Block',
      'Computer science and engineering',
      PlaceKind.academic,
      .24,
      .50,
    ),
    Place(
      'library',
      'Peepal Library',
      'Reading room, stacks, seminar rooms',
      PlaceKind.library,
      .74,
      .50,
    ),
    Place(
      'canteen',
      'Annapurna Canteen',
      'Meals from 7:30 am to 9:30 pm, a counter all night',
      PlaceKind.food,
      .50,
      .40,
    ),
    Place('kaveri', 'Kaveri House', 'Hostel, rooms 101 to 508', PlaceKind.hostel, .18, .24),
    Place('narmada', 'Narmada House', 'Hostel, rooms 101 to 412', PlaceKind.hostel, .42, .16),
    Place('clinic', 'Neem House', 'Health centre, open all night', PlaceKind.clinic, .82, .29),
    Place(
      'ground',
      'Palash Grounds',
      'Cricket, football, running track',
      PlaceKind.sport,
      .68,
      .12,
    ),
    Place('bus', 'Bus Bay', 'Lake Road, Old Town and Station routes', PlaceKind.bus, .80, .82),
    Place('hall', 'Ashoka Auditorium', 'Talks, films and convocation', PlaceKind.hall, .20, .76),
  ];

  static Place place(String id) => places.firstWhere((p) => p.id == id);
}

/// What a building on the map is for.
enum PlaceKind { gate, office, academic, library, food, hostel, clinic, sport, bus, hall }

/// A building on the campus map. [x] runs from 0 to 1 from left to right, [y]
/// from top to bottom.
class Place {
  const Place(this.id, this.name, this.note, this.kind, this.x, this.y);
  final String id;
  final String name;
  final String note;
  final PlaceKind kind;
  final double x;
  final double y;
}
