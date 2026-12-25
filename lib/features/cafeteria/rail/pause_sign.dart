import '../../../core/core.dart';

/// The sign in the window of the canteen, seen from the kitchen. Turned round,
/// it keeps the phones waiting while the rail is worked off.
class PauseSign extends StatelessWidget {
  const PauseSign({super.key});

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

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 22),
      ShopSign(open: open, back: 'Back at ${Fmt.time(canteen.pausedUntil ?? context.campus.clock.now)}', onTurn: turn),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: Text(open ? 'Too much at once? Turn the sign, and phones wait for $_minutes minutes.' : 'Nobody orders from a phone now. Tap the sign to open again.', style: T.small.tint(h.inkSoft))),
        const SizedBox(width: 14),
        Swap(
          child: open
              ? CampusButton('Turn it', key: const ValueKey('turn'), small: true, wide: false, tone: Tone.quiet, onTap: turn)
              : CampusButton('$_minutes min more', key: const ValueKey('more'), small: true, wide: false, tone: Tone.quiet, onTap: () => canteen.pause(_minutes)),
        ),
      ]),
    ]);
  }
}
