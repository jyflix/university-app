import '../../../core/core.dart';
import 'chalk.dart';

const _head = 'Today’s special: ';

/// Today's special: the notice about it and the dish, or null when [cookId] has
/// not pinned one today. It is kept nowhere but on the campus notice board.
(Notice, Dish)? specialNow(BoardStore board, CanteenStore canteen, String cookId, DateTime now) {
  for (final n in board.notices) {
    if (n.byId != cookId || !sameDay(n.at, now) || !n.title.startsWith(_head)) continue;
    final d = canteen.menu.where((d) => d.name == n.title.substring(_head.length)).firstOrNull;
    if (d != null) return (n, d);
  }
  return null;
}

/// Makes [d] today's special: takes the notice about the old one down and pins a
/// new one for everybody except guardians.
void pinSpecial(BuildContext context, Dish d) {
  final campus = context.campus;
  final me = context.me.id;
  if (specialNow(campus.board, campus.canteen, me, campus.clock.now) case (final n, _)?) {
    campus.board.removeNotice(n.id);
  }
  campus.board.post(
    title: '$_head${d.name}',
    body: '${d.note}. ${Fmt.rupees(d.price)} at the ${University.canteen} until it runs out.',
    byId: me,
    kind: NoticeKind.general,
    audience: Role.values.toSet()..remove(Role.guardian),
    pinned: true,
    deed: 'Order food',
  );
  say(context, '${d.name} is on the notice board', icon: Icons.push_pin_rounded);
}

/// Lets the cook pick a dish in a sheet and pins it as today's special.
Future<void> pickSpecial(BuildContext context) async {
  final canteen = context.campus.canteen;
  final d = await showCampusSheet<Dish>(
    context,
    title: 'What is special today?',
    lead: 'It goes on the notice board for the whole campus.',
    builder: (sheet) => Wrap(
      spacing: 10,
      runSpacing: 14,
      children: [
        for (final d in canteen.menu.where((d) => !d.soldOut))
          Press(
            onTap: () => Navigator.pop(sheet, d),
            child: SizedBox(
              width: (MediaQuery.sizeOf(sheet).width - 2 * Gap.page - 20) / 3,
              child: Column(
                children: [
                  DishPicture(d.id, size: 74),
                  const SizedBox(height: 4),
                  Text(
                    d.name,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: T.small.weight(600),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
  if (d != null && context.mounted) pinSpecial(context, d);
}

/// The framed box on the slate with today's special, or with the offer to pick
/// one when [now] is null.
class SpecialBox extends StatelessWidget {
  const SpecialBox(this.now, {super.key, required this.onPick});
  final (Notice, Dish)? now;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    if (now case (final n, final d)?) {
      return CustomPaint(
        painter: ChalkFrame(Chalk.yellow),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 8, 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Today’s special', style: T.label.size(16).tint(Chalk.yellow)),
                    const SizedBox(height: 4),
                    Text(
                      d.name,
                      style: T.style(27, 720, width: 96, height: 1.02).tint(Chalk.white),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      d.soldOut
                          ? 'Sold out, and still on the notice board.'
                          : '${Fmt.rupees(d.price)}. Pinned on the notice board.',
                      style: T.small.tint(Chalk.soft),
                    ),
                    Press(
                      onTap: () => context.campus.board.removeNotice(n.id),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        child: Text(
                          'Take it down',
                          style: T.label
                              .tint(Chalk.white)
                              .copyWith(
                                decoration: TextDecoration.underline,
                                decorationColor: Chalk.soft,
                              ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              DishPicture(d.id, size: 116),
            ],
          ),
        ),
      );
    }
    return Press(
      onTap: onPick,
      child: CustomPaint(
        painter: ChalkFrame(Chalk.yellow, dashed: true),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
          child: Row(
            children: [
              const Icon(Icons.push_pin_rounded, color: Chalk.yellow, size: 26),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Pick today’s special', style: T.lead.size(18).tint(Chalk.white)),
                    const SizedBox(height: 2),
                    Text(
                      'The whole campus sees it on the notice board.',
                      style: T.small.tint(Chalk.soft),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
