import '../../../core/core.dart';

/// The reasons for a delay that a driver can choose from.
const _reasons = [
  ('Traffic at the market', Icons.traffic_rounded),
  ('Cattle on the road', Icons.grass_rounded),
  ('Rain, driving slowly', Icons.water_drop_rounded),
  ('Level crossing is shut', Icons.train_rounded),
  ('Flat tyre', Icons.tire_repair_rounded),
];

/// Opens the sheet that tells the riders the bus is late, in two taps: how
/// much, and why. The second tap sends it. A delay that was made up for can be
/// taken back here too.
Future<void> reportLate(BuildContext context, BusRoute route) {
  final transit = context.campus.transit;
  return showCampusSheet<void>(
    context,
    title: 'How late, and why?',
    lead: 'Riders and their families hear it right away.',
    builder: (sheet) => _Late(
      from: transit.trip(route.id).delay,
      onCaughtUp: () {
        Navigator.pop(sheet);
        transit.clearDelay(route.id);
        Buzz.tap(context);
        say(
          context,
          'Riders know: on time again',
          icon: Icons.campaign_rounded,
          paper: Paper.canary,
        );
      },
      onSend: (minutes, why) {
        Navigator.pop(sheet);
        transit.reportDelay(route.id, minutes, why);
        Buzz.thud(context);
        say(
          context,
          'Riders know: $minutes min late',
          icon: Icons.campaign_rounded,
          paper: Paper.canary,
        );
      },
    ),
  );
}

class _Late extends StatefulWidget {
  const _Late({required this.from, required this.onCaughtUp, required this.onSend});

  /// The delay in minutes that the riders have been told of already.
  final int from;
  final VoidCallback onCaughtUp;
  final void Function(int minutes, String why) onSend;

  @override
  State<_Late> createState() => _LateState();
}

class _LateState extends State<_Late> {
  static const _steps = [5, 10, 15, 30];
  late int _minutes = _steps.where((m) => m > widget.from).firstOrNull ?? _steps.last;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (final (i, m) in _steps.indexed) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: Press(
                  onTap: () {
                    Buzz.tick(context);
                    setState(() => _minutes = m);
                  },
                  selected: _minutes == m,
                  label: '$m minutes',
                  child: AnimatedContainer(
                    duration: context.motion(Moves.quick),
                    height: 80,
                    decoration: ShapeDecoration(
                      color: _minutes == m ? h.bloom : h.well,
                      shape: Corners.soft(22),
                    ),
                    child: Center(
                      child: MediaQuery.withClampedTextScaling(
                        maxScaleFactor: 1.1,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '$m',
                              style: T.figureLarge.size(36).tint(_minutes == m ? h.onBloom : h.ink),
                            ),
                            Text('min', style: T.small.tint(_minutes == m ? h.onBloom : h.inkSoft)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 10),
        if (widget.from > 0) ...[
          CampusButton(
            'We have caught up',
            icon: Icons.check_rounded,
            tone: Tone.quiet,
            onTap: widget.onCaughtUp,
          ),
          const SizedBox(height: 4),
        ],
        for (final (i, (why, icon)) in _reasons.indexed)
          Press(
            onTap: () => widget.onSend(_minutes, why),
            give: .98,
            child: Container(
              constraints: const BoxConstraints(minHeight: 64),
              padding: const EdgeInsets.symmetric(vertical: 9),
              decoration: BoxDecoration(
                border: i == _reasons.length - 1 ? null : Border(bottom: BorderSide(color: h.line)),
              ),
              child: Row(
                children: [
                  const SizedBox(width: 4),
                  Icon(icon, size: 28, color: h.bloomText),
                  const SizedBox(width: 16),
                  Expanded(child: Text(why, style: T.heading.size(20).copyWith(height: 1.15))),
                  const SizedBox(width: 12),
                  Icon(Icons.send_rounded, size: 22, color: h.inkFaint),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
