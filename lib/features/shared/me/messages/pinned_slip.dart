import '../../../../core/core.dart';

/// The slip a message is about, pinned under the words. A touch opens it.
class PinnedSlip extends StatelessWidget {
  const PinnedSlip(this.link, {super.key});
  final AppLink link;

  @override
  Widget build(BuildContext context) {
    final slip = switch (link) {
      AppLink(kind: LinkKind.invoice, :final id?) => InvoiceSlip(
        context.watch<FinanceStore>().byId(id),
        compact: true,
      ),
      AppLink(kind: LinkKind.wallet) => _wallet(context),
      _ => null,
    };
    return slip == null
        ? const SizedBox.shrink()
        : Press(onTap: () => context.openLink(link), give: .98, child: slip);
  }

  Widget _wallet(BuildContext context) {
    final wallet = context.watch<WalletStore>(),
        student = context.campus.people.persona(Role.student).id;
    final fills = context.me.role == Role.guardian, cap = wallet.dailyLimit(student);
    return SlipNote(
      paper: Paper.sky,
      icon: Icons.account_balance_wallet_rounded,
      title: link != WalletStore.limit
          ? '${Fmt.rupees(wallet.balance(student))} in the wallet'
          : (cap == 0 ? 'No daily limit' : '${Fmt.rupees(cap)} a day'),
      line: !fills
          ? 'Look into the wallet'
          : (link == WalletStore.limit ? 'Turn the knob' : 'Put something in'),
    );
  }
}
