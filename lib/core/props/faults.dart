import '../core.dart';

/// What can be wrong with the things on campus. Each fault belongs to one part
/// of one thing, so pointing at the part is enough to name it.
enum Fault {
  drip(JobKind.water, 'Leaking tap', 'It drips', Offset(43, 54), ['leak', 'drip', 'tap']),
  dry(JobKind.water, 'No water in the tap', 'No water', Offset(26, 43), ['no water', 'dry']),
  drain(JobKind.water, 'Drain is blocked', 'Drain is slow', Offset(27, 71), [
    'drain',
    'block',
    'flush',
  ]),
  chill(JobKind.water, 'Water cooler not cooling', 'Not cold', Offset(31, 30), [
    'cooler',
    'cooling',
  ], apart: true),
  heat(JobKind.water, 'Geyser not heating', 'Not hot', Offset(30, 23), [
    'geyser',
    'heating',
    'hot water',
  ], apart: true),
  fan(JobKind.power, 'Fan makes a grinding noise', 'Fan hums', Offset(28, 36), ['fan', 'noise']),
  light(JobKind.power, 'Light does not come on', 'No light', Offset(64, 37), [
    'lamp',
    'light',
    'tube',
    'bulb',
  ]),
  socket(JobKind.power, 'Dead socket', 'Dead plug', Offset(88, 47), [
    'socket',
    'plug',
    'switch',
    'power',
  ]),
  back(JobKind.furniture, 'Broken backrest', 'Back is loose', Offset(24, 30), ['back']),
  seat(JobKind.furniture, 'Cracked seat', 'Seat is cracked', Offset(24, 61), [
    'seat',
    'crack',
    'bed',
    'desk',
    'table',
  ]),
  leg(JobKind.furniture, 'Loose chair leg', 'Leg is loose', Offset(41, 86), [
    'leg',
    'bench',
    'chair',
    'wobble',
  ]),
  signal(JobKind.network, 'Weak Wi-Fi signal', 'Signal is weak', Offset(11, 10), [
    'weak',
    'signal',
    'slow',
    'corner',
    'drops',
  ]),
  offline(JobKind.network, 'Wi-Fi is down', 'Nothing at all', Offset(30, 28), [
    'down',
    'no wi-fi',
    'offline',
  ]),
  cable(JobKind.network, 'Loose network cable', 'Cable is loose', Offset(34, 58), [
    'cable',
    'port',
    'wire',
  ]),
  web(JobKind.cleaning, 'Cobwebs in the corner', 'Cobwebs', Offset(12, 14), [
    'cobweb',
    'web',
    'nest',
    'insect',
    'pest',
  ]),
  bin(JobKind.cleaning, 'Bin is overflowing', 'Bin is full', Offset(43, 72), [
    'bin',
    'waste',
    'trash',
    'garbage',
  ]),
  floor(JobKind.cleaning, 'Floor needs a wash', 'Floor is dirty', Offset(12, 96), [
    'floor',
    'spill',
    'wash',
    'mop',
  ]),
  pane(JobKind.other, 'Window does not close', 'Stuck pane', Offset(30, 22), [
    'window',
    'glass',
    'pane',
  ]),
  lock(JobKind.other, 'Lock is stuck', 'Lock is stuck', Offset(46, 58), ['lock', 'key', 'handle']),
  hinge(JobKind.other, 'Door does not close', 'Hangs low', Offset(9, 84), ['door', 'hinge']),
  tyre(JobKind.bus, 'Tyre is flat', 'This tyre', Offset(20, 86), ['tyre']),
  brakes(JobKind.bus, 'Brakes are soft', 'The brakes', Offset(20, 84), ['brake']),
  lamp(JobKind.bus, 'Lamp is out', 'This lamp', Offset(91, 71), ['light', 'lamp', 'horn']),
  aid(JobKind.bus, 'First-aid box is not full', 'This box', Offset(18, 41), ['first-aid']),
  extinguisher(JobKind.bus, 'Extinguisher is not ready', 'This one', Offset(39, 36), [
    'extinguisher',
  ]),
  door(JobKind.bus, 'Door sticks', 'The door', Offset(59, 46), ['door']),
  fence(JobKind.grounds, 'Broken fence', 'Board is off', Offset(30, 72), [
    'fence',
    'board',
    'rail',
    'gate',
  ]),
  lantern(JobKind.grounds, 'Street light out', 'No light', Offset(55, 12), ['light', 'lamp']),
  stone(JobKind.grounds, 'Loose paving stone', 'Stone is loose', Offset(76, 96), [
    'stone',
    'path',
    'tile',
    'hole',
    'step',
  ]);

  const Fault(this.kind, this.title, this.short, this.at, this._words, {this.apart = false});
  final JobKind kind;

  /// The title on the job card: `Leaking tap`.
  final String title;

  /// The label beside the broken part: `It drips`.
  final String short;

  /// Where the broken part is, in the units of `paintThing`.
  final Offset at;
  final List<String> _words;

  /// Whether the fault belongs to a different thing than the usual one of its
  /// [kind]: the water cooler or the geyser, and not the tap and basin.
  final bool apart;

  /// The faults that the usual thing of this [kind] can have.
  static List<Fault> of(JobKind kind) => [
    for (final f in values)
      if (f.kind == kind && !f.apart) f,
  ];

  /// The fault that a job is about. People word the title as they like, so this
  /// guesses from the words. If none fits, it is the first fault of that kind.
  static Fault about(Job job) {
    final title = job.title.toLowerCase();
    final options = [
      for (final f in values)
        if (f.kind == job.kind) f,
    ];
    return options.where((f) => f.title == job.title).firstOrNull ??
        options.where((f) => f._words.any(title.contains)).firstOrNull ??
        options.first;
  }
}

/// The thing that stands for each kind of repair job in the pictures: a chair
/// for furniture, a router for the network.
extension JobKindThing on JobKind {
  /// Width of the thing in the units of `paintThing`. All are 100 tall.
  double get wide => switch (this) {
    JobKind.water => 62,
    JobKind.power => 100,
    JobKind.furniture => 48,
    JobKind.network => 44,
    JobKind.cleaning => 56,
    JobKind.other => 60,
    JobKind.bus => 96,
    JobKind.grounds => 84,
  };

  /// The name of the thing.
  String get thing => switch (this) {
    JobKind.water => 'Tap and basin',
    JobKind.power => 'Fan, lamp and socket',
    JobKind.furniture => 'Chair',
    JobKind.network => 'Wi-Fi router',
    JobKind.cleaning => 'Broom and bin',
    JobKind.other => 'Door and window',
    JobKind.bus => 'Bus',
    JobKind.grounds => 'Fence and street light',
  };

  /// The label for trying the thing out once it is repaired.
  String get tryIt => switch (this) {
    JobKind.water => 'Turn it on',
    JobKind.power => 'Switch it on',
    JobKind.furniture => 'Sit on it',
    JobKind.network => 'Test the signal',
    JobKind.cleaning => 'Take a look',
    JobKind.other => 'Open and close it',
    JobKind.bus => 'Try it out',
    JobKind.grounds => 'Take a look',
  };

  /// Whether the thing stands under the open sky and not in a room.
  bool get outdoors => this == JobKind.bus || this == JobKind.grounds;
}
