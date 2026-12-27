import '../../../core/core.dart';
import '../outpass/outpass_form.dart';

/// The pile of slips on the Today tab: every open matter of the signed-in
/// student, such as an outpass, an order, a parcel or a bill that is due. The
/// most urgent ones come first, and a tap on a slip opens its page.
class Desk extends StatelessWidget {
  const Desk({super.key});

  @override
  Widget build(BuildContext context) {
    final me = context.me;
    final now = context.watchNow();
    final passes = context.watch<OutpassStore>().openOf(me.id);
    final order = context.watch<CanteenStore>().liveOrderOf(me.id);
    final library = context.watch<LibraryStore>(), loans = library.openLoansOf(me.id);
    final gate = context.watch<GateStore>(), parcels = gate.parcelsFor(me.id);
    final jobs = context.watch<JobStore>().raisedBy(me.id);
    final bills = context.watch<FinanceStore>().dueFor(me.id);
    final visits = context.watch<HealthStore>();
    final events = context.watch<BoardStore>().upcoming;
    final papers = context.watch<PaperStore>().of(me.id), inbox = context.campus.inbox;
    bool unseen(PaperRequest p) => inbox.hasNews(me.id, AppLink(LinkKind.paper, p.id));
    // Builds the pile again when news about a paper has been read, but not for
    // every other message.
    context.select<InboxStore, int>((_) => papers.where(unseen).length);
    final ride = context.watch<TransitStore>().rideOf(me.id);

    void open(String kind, String id) => context.openLink(AppLink(kind, id));
    Widget slip(String kind, String id, Widget child) => Press(
      key: ValueKey('$kind-$id'),
      onTap: () => open(kind, id),
      give: .98,
      child: SlipHero(id: '$kind-$id', child: child),
    );

    final visit = visits.of(me.id).where((v) => v.open).firstOrNull;
    final ahead = visit == null ? 0 : visits.queue.where((v) => v.token < visit.token).length;

    final clinic = visit == null
        ? null
        : slip(
            LinkKind.visit,
            visit.id,
            SlipNote(
              paper: Paper.mint,
              icon: Icons.medical_services_rounded,
              title: University.clinic,
              line: switch (visit.status) {
                VisitStatus.inRoom => 'Dr. Ao will see you now',
                VisitStatus.waiting =>
                  ahead == 0
                      ? 'You are next'
                      : '${Fmt.plural(ahead, 'person', 'people')} before you',
                _ => Fmt.dayTime(visit.at, now),
              },
              figure: '${visit.token}',
            ),
          );
    // Somebody who is already at the health centre waits for their number, so
    // that slip goes on top. A visit that is only booked comes further down.
    final sits = visit != null && visit.status != VisitStatus.booked;

    return SlipPile(
      title: 'On your desk',
      top: 14,
      slips: [
        if (sits) clinic!,
        if (ride != null) slip(LinkKind.trip, ride.routeId, RideSlip(ride)),
        if (order != null) slip(LinkKind.order, order.id, TokenSlip(order, compact: true)),
        for (final p in passes) slip(LinkKind.outpass, p.id, OutpassSlip(p, compact: true)),
        if (!sits) ?clinic,
        for (final v
            in gate
                .visitorsOf(me.id)
                .where(
                  (v) =>
                      v.status == VisitorStatus.inside ||
                      v.status == VisitorStatus.expected && sameDay(v.expectedAt, now),
                ))
          slip(LinkKind.visitor, v.id, VisitorSlip(v, compact: true)),
        for (final p in parcels.where((p) => p.waiting))
          slip(LinkKind.parcel, p.id, ParcelSlip(p, showCode: true)),
        for (final h in library.holds.where((h) => h.personId == me.id && library.kept(h)))
          Press(
            key: ValueKey('hold-${h.bookId}'),
            onTap: () => context.openLink(h.link),
            give: .98,
            child: SlipNote(
              paper: Paper.mint,
              icon: Icons.bookmark_rounded,
              title: library.book(h.bookId).title,
              line: 'Kept for you at the desk until tomorrow',
            ),
          ),
        for (final l in loans.where((l) => l.dueAt.difference(now).inDays <= 3))
          slip(
            LinkKind.loan,
            l.id,
            SlipNote(
              paper: Paper.mint,
              icon: Icons.menu_book_rounded,
              title: library.book(l.bookId).title,
              line: loanLine(l, now),
              urgent: l.daysLate(now) > 0,
            ),
          ),
        // A certificate stays in the pile until the student has seen whether it
        // was sealed or declined.
        for (final p in papers.where((p) => p.status == PaperStatus.asked || unseen(p)))
          slip(
            LinkKind.paper,
            p.id,
            SlipNote(
              paper: Paper.white,
              icon: Icons.workspace_premium_rounded,
              title: p.kind.label,
              line: switch (p.status) {
                PaperStatus.asked => 'On ${context.campus.people.persona(Role.admin).first}’s desk',
                PaperStatus.sealed => 'Sealed. It is yours to pick up',
                PaperStatus.refused => 'Declined. Read why',
              },
              urgent: p.status == PaperStatus.refused,
            ),
          ),
        for (final j in jobs.where((j) => j.status == JobStatus.done || j.open))
          slip(LinkKind.job, j.id, JobSlip(j, compact: true)),
        for (final i in bills.where((i) => i.due.difference(now).inDays <= 7))
          slip(LinkKind.invoice, i.id, InvoiceSlip(i, compact: true)),
        for (final e in events.where(
          (e) => e.going.contains(me.id) && e.start.difference(now).inHours < 36,
        ))
          slip(
            LinkKind.event,
            e.id,
            SlipNote(
              paper: Paper.lilac,
              icon: Icons.confirmation_number_rounded,
              title: e.title,
              line: '${Fmt.dayTime(e.start, now)}, ${e.place}',
            ),
          ),
      ],
    );
  }
}

/// The row of blank pads on the Today tab. Each opens the form for one kind of
/// request: an outpass, food, a doctor's visit, a repair or a certificate.
class DeskPads extends StatelessWidget {
  const DeskPads({super.key});

  @override
  Widget build(BuildContext context) => PadTray([
    Pad(
      'Outpass',
      icon: Icons.directions_walk_rounded,
      paper: Paper.canary,
      onTap: (sheet) => sheet.pushPaper(const OutpassForm(), paper: Paper.canary),
    ),
    Pad(
      'Order food',
      icon: Icons.lunch_dining_rounded,
      paper: Paper.pink,
      onTap: (sheet) => sheet.openLink(const AppLink(LinkKind.order)),
    ),
    Pad(
      'See the doctor',
      icon: Icons.medical_services_rounded,
      paper: Paper.mint,
      onTap: (sheet) => sheet.openLink(const AppLink(LinkKind.visit)),
    ),
    Pad(
      'A repair',
      icon: Icons.handyman_rounded,
      paper: Paper.buff,
      onTap: (sheet) => sheet.openLink(const AppLink(LinkKind.job)),
    ),
    Pad(
      'A certificate',
      icon: Icons.workspace_premium_rounded,
      paper: Paper.white,
      onTap: (sheet) => sheet.openLink(const AppLink(LinkKind.paper)),
    ),
  ]);
}
