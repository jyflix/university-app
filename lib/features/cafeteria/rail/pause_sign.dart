import '../../../core/core.dart';

/// The open and closed sign of the canteen. Turned round, it stops orders from
/// phones for ten minutes, so that the kitchen can catch up.
class PauseSign extends StatelessWidget {
  const PauseSign({super.key, this.small = false});

  /// Whether it is a small sign with its text beside it, for a page with other
  /// things on it.
  final bool small;

  static const _minutes = 10;

  @override
  Widget build(BuildContext context) {
    context.watchNow();
    final h = context.hues;
    final canteen = context.watch<CanteenStore>();
    final open = !canteen.paused;
    void turn() {
      Buzz.thud(context);
      open ? canteen.pause(_minutes) : canteen.reopen();
    }

    final sign = ShopSign(
      open: open,
      back: 'Back at ${Fmt.time(canteen.pausedUntil ?? context.campus.clock.now)}',
      onTurn: turn,
      small: small,
    );
    final line = Text(
      open
          ? 'Too much at once? Turn the sign, and phones wait for $_minutes minutes.'
          : 'Nobody orders from a phone now. Tap the sign to open again.',
      style: T.small.tint(h.inkSoft),
    );
    final more = CampusButton(
      '$_minutes min more',
      key: const ValueKey('more'),
      small: true,
      wide: false,
      tone: Tone.quiet,
      onTap: () => canteen.pause(_minutes),
    );
    if (small) {
      return Padding(
        padding: const EdgeInsets.only(top: 20),
        child: Row(
          children: [
            SizedBox(width: 128, child: sign),
            const SizedBox(width: 18),
            Expanded(
              child: Resize(
                alignment: Alignment.topLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    line,
                    if (!open) ...[const SizedBox(height: 8), more],
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 22),
        sign,
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: line),
            const SizedBox(width: 14),
            Swap(
              child: open
                  ? CampusButton(
                      'Turn it',
                      key: const ValueKey('turn'),
                      small: true,
                      wide: false,
                      tone: Tone.quiet,
                      onTap: turn,
                    )
                  : more,
            ),
          ],
        ),
      ],
    );
  }
}
