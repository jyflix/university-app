import '../../../core/core.dart';

/// The four sides you see on a walk round the bus, in the order you come to
/// them. [turn] is how far you have walked by then, in quarter turns.
enum Side {
  door('Door side', 0),
  front('Front', 1),
  driver('Driver’s side', 2),
  back('Back', 3);

  const Side(this.label, this.turn);
  final String label;
  final int turn;
}

/// One thing to look at before the bus may leave, and where it is on the bus.
/// Its [name] is the one on the checklist of the store.
enum Check {
  doors('Doors', Side.door, Offset(213, 44), 'Do both halves open and shut?', ['Does not shut', 'Sticks half way', 'Opens by itself']),
  aid('First-aid box', Side.door, Offset(100, 38), 'Is it full, and in date?', ['Things are missing', 'Out of date', 'The box is gone']),
  tyres('Tyres', Side.door, Offset(48, 85), 'Hard, with tread left on them?', ['Low on air', 'Worn flat', 'A nail in one']),
  lights('Lights and horn', Side.front, Offset(44, 66), 'Do both lamps light up, and is the horn loud?', ['One lamp is out', 'The horn is silent', 'An indicator is dead']),
  brakes('Brakes', Side.driver, Offset(39, 66), 'Is the pedal firm after one push?', ['The pedal is soft', 'They squeal', 'It pulls to one side']),
  extinguisher('Fire extinguisher', Side.back, Offset(69, 60), 'Is the needle in the green?', ['The needle is in the red', 'The seal is broken', 'It is gone']);

  const Check(this.name, this.side, this.at, this.question, this.faults);

  final String name;
  final Side side;

  /// On that side of the bus, in the units of the bus.
  final Offset at;
  final String question;

  /// What is usually wrong with it.
  final List<String> faults;

  /// Every name on the checklist of the store has a place on the bus.
  static List<Check> get all => [for (final c in values) if (TransitStore.checklist.contains(c.name)) c];

  /// The repair card for [fault].
  String card(String fault) => '$name: ${fault.toLowerCase()}';

  /// The newest repair somebody asked for about this part of [bus].
  Job? jobIn(JobStore jobs, String bus) => jobs.all.where((j) => j.title.startsWith('$name:') && j.place.startsWith(bus)).firstOrNull;
}
