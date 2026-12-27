import '../../../core/core.dart';
import 'cash_count.dart';
import 'note_art.dart';
import 'piles.dart';

/// Counts the notes for the bill with this [id]. It closes with true once the
/// money is taken, and the page of the bill then marks it as paid. When
/// somebody pays from their phone meanwhile, the notes go back.
class CashPage extends StatefulWidget {
  const CashPage(this.id, {super.key});
  final String id;

  @override
  State<CashPage> createState() => _CashPageState();
}

class _CashPageState extends State<CashPage> {
  late final Invoice _bill = context.campus.finance.byId(widget.id);
  late final _count = CashCount(_bill.amount);
  bool _wasEnough = false;

  @override
  void initState() {
    super.initState();
    _count.addListener(_check);
  }

  @override
  void dispose() {
    _count.dispose();
    super.dispose();
  }

  void _check() {
    if (_count.enough && !_wasEnough) Buzz.thud(context);
    _wasEnough = _count.enough;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_count, context.watch<FinanceStore>()]),
    builder: (context, _) {
      final back = -_count.short;
      final open = _bill.status == InvoiceStatus.due;
      return ScenePage(
        title: '${Fmt.rupees(_count.total)} counted',
        edge: SceneEdge.flat,
        height: 456,
        picture: 220,
        ink: const Color(0xFFFFF4E2),
        headline: SceneHeadline(
          like: const SceneTitle(
            '₹',
            above: 'On the counter',
            below: 'To go',
            ink: Color(0xFFFFF4E2),
            size: 44,
          ),
          child: _Counted(_count),
        ),
        scene: (context, clear) => CashPiles(
          count: _count,
          clear: clear,
          behind: Positioned(
            top: MediaQuery.paddingOf(context).top + 62,
            right: Gap.page,
            child: _Pinned(_bill),
          ),
        ),
        footer: open
            ? CampusButton(
                _count.enough
                    ? (back > 0 ? 'Give ${Fmt.rupees(back)} back and stamp it' : 'Stamp it paid')
                    : 'Count ${Fmt.rupees(_count.short)} more',
                icon: _count.enough ? Icons.approval_rounded : null,
                onTap: _count.enough ? () => Navigator.of(context).pop(true) : null,
              )
            : CampusButton('Give the money back', onTap: () => Navigator.of(context).pop(false)),
        children: [
          const SizedBox(height: 18),
          Text(
            open
                ? 'Push a pile up to count notes onto it, down to take them off. A tap adds one.'
                : 'This bill has just been paid${_bill.how}. The notes on the counter are not needed.',
            style: T.body.tint(context.hues.inkSoft),
          ),
          if (open) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: CampusButton(
                    'Exactly ${Fmt.rupees(_bill.amount)}',
                    small: true,
                    tone: Tone.quiet,
                    onTap: _count.exact,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: CampusButton(
                    'Start again',
                    small: true,
                    tone: Tone.quiet,
                    onTap: _count.total == 0 ? null : _count.clear,
                  ),
                ),
              ],
            ),
            Fold(open: back > 0, child: _Change(back < 0 ? 0 : back)),
          ],
        ],
      );
    },
  );
}

/// The bill itself, pinned to the wall where it can be read while counting.
class _Pinned extends StatelessWidget {
  const _Pinned(this.bill);
  final Invoice bill;

  @override
  Widget build(BuildContext context) {
    final who = context.campus.people.byId(bill.studentId);
    return Transform.rotate(
      angle: .035,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.1,
        child: SizedBox(
          width: 138,
          child: Slip(
            paper: Paper.sky,
            bottom: SlipEdge.cut,
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FaceAvatar.of(who, size: 34),
                const SizedBox(height: 7),
                Text(
                  who.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.label.weight(700).tint(Hues.slipInk),
                ),
                Text(
                  bill.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: T.small.tint(Hues.slipInkSoft),
                ),
                const SizedBox(height: 5),
                Text(Fmt.rupees(bill.amount), style: T.figure.size(23).tint(Hues.slipInk)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The running total, large enough to read across a counter.
class _Counted extends StatelessWidget {
  const _Counted(this.count);
  final CashCount count;

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFFFFF4E2);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('On the counter', style: T.label.size(16).tint(ink.withValues(alpha: .86))),
          const SizedBox(height: 4),
          RollingNumber(
            count.total,
            prefix: '₹',
            style: T.figureLarge.tint(ink),
            duration: const Duration(milliseconds: 260),
          ),
          const SizedBox(height: 4),
          Text(switch (count.short) {
            0 => 'Exactly right',
            > 0 => '${Fmt.rupees(count.short)} to go',
            _ => '${Fmt.rupees(-count.short)} too much',
          }, style: T.body.size(16).weight(560).tint(ink.withValues(alpha: .9))),
        ],
      ),
    );
  }
}

/// What goes back over the counter, in as few notes as possible.
class _Change extends StatelessWidget {
  const _Change(this.sum);
  final int sum;

  @override
  Widget build(BuildContext context) {
    final notes = CashCount.split(sum), coins = sum % 10;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHead('Give ${Fmt.rupees(sum)} back'),
        Wrap(
          spacing: 14,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final MapEntry(key: v, value: n) in notes.entries)
              if (n > 0)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    NotePicture(v),
                    if (n > 1)
                      Padding(
                        padding: const EdgeInsets.only(left: 7),
                        child: Text('$n times', style: T.label),
                      ),
                  ],
                ),
            if (coins > 0) Text('${Fmt.rupees(coins)} in coins', style: T.label),
          ],
        ),
      ],
    );
  }
}
