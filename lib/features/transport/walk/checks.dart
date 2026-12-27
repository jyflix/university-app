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
  doors('Doors', Side.door, Offset(213, 44), 'Do both halves open and shut?', [
    ('Does not shut', 'Door does not shut'),
    ('Sticks half way', 'Door sticks half way'),
    ('Opens by itself', 'Door opens by itself'),
  ]),
  aid('First-aid box', Side.door, Offset(100, 38), 'Is it full, and in date?', [
    ('Things are missing', 'First-aid box is not full'),
    ('Out of date', 'First-aid box is out of date'),
    ('The box is gone', 'First-aid box is gone'),
  ]),
  tyres('Tyres', Side.door, Offset(48, 85), 'Hard, with tread left on them?', [
    ('Low on air', 'Tyre low on air'),
    ('Worn flat', 'Tyre worn flat'),
    ('A nail in one', 'Nail in a tyre'),
  ]),
  lights(
    'Lights and horn',
    Side.front,
    Offset(44, 66),
    'Do both lamps light up, and is the horn loud?',
    [
      ('One lamp is out', 'Headlamp is out'),
      ('The horn is silent', 'Horn is silent'),
      ('An indicator is dead', 'Indicator light is dead'),
    ],
  ),
  brakes('Brakes', Side.driver, Offset(39, 66), 'Is the pedal firm after one push?', [
    ('The pedal is soft', 'Brake pedal is soft'),
    ('They squeal', 'Brakes squeal'),
    ('It pulls to one side', 'Brakes pull to one side'),
  ]),
  extinguisher('Fire extinguisher', Side.back, Offset(69, 60), 'Is the needle in the green?', [
    ('The needle is in the red', 'Fire extinguisher is empty'),
    ('The seal is broken', 'Fire extinguisher has a broken seal'),
    ('It is gone', 'Fire extinguisher is gone'),
  ]);

  const Check(this.name, this.side, this.at, this.question, this.faults);

  final String name;
  final Side side;

  /// Where the part is on the drawing of that side, in the units of the bus.
  final Offset at;
  final String question;

  /// What is usually wrong with it: first the words on the button, then the title
  /// of the repair job.
  final List<(String, String)> faults;

  /// The parts that are on the checklist of the store, in the order of the walk.
  static List<Check> get all => [
    for (final c in values)
      if (TransitStore.checklist.contains(c.name)) c,
  ];
}
