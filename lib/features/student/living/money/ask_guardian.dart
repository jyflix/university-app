import '../../../../core/core.dart';

/// The guardian of the student who is signed in. They fill the wallet and pay the
/// bills.
Person guardianOf(BuildContext context) =>
    context.campus.people.find(context.me.guardianId) ??
    context.campus.people.persona(Role.guardian);

/// Sends the guardian a message with a link to what it is [about], and shows a
/// short notice that it was sent.
void _write(BuildContext context, String text, {required AppLink about}) {
  final chat = context.campus.chat;
  final me = context.me, to = guardianOf(context);
  chat.send(chat.between(me.id, to.id).id, me.id, text, about: about);
  say(context, 'Sent to ${to.name}', icon: Icons.chat_bubble_rounded);
}

/// Lets the student pick an amount, starting at [amount] rupees, and asks the
/// guardian for it. Returns whether the message was sent.
Future<bool> askForMoney(BuildContext context, {int amount = 500}) async {
  final to = guardianOf(context);
  final picked = await showCampusSheet<int>(
    context,
    title: 'Ask ${to.first} for money',
    lead: '${to.first} gets a message, and can add it to your wallet from there.',
    builder: (_) => _Amounts(amount: amount, verb: 'Ask for'),
  );
  if (picked == null || !context.mounted) return false;
  _write(
    context,
    'Could you add ${Fmt.rupees(picked)} to my canteen wallet? It has ${Fmt.rupees(context.campus.wallet.balance(context.me.id))} left.',
    about: const AppLink(LinkKind.wallet),
  );
  return true;
}

/// Asks the guardian to pay one bill.
void askToPay(BuildContext context, Invoice bill) => _write(
  context,
  '${bill.title} is ${Fmt.rupees(bill.amount)}, due on ${Fmt.date(bill.due)}. Could you pay it?',
  about: AppLink(LinkKind.invoice, bill.id),
);

/// Asks the guardian, who sets the daily limit, for a higher one.
void askForLimit(BuildContext context) => _write(
  context,
  'Could you raise my daily limit? It is ${Fmt.rupees(context.campus.wallet.dailyLimit(context.me.id))} now, and today needs more.',
  about: WalletStore.limit,
);

/// Lets the student add money to the wallet themselves. It is a trial payment,
/// and no real money moves.
Future<void> addByUpi(BuildContext context) async {
  final me = context.me;
  final wallet = context.campus.wallet;
  final picked = await showCampusSheet<int>(
    context,
    title: 'Add your own money',
    lead: 'A trial payment. No real money moves.',
    builder: (_) => const _Amounts(amount: 200, verb: 'Add', slide: true),
  );
  if (picked != null) wallet.topUp(me.id, picked, byId: me.id);
}

/// The content of both sheets: an amount to choose, and a button that closes the
/// sheet with it. With [slide] the button has to be slid.
class _Amounts extends StatefulWidget {
  const _Amounts({required this.amount, required this.verb, this.slide = false});
  final int amount;
  final String verb;
  final bool slide;

  @override
  State<_Amounts> createState() => _AmountsState();
}

class _AmountsState extends State<_Amounts> {
  late int _amount = widget.amount;

  void _done() => Navigator.pop(context, _amount);

  @override
  Widget build(BuildContext context) {
    final label = '${widget.verb} ${Fmt.rupees(_amount)}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: RollingNumber(_amount, prefix: '₹', style: T.figureLarge),
            ),
            RoundButton(
              Icons.remove_rounded,
              label: '50 less',
              onTap: _amount > 50 ? () => setState(() => _amount -= 50) : null,
            ),
            const SizedBox(width: 8),
            RoundButton(
              Icons.add_rounded,
              label: '50 more',
              onTap: _amount < 5000 ? () => setState(() => _amount += 50) : null,
            ),
          ],
        ),
        const SizedBox(height: 16),
        ChoiceWrap(
          options: {
            for (final a in const [100, 200, 500, 1000, 2000]) a: Fmt.rupees(a),
          },
          isOn: (a) => a == _amount,
          onTap: (a) => setState(() => _amount = a),
        ),
        const SizedBox(height: 22),
        if (widget.slide)
          SlideToAct(label: 'Slide to ${label.toLowerCase()}', onDone: _done, reset: false)
        else
          CampusButton(label, icon: Icons.send_rounded, onTap: _done),
      ],
    );
  }
}
