import '../../../../core/core.dart';
import '../../../shared/requests/beds/bed_form.dart';
import 'room_news.dart';

/// The money on the "Living" tab: the balance of the wallet, what was spent today
/// against the daily limit, and the bills.
class MoneyPart extends StatelessWidget {
  const MoneyPart({super.key});

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final me = context.me;
    final now = context.watchNow();
    final wallet = context.watch<WalletStore>();
    final bills = context.watch<FinanceStore>().dueFor(me.id);
    final limit = wallet.dailyLimit(me.id), spent = wallet.spentToday(me.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHead(
          'Money',
          action: 'Wallet',
          onAction: () => context.openLink(const AppLink(LinkKind.wallet)),
        ),
        Press(
          onTap: () => context.openLink(const AppLink(LinkKind.wallet)),
          give: .985,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  RollingNumber(wallet.balance(me.id), prefix: '₹', style: T.figureLarge.size(44)),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Text(
                        limit == 0
                            ? '${Fmt.rupees(spent)} spent today'
                            : spent == 0
                            ? 'Nothing spent today of the ${Fmt.rupees(limit)} limit'
                            : '${Fmt.rupees(spent)} of ${Fmt.rupees(limit)} spent today',
                        style: T.small.tint(h.inkSoft),
                      ),
                    ),
                  ),
                ],
              ),
              if (limit > 0) ...[
                const SizedBox(height: 10),
                MeterBar(
                  (spent / limit).clamp(0.0, 1.0),
                  color: spent >= limit ? h.bad : null,
                  label: '${Fmt.rupees(spent)} of ${Fmt.rupees(limit)} spent today',
                ),
              ],
            ],
          ),
        ),
        if (bills.isNotEmpty) const SizedBox(height: 20),
        for (final b in bills.take(2))
          Padding(
            key: ValueKey(b.id),
            padding: const EdgeInsets.only(bottom: 12),
            child: Press(
              onTap: () => context.openLink(AppLink(LinkKind.invoice, b.id)),
              give: .98,
              child: SlipNote(
                paper: Paper.sky,
                icon: Icons.receipt_long_rounded,
                title: b.title,
                line: b.overdue(now)
                    ? 'Was due on ${Fmt.date(b.due)}'
                    : 'Due ${Fmt.onDay(b.due, now)}',
                figure: Fmt.rupees(b.amount),
              ),
            ),
          ),
        CampusRow(
          title: bills.length > 2 ? 'All ${bills.length} bills and receipts' : 'Bills and receipts',
          trailing: Icon(Icons.chevron_right_rounded, color: h.inkSoft),
          onTap: () => context.openLink(const AppLink(LinkKind.invoice)),
          rule: false,
        ),
      ],
    );
  }
}

/// The room on the "Living" tab, as a list of rows. Among them are the open
/// repair and the outpass.
class RoomPart extends StatelessWidget {
  const RoomPart({super.key});

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final me = context.me;
    final now = context.watchNow();
    final hour = now.hour + now.minute / 60;
    final mate = roommateOf(context);
    final repair = openRepair(context.watch<JobStore>(), me);
    final pass = context.watch<OutpassStore>().activeOf(me.id);
    final parcel = context.watch<GateStore>().parcelsFor(me.id).where((p) => p.waiting).firstOrNull;
    final hostel = context.watch<HostelStore>();
    final presence = mate == null ? null : hostel.presenceOf(mate.id);
    final wish = hostel.toHouse.where((b) => b.personId == me.id).firstOrNull;
    final asleep = hour >= 23 || hour < 6.5;
    final chevron = Icon(Icons.chevron_right_rounded, color: h.inkSoft);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Builder(
          builder: (context) => SectionHead(
            'Room ${me.room ?? ''}'.trim(),
            action: wish == null && me.room != null ? 'Another room' : null,
            onAction: () => context.pushPaper(const BedForm(), paper: Paper.canary),
          ),
        ),
        if (mate != null)
          CampusRow(
            leading: FaceAvatar.of(mate, asleep: asleep && presence == Presence.room),
            title: mate.name,
            sub: switch (presence!) {
              Presence.room => asleep ? 'Asleep in the other bed' : 'In the room',
              Presence.campus => 'Somewhere on campus',
              Presence.out => 'Out on a pass',
              Presence.late => 'Late back',
            },
            trailing: Icon(Icons.chat_bubble_outline_rounded, size: 21, color: h.inkSoft),
            onTap: () => context.openLink(chatWith(context, mate)),
          ),
        if (wish != null)
          CampusRow(
            leading: const _Mark(Icons.bed_outlined),
            title: 'You asked for another room',
            sub: '${context.campus.people.persona(Role.warden).first} looks for a free bed',
            trailing: chevron,
            onTap: () => context.openLink(AppLink(LinkKind.bed, wish.id)),
          ),
        if (parcel != null)
          CampusRow(
            leading: const _Mark(Icons.inventory_2_outlined),
            title: 'Parcel from ${parcel.carrier}',
            sub: 'Came to ${University.mainGate} ${Fmt.ago(parcel.at, now)}',
            trailing: chevron,
            onTap: () => context.openLink(AppLink(LinkKind.parcel, parcel.id)),
          ),
        CampusRow(
          leading: const _Mark(Icons.build_outlined),
          title: repair?.title ?? 'Something broken?',
          sub: switch (repair?.status) {
            null => 'Say what, and someone comes with tools',
            JobStatus.raised => 'Nobody has it yet',
            JobStatus.assigned =>
              repair!.assigneeId == null
                  ? 'Booked'
                  : '${context.campus.people.byId(repair.assigneeId!).first} has the job',
            _ => 'Being fixed now',
          },
          trailing: chevron,
          onTap: () => context.openLink(AppLink(LinkKind.job, repair?.id)),
        ),
        CampusRow(
          leading: const _Mark(Icons.nightlight_outlined),
          title: pass == null ? 'Gates close at $_curfew' : 'Outpass to ${pass.destination}',
          sub: switch (pass?.status) {
            null => 'Staying out later needs an outpass',
            PassStatus.requested => 'Waiting for a signature from home',
            PassStatus.consented => 'Waiting for the warden’s stamp',
            PassStatus.approved => 'Ready. Leave ${Fmt.dayTimeIn(pass!.leaveAt, now)}',
            _ => 'Be back ${Fmt.dayTimeIn(pass!.backBy, now)}',
          },
          trailing: chevron,
          onTap: () => context.openLink(AppLink(LinkKind.outpass, pass?.id)),
          rule: false,
        ),
      ],
    );
  }

  static final _curfew = Fmt.time(DateTime(2000, 1, 1, University.curfewHour));
}

/// An icon in a box as wide as a face, so that all rows line up.
class _Mark extends StatelessWidget {
  const _Mark(this.icon);
  final IconData icon;

  @override
  Widget build(BuildContext context) =>
      SizedBox(width: 44, height: 44, child: Icon(icon, size: 25, color: context.hues.ink));
}
