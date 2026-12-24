import '../../../../core/core.dart';

/// What can be wrong with the things in a room. Each fault belongs to one part
/// of one thing, so pointing at the part is enough to name it.
enum Fault {
  drip(JobKind.water, 'Leaking tap', 'It drips', Offset(43, 54), ['leak', 'drip', 'tap']),
  dry(JobKind.water, 'No water in the tap', 'No water', Offset(26, 43), ['no water', 'dry', 'geyser', 'cooler', 'heating', 'cooling']),
  drain(JobKind.water, 'Drain is blocked', 'Drain is slow', Offset(27, 71), ['drain', 'block', 'flush']),
  fan(JobKind.power, 'Fan makes a grinding noise', 'Fan hums', Offset(28, 36), ['fan', 'noise']),
  light(JobKind.power, 'Light does not come on', 'No light', Offset(64, 37), ['lamp', 'light', 'tube', 'bulb']),
  socket(JobKind.power, 'Dead socket', 'Dead plug', Offset(88, 47), ['socket', 'plug', 'switch', 'power']),
  back(JobKind.furniture, 'Broken backrest', 'Back is loose', Offset(24, 30), ['back']),
  seat(JobKind.furniture, 'Cracked seat', 'Seat is cracked', Offset(24, 61), ['seat', 'crack', 'bed', 'desk', 'table']),
  leg(JobKind.furniture, 'Loose chair leg', 'Leg is loose', Offset(41, 86), ['leg', 'bench', 'chair', 'wobble']),
  signal(JobKind.network, 'Weak Wi-Fi signal', 'Signal is weak', Offset(11, 10), ['weak', 'signal', 'slow', 'corner', 'drops']),
  offline(JobKind.network, 'Wi-Fi is down', 'Nothing at all', Offset(30, 28), ['down', 'no wi-fi', 'offline']),
  cable(JobKind.network, 'Loose network cable', 'Cable is loose', Offset(24, 58), ['cable', 'port', 'wire']),
  web(JobKind.cleaning, 'Cobwebs in the corner', 'Cobwebs', Offset(12, 14), ['cobweb', 'web', 'nest', 'insect', 'pest']),
  bin(JobKind.cleaning, 'Bin is overflowing', 'Bin is full', Offset(43, 72), ['bin', 'waste', 'trash', 'garbage']),
  floor(JobKind.cleaning, 'Floor needs a wash', 'Floor is dirty', Offset(12, 96), ['floor', 'spill', 'wash', 'mop']),
  pane(JobKind.other, 'Window does not close', 'Stuck pane', Offset(30, 22), ['window', 'glass', 'pane']),
  lock(JobKind.other, 'Lock is stuck', 'Lock is stuck', Offset(46, 58), ['lock', 'key', 'handle']),
  hinge(JobKind.other, 'Door does not close', 'Hangs low', Offset(9, 84), ['door', 'hinge']);

  const Fault(this.kind, this.title, this.short, this.at, this._words);
  final JobKind kind;

  /// Written on the job card: `Leaking tap`.
  final String title;

  /// Beside the part it belongs to: `It drips`.
  final String short;

  /// The part, in the units of `paintThing`.
  final Offset at;
  final List<String> _words;

  static List<Fault> of(JobKind kind) => [for (final f in values) if (f.kind == kind) f];

  /// The part a job is about. People write what they like, so this guesses
  /// from the words.
  static Fault about(Job job) {
    final title = job.title.toLowerCase();
    final options = of(job.kind);
    return options.where((f) => f.title == job.title).firstOrNull ??
        options.where((f) => f._words.any(title.contains)).firstOrNull ??
        options.first;
  }
}

extension JobKindThing on JobKind {
  /// Width of the thing in the units of `paintThing`. All are 100 tall.
  double get wide => switch (this) {
        JobKind.water => 62,
        JobKind.power => 100,
        JobKind.furniture => 48,
        JobKind.network => 44,
        JobKind.cleaning => 56,
        JobKind.other => 60,
      };

  /// What to call it in the room.
  String get thing => switch (this) {
        JobKind.water => 'Tap and basin',
        JobKind.power => 'Fan, lamp and socket',
        JobKind.furniture => 'Chair',
        JobKind.network => 'Wi-Fi router',
        JobKind.cleaning => 'Broom and bin',
        JobKind.other => 'Door and window',
      };

  /// What touching it does once it is repaired.
  String get tryIt => switch (this) {
        JobKind.water => 'Turn it on',
        JobKind.power => 'Switch it on',
        JobKind.furniture => 'Sit on it',
        JobKind.network => 'Test the signal',
        JobKind.cleaning => 'Take a look',
        JobKind.other => 'Open and close it',
      };
}
