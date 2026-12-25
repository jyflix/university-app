import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../campus/board.dart';
import '../campus/canteen.dart';
import '../campus/exams.dart';
import '../campus/finance.dart';
import '../campus/gate.dart';
import '../campus/health.dart';
import '../campus/jobs.dart';
import '../campus/leave.dart';
import '../campus/library.dart';
import '../campus/outpass.dart';
import '../campus/papers.dart';
import '../campus/people.dart';
import '../campus/store.dart';
import '../campus/university.dart';
import '../design/hues.dart';
import '../design/theme.dart';
import '../design/type.dart';
import '../face/face_avatar.dart';
import '../fmt.dart';
import '../motion/appear.dart';
import '../motion/resize.dart';
import '../props/gold_seal.dart';
import 'ink.dart';
import 'marks.dart';
import 'slip.dart';

/// The printed forms of the university. Every role that touches a form shows
/// the same widget, so a mark made by one person is seen by the next. Rebuild
/// them when their store changes and the new mark plays itself.

/// Room inside a small slip. The full forms start at the same corner, so the
/// heading stays where it is while one grows into the other.
const _small = EdgeInsets.fromLTRB(18, 14, 18, 16);

/// A line on a bill: name, a run of dots, an amount.
class SlipLine extends StatelessWidget {
  const SlipLine(this.label, this.value, {super.key, this.strong = false});
  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final style = (strong ? T.lead.weight(740) : T.body).tint(Hues.slipInk);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      // A table, because it lets a long name wrap and still gives the dots what
      // is left over.
      child: Table(
        columnWidths: const {0: IntrinsicColumnWidth(), 1: FlexColumnWidth(), 2: IntrinsicColumnWidth()},
        defaultVerticalAlignment: TableCellVerticalAlignment.bottom,
        children: [
          TableRow(children: [
            Padding(padding: const EdgeInsets.only(right: 6), child: Text(label, style: style)),
            const Padding(padding: EdgeInsets.only(bottom: 6), child: DottedRule()),
            Padding(padding: const EdgeInsets.fromLTRB(6, 0, 0, 2), child: Text(value, maxLines: 1, style: (strong ? T.figure.size(19) : T.figureSmall).tint(Hues.slipInk))),
          ]),
        ],
      ),
    );
  }
}

/// The canary outpass.
class OutpassSlip extends StatelessWidget {
  const OutpassSlip(this.pass, {super.key, this.compact = false, this.lift = 1, this.through});
  final Outpass pass;

  /// Only the heading, the trip and its state, for lists.
  final bool compact;
  final double lift;

  /// Colour seen through the punched holes. The page's ground when null.
  final Color? through;

  @override
  Widget build(BuildContext context) {
    final who = context.campus.people.byId(pass.studentId);
    final guardian = context.campus.people.find(who.guardianId)?.name ?? 'Guardian';
    final now = context.watchNow();
    final late = pass.lateAt(now);
    final mark = pass.stamp;
    final stamp = switch (pass.status) {
      PassStatus.declined => const RubberStamp('DECLINED', color: Hues.stampRed, size: 21),
      _ => RubberStamp.round('APPROVED', rim: 'GULMOHAR UNIVERSITY HOSTELS', sub: Fmt.dayMonth(pass.approvedAt ?? now).toUpperCase(), size: 104, angle: mark?.turn ?? -.2),
    };
    if (compact) {
      return Slip(
        paper: Paper.canary,
        lift: lift,
        bottom: SlipEdge.cut,
        padding: _small,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('Outpass', style: T.heading.width(88).weight(760))),
            Text(pass.code, style: T.figureSmall.tint(Hues.stampRed).size(16)),
          ]),
          const SizedBox(height: 4),
          Text('${who.first} to ${pass.destination}', maxLines: 1, overflow: TextOverflow.ellipsis, style: T.lead),
          const SizedBox(height: 2),
          Text(outpassLine(pass, now), maxLines: 2, overflow: TextOverflow.ellipsis, style: T.small.weight(560).tint(late ? Hues.stampRed : Hues.slipInkSoft)),
        ]),
      );
    }
    final paper = Slip(
      paper: Paper.canary,
      lift: lift,
      padding: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Stamped(
          down: pass.approvedAt != null || pass.status == PassStatus.declined,
          newest: pass.outAt == null && pass.status != PassStatus.cancelled,
          stamp: stamp,
          corner: pass.status == PassStatus.declined ? const Offset(14, 44) : const Offset(16, 12),
          spot: mark == null || pass.status == PassStatus.declined ? null : Offset(mark.x, mark.y),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SlipHead(title: 'Outpass', number: pass.code, issuer: '${University.hostel}, ${University.town}'),
              const SizedBox(height: 14),
              SlipField('Name and room', '${who.name}, ${who.room ?? 'day scholar'}', strong: true),
              const SizedBox(height: 8),
              SlipField(pass.kind.label, '${pass.destination}. ${pass.reason}'),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: SlipField('Leaves', Fmt.dayTime(pass.leaveAt, now), fit: true)),
                const SizedBox(width: 18),
                Expanded(child: SlipField('Back by', Fmt.dayTime(pass.backBy, now), fit: true)),
              ]),
              const SizedBox(height: 12),
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (pass.ink case final ink? when pass.consentAt != null) Semantics(label: 'Signed by $guardian', child: InkMark(ink)) else Signature(guardian, signed: pass.consentAt != null),
                    const SizedBox(width: 136, child: DottedRule()),
                    const SizedBox(height: 3),
                    Text('Guardian', style: T.tiny.tint(Hues.slipInkSoft)),
                  ]),
                ),
                StampSpot('Warden’s stamp', size: 104, used: pass.approvedAt != null || pass.status == PassStatus.declined || pass.status == PassStatus.cancelled),
              ]),
            ]),
          ),
        ),
        // Below the stamp, which would lie on a long one.
        if (pass.declineReason != null) Padding(padding: const EdgeInsets.fromLTRB(18, 0, 18, 14), child: Text('“${pass.declineReason}”', style: T.body.weight(560).tint(Hues.stampRed))),
        const _Perforation(),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
          child: Row(children: [
            Expanded(child: Punch(label: 'Out', time: pass.outAt == null ? null : Fmt.time(pass.outAt!), newest: pass.inAt == null, through: through ?? context.hues.ground)),
            Expanded(child: Punch(label: 'In', time: pass.inAt == null ? null : Fmt.time(pass.inAt!), through: through ?? context.hues.ground)),
          ]),
        ),
      ]),
    );
    return Stamped(
      down: pass.status == PassStatus.cancelled,
      at: const Alignment(.76, .36),
      stamp: const RubberStamp('TAKEN BACK', color: Hues.stampRed, size: 25),
      child: paper,
    );
  }
}

/// One line on where a pass stands.
String outpassLine(Outpass p, DateTime now) => switch (p.status) {
      _ when p.overAt(now) => 'Not used. It ran until ${Fmt.dayTimeIn(p.backBy, now)}',
      PassStatus.requested => 'Waiting for a guardian’s signature',
      PassStatus.consented => 'Signed. Waiting for the warden’s stamp',
      PassStatus.approved => 'Stamped. Leaves ${Fmt.dayTimeIn(p.leaveAt, now)}',
      PassStatus.out => p.lateAt(now) ? 'Late. Was due back ${Fmt.at(p.backBy, now)}' : 'Out. Back ${Fmt.by(p.backBy, now)}',
      PassStatus.returned => 'Back ${Fmt.at(p.inAt!, now)}${p.lateAt(now) ? ', late' : ''}',
      PassStatus.declined => 'Declined by the ${(p.declinedBy ?? Role.warden).label.toLowerCase()}',
      PassStatus.cancelled => 'Taken back',
    };

class _Perforation extends StatelessWidget {
  const _Perforation();

  @override
  Widget build(BuildContext context) => CustomPaint(size: const Size(double.infinity, 3), painter: _PerforationPainter());
}

class _PerforationPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Hues.slipInk.withValues(alpha: .38)
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round;
    for (var x = 7.0; x < size.width - 6; x += 8.5) {
      canvas.drawLine(Offset(x, 1.5), Offset(x + 3.6, 1.5), p);
    }
  }

  @override
  bool shouldRepaint(_PerforationPainter old) => false;
}

/// The pink canteen token.
class TokenSlip extends StatelessWidget {
  const TokenSlip(this.order, {super.key, this.lift = 1, this.showName = false, this.compact = false});
  final Order order;
  final double lift;

  /// For the kitchen, which needs to know whose it is.
  final bool showName;

  /// Number and dishes only.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final canteen = context.campus.canteen;
    final now = context.watchNow();
    final who = context.campus.people.find(order.personId);
    return Slip(
      paper: Paper.pink,
      lift: lift,
      top: SlipEdge.cut,
      bottom: SlipEdge.zigzag,
      padding: EdgeInsets.fromLTRB(16, compact ? 12 : 16, 16, compact ? 16 : 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${order.token}', style: T.figureLarge.size(compact ? 46 : 68)),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: compact ? 4 : 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(showName ? who?.name ?? 'Walk-in' : 'Canteen token', maxLines: 1, overflow: TextOverflow.ellipsis, style: T.lead.weight(700)),
                Text(tokenLine(order, now), style: T.small.weight(560).tint(Hues.slipInkSoft)),
              ]),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        for (final e in order.lines.entries)
          if (compact)
            Text('${e.value} × ${canteen.dish(e.key).name}', maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body.weight(560))
          else
            SlipLine('${e.value} × ${canteen.dish(e.key).name}', Fmt.rupees(canteen.dish(e.key).price * e.value)),
        if (order.note.isNotEmpty) ...[
          const SizedBox(height: 5),
          Text('“${order.note}”', style: T.small.weight(600).tint(Hues.stampRed)),
        ],
        if (!compact) ...[
          const SizedBox(height: 4),
          SlipLine('Total', Fmt.rupees(order.total), strong: true),
          const SizedBox(height: 12),
          BarStrip('${order.id}-${order.token}'),
        ],
      ]),
    );
  }
}

/// One line on where an order stands.
String tokenLine(Order o, DateTime now) => switch (o.status) {
      OrderStatus.placed => 'On the rail since ${Fmt.time(o.placedAt)}',
      OrderStatus.cooking => 'Cooking now',
      OrderStatus.ready => 'Ready at the counter',
      OrderStatus.collected => 'Collected at ${Fmt.time(o.collectedAt ?? now)}',
      OrderStatus.cancelled => 'Cancelled',
    };

/// The sky-blue fee bill. Paying stamps it.
class InvoiceSlip extends StatelessWidget {
  const InvoiceSlip(this.invoice, {super.key, this.compact = false, this.lift = 1, this.showName = false});
  final Invoice invoice;
  final bool compact;
  final double lift;
  final bool showName;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final i = invoice;
    final paid = i.status == InvoiceStatus.paid;
    final who = context.campus.people.byId(i.studentId);
    final when = switch (i.status) {
      InvoiceStatus.paid => 'Paid ${Fmt.dayIn(i.paidAt!, now)}${i.how}',
      InvoiceStatus.waived => 'Waived',
      InvoiceStatus.due => i.overdue(now) ? 'Was due ${Fmt.dayMonth(i.due)}' : 'Due ${Fmt.dayMonth(i.due)}',
    };
    final overdue = i.overdue(now);
    if (compact) {
      return Slip(
        paper: Paper.sky,
        lift: lift,
        padding: _small,
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(showName ? who.name : i.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.lead.weight(680)),
              const SizedBox(height: 2),
              Text(showName ? '${i.title}. $when' : when, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.small.weight(560).tint(overdue ? Hues.stampRed : Hues.slipInkSoft)),
            ]),
          ),
          const SizedBox(width: 12),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(Fmt.rupees(i.amount), style: T.figure),
            if (i.status != InvoiceStatus.due) ...[
              const SizedBox(height: 4),
              RubberStamp(paid ? 'PAID' : 'WAIVED', color: Hues.stampRed, size: 15, angle: -.08),
            ],
          ]),
        ]),
      );
    }
    final open = i.status == InvoiceStatus.due;
    final slip = Stamped(
      down: !open,
      corner: const Offset(20, 26),
      stamp: RubberStamp(paid ? 'PAID' : 'WAIVED', sub: paid ? '${Fmt.dayMonth(i.paidAt!)}  ${Fmt.time(i.paidAt!)}'.toUpperCase() : null, color: Hues.stampRed, size: 34, angle: -.16),
      child: Slip(
        paper: Paper.sky,
        lift: lift,
        bottom: SlipEdge.zigzag,
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SlipHead(title: i.title, number: paid ? i.receiptNo : null, issuer: 'Accounts office, ${University.short}'),
          const SizedBox(height: 12),
          SlipField('Student', '${who.name}, ${who.title}'),
          const SizedBox(height: 12),
          for (final l in i.lines) SlipLine(l.what, Fmt.rupees(l.amount)),
          if (i.concession > 0) SlipLine(i.concessionReason ?? 'Concession', Fmt.rupees(-i.concession)),
          const SizedBox(height: 4),
          SlipLine(paid ? 'Total' : 'To pay', Fmt.rupees(i.amount), strong: true),
          const SizedBox(height: 6),
          // The stamp says when it was paid.
          Text(paid ? 'Paid${i.how}' : when, style: T.small.weight(600).tint(overdue ? Hues.stampRed : Hues.slipInkSoft)),
          Resize(child: SizedBox(height: open ? 0 : 84, width: double.infinity)),
        ]),
      ),
    );
    // Whoever takes something off a bill signs for it, on the bill.
    return Stack(children: [
      slip,
      Positioned(
        right: open ? 18 : null,
        left: open ? null : 18,
        bottom: open ? 11 : 24,
        child: IgnorePointer(
          child: ExcludeSemantics(
            excluding: i.concession == 0,
            child: Signature(context.campus.people.persona(Role.accounts).name, signed: i.concession > 0, size: const Size(94, 29)),
          ),
        ),
      ),
    ]);
  }
}

/// The receipt for a paid bill, the same one for whoever looks at it.
class ReceiptSlip extends StatelessWidget {
  const ReceiptSlip(this.bill, {super.key});
  final Invoice bill;

  @override
  Widget build(BuildContext context) => Slip(
        paper: Paper.white,
        bottom: SlipEdge.zigzag,
        padding: const EdgeInsets.fromLTRB(18, 19, 18, 26),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SlipHead(title: 'Receipt', number: bill.receiptNo, issuer: University.name),
          const SizedBox(height: 12),
          SlipField('Student', context.campus.people.byId(bill.studentId).name),
          const SizedBox(height: 8),
          SlipField('For', bill.title),
          const SizedBox(height: 8),
          SlipLine('Amount', Fmt.rupees(bill.amount), strong: true),
          SlipLine('Paid', bill.how.isEmpty ? 'at the counter' : bill.how.trim()),
          SlipLine(Fmt.date(bill.paidAt!), Fmt.time(bill.paidAt!)),
          const SizedBox(height: 14),
          BarStrip(bill.receiptNo, height: 40),
        ]),
      );
}

/// The mint slip pasted inside a library book, with every due date stamped on it.
class LoanSlip extends StatelessWidget {
  const LoanSlip(this.loan, {super.key, this.showName = false, this.lift = 1});
  final Loan loan;
  final bool showName;
  final double lift;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final book = context.campus.library.book(loan.bookId);
    final who = context.campus.people.byId(loan.personId);
    final late = loan.daysLate(now);
    return Slip(
      paper: Paper.mint,
      lift: lift,
      lines: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SlipHead(title: 'Date due', number: book.shelf, issuer: University.library),
        const SizedBox(height: 12),
        Text(book.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.lead.weight(700)),
        Text(showName ? (loan.out ? 'With ${who.name}' : '${who.name} had it') : book.author, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.small.tint(Hues.slipInkSoft)),
        const SizedBox(height: 14),
        Wrap(spacing: 14, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          // Older dates are crossed out by the next stamp.
          for (var i = loan.renewals; i > 0; i--)
            Opacity(
              opacity: .5,
              child: RubberStamp(Fmt.dayMonth(dayPlus(loan.dueAt, -LibraryStore.loanDays * i)).toUpperCase(), size: 15, angle: i.isEven ? .04 : -.05),
            ),
          Stamped(
            key: const ValueKey('due'),
            down: true,
            says: loan.renewals,
            newest: loan.out,
            at: Alignment.centerLeft,
            stamp: RubberStamp(Fmt.dayMonth(loan.dueAt).toUpperCase(), size: 20, angle: -.05, color: late > 0 && loan.out ? Hues.stampRed : Hues.stampInk),
            child: const SizedBox(width: 92, height: 38),
          ),
          Stamped(
            key: const ValueKey('back'),
            down: !loan.out,
            at: Alignment.centerLeft,
            stamp: const RubberStamp('RETURNED', size: 20, angle: .04),
            child: SizedBox(width: loan.out ? 0 : 124, height: 38),
          ),
        ]),
        const SizedBox(height: 8),
        Text(loanLine(loan, now), style: T.small.weight(600).tint(late > 0 && loan.out ? Hues.stampRed : Hues.slipInkSoft)),
      ]),
    );
  }
}

String loanLine(Loan l, DateTime now) {
  if (!l.out) return 'Back on the shelf since ${Fmt.dayMonth(l.returnedAt!)}${l.fine(now) == 0 ? '' : ', fine of ${Fmt.rupees(l.fine(now))} ${l.finePaid ? 'paid' : 'open'}'}';
  final late = l.daysLate(now);
  if (late > 0) return '${Fmt.plural(late, 'day')} late, fine so far ${Fmt.rupees(l.fine(now))}';
  final left = daysBetween(now, l.dueAt);
  return 'Due back ${left < 2 ? Fmt.dayIn(l.dueAt, now) : 'in $left days'}';
}

/// The buff job card for a repair.
class JobSlip extends StatelessWidget {
  const JobSlip(this.job, {super.key, this.compact = false, this.lift = 1});
  final Job job;
  final bool compact;
  final double lift;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final people = context.campus.people;
    final fixer = people.find(job.assigneeId);
    return Stamped(
      down: job.doneAt != null,
      at: Alignment(.86, compact ? 0 : -.3),
      stamp: RubberStamp('FIXED', size: compact ? 19 : 25, angle: -.14),
      child: Slip(
        paper: Paper.buff,
        lift: lift,
        padding: compact ? _small : const EdgeInsets.fromLTRB(18, 14, 18, 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (!compact) ...[const SlipHead(title: 'Job card', issuer: 'Facilities office'), const SizedBox(height: 12)],
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(job.kind.icon, size: 22, color: Hues.slipInk),
            const SizedBox(width: 11),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(job.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.lead.weight(700)),
                Text('${job.place}, ${Fmt.ago(job.raisedAt, now)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: T.small.weight(540).tint(Hues.slipInkSoft)),
              ]),
            ),
            if (job.urgent && job.open) Text('Urgent', style: T.label.tint(Hues.stampRed)),
            // Room for the stamp.
            if (job.doneAt != null) SizedBox(width: compact ? 74 : 92),
          ]),
          if (!compact) ...[
            if (job.detail.isNotEmpty) ...[const SizedBox(height: 10), Text(job.detail, style: T.body)],
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: SlipField('Asked by', people.byId(job.raisedBy).name)),
              const SizedBox(width: 18),
              Expanded(child: SlipField('Given to', fixer?.name ?? 'Nobody yet')),
            ]),
            if (job.fixed case final done?) ...[const SizedBox(height: 10), SlipField('What was done', done, maxLines: 5)],
          ],
        ]),
      ),
    );
  }
}

extension JobKindLook on JobKind {
  IconData get icon => switch (this) {
        JobKind.water => Icons.water_drop_rounded,
        JobKind.power => Icons.bolt_rounded,
        JobKind.furniture => Icons.chair_rounded,
        JobKind.network => Icons.wifi_rounded,
        JobKind.cleaning => Icons.cleaning_services_rounded,
        JobKind.other => Icons.handyman_rounded,
        JobKind.bus => Icons.directions_bus_rounded,
        JobKind.grounds => Icons.fence_rounded,
      };
}

String jobLine(Job j, PeopleStore people) => switch (j.status) {
      JobStatus.raised => 'Waiting to be picked up',
      JobStatus.assigned => 'Given to ${people.find(j.assigneeId)?.first ?? 'a technician'}',
      JobStatus.started => '${people.find(j.assigneeId)?.first ?? 'A technician'} is on it',
      JobStatus.done => 'Fixed. Waiting for a thumbs up',
      JobStatus.confirmed => 'Fixed and confirmed',
    };

/// The lilac visitor pass.
class VisitorSlip extends StatelessWidget {
  const VisitorSlip(this.visitor, {super.key, this.lift = 1, this.compact = false});
  final Visitor visitor;
  final double lift;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final host = context.campus.people.find(visitor.hostId);
    final v = visitor;
    final stamp = switch (v.status) {
      VisitorStatus.expected => null,
      VisitorStatus.inside => RubberStamp('INSIDE', sub: v.inAt == null ? null : Fmt.time(v.inAt!).toUpperCase(), size: 21),
      VisitorStatus.left => RubberStamp('LEFT', sub: v.outAt == null ? null : Fmt.time(v.outAt!).toUpperCase(), size: 21),
      VisitorStatus.turnedAway => RubberStamp('TURNED AWAY', sub: v.outAt == null ? null : Fmt.time(v.outAt!).toUpperCase(), color: Hues.stampRed, size: 18),
    };
    return Stamped(
      key: ValueKey(v.id),
      down: stamp != null,
      says: v.status,
      at: const Alignment(.9, 0),
      corner: compact ? null : const Offset(18, 16),
      stamp: stamp ?? const SizedBox.shrink(),
      child: Slip(
        paper: Paper.lilac,
        lift: lift,
        bottom: compact ? SlipEdge.plain : SlipEdge.cut,
        padding: compact ? _small : const EdgeInsets.fromLTRB(18, 14, 18, 20),
        child: compact
            ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(v.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.lead.weight(700)),
                Text('${v.purpose}, for ${host?.first ?? 'the office'}. ${Fmt.time(v.expectedAt)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: T.small.weight(540).tint(Hues.slipInkSoft)),
              ])
            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SlipHead(title: 'Visitor pass', number: v.code, issuer: University.mainGate),
                const SizedBox(height: 14),
                SlipField('Visitor', v.name, strong: true),
                const SizedBox(height: 8),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: SlipField('Here for', v.purpose)),
                  const SizedBox(width: 18),
                  Expanded(child: SlipField('Meeting', host?.styled ?? 'The office')),
                ]),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: SlipField('Expected', Fmt.dayTime(v.expectedAt, now))),
                  const SizedBox(width: 18),
                  Expanded(child: SlipField('Vehicle', v.vehicle ?? 'On foot')),
                ]),
                const SizedBox(height: 44),
              ]),
      ),
    );
  }
}

/// The mint note a doctor writes after a visit.
class RestSlip extends StatelessWidget {
  const RestSlip(this.visit, {super.key, this.lift = 1, this.signed = true});
  final Visit visit;
  final double lift;
  final bool signed;

  @override
  Widget build(BuildContext context) {
    final who = context.campus.people.byId(visit.personId);
    final doctor = context.campus.people.persona(Role.health);
    return Slip(
      paper: Paper.mint,
      lift: lift,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SlipHead(title: 'Medical note', number: 'No. ${visit.token}', issuer: University.clinic),
        const SizedBox(height: 12),
        SlipField('For', '${who.name}, ${Fmt.date(visit.seenAt ?? visit.at)}', strong: true),
        const SizedBox(height: 8),
        SlipField('Came in with', visit.reason),
        if (visit.note != null) ...[const SizedBox(height: 8), SlipField('Advice', visit.note!, maxLines: 5)],
        if (visit.medicines.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text('Medicines', style: T.tiny.tint(Hues.slipInkSoft)),
          for (final MapEntry(key: name, value: how) in visit.medicines.entries)
            Text.rich(TextSpan(text: name, children: [if (how.isNotEmpty) TextSpan(text: '  $how', style: const TextStyle(fontVariations: [FontVariation('wght', 460)]))]), style: T.body.weight(640)),
        ],
        if (visit.restDays > 0) ...[
          const SizedBox(height: 10),
          Text('Rest for ${Fmt.plural(visit.restDays, 'day')}', style: T.heading),
        ],
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: Column(children: [
            Signature(doctor.name, signed: signed),
            Text(doctor.styled, style: T.tiny.tint(Hues.slipInkSoft)),
          ]),
        ),
      ]),
    );
  }
}

/// A teacher's leave request.
class LeaveSlip extends StatelessWidget {
  const LeaveSlip(this.leave, {super.key, this.lift = 1});
  final Leave leave;
  final double lift;

  @override
  Widget build(BuildContext context) {
    final people = context.campus.people;
    final who = people.byId(leave.personId);
    final l = leave;
    return Stamped(
      down: l.status != LeaveStatus.pending,
      corner: l.status == LeaveStatus.declined ? const Offset(16, 40) : const Offset(18, 16),
      stamp: l.status == LeaveStatus.declined
          ? const RubberStamp('DECLINED', color: Hues.stampRed, size: 21)
          : RubberStamp.round('GRANTED', rim: 'OFFICE OF THE REGISTRAR', sub: l.decidedAt == null ? null : Fmt.dayMonth(l.decidedAt!).toUpperCase(), size: 96),
      child: Slip(
        paper: Paper.buff,
        lift: lift,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SlipHead(title: 'Leave request', number: Fmt.plural(l.days, 'day'), issuer: 'Office of the Registrar'),
          const SizedBox(height: 12),
          SlipField('Name', who.styled, strong: true),
          const SizedBox(height: 8),
          SlipField('Dates', l.days == 1 ? Fmt.date(l.from) : '${Fmt.date(l.from)} to ${Fmt.date(l.to)}'),
          const SizedBox(height: 8),
          SlipField('Reason', l.reason, maxLines: 3),
          if (l.declineReason != null) ...[const SizedBox(height: 8), Text('“${l.declineReason}”', style: T.body.weight(560).tint(Hues.stampRed))],
          const SizedBox(height: 8),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(child: SlipField(who.role == Role.teacher ? 'Classes taken by' : 'Work covered by', people.find(l.coverId)?.styled ?? (who.role == Role.teacher ? 'The office decides' : 'Nobody needed'))),
            const SizedBox(width: 16),
            StampSpot('Registrar’s seal', size: 96, used: l.status != LeaveStatus.pending),
          ]),
        ]),
      ),
    );
  }
}

/// A sealed paper from the registrar.
class PaperSlip extends StatelessWidget {
  const PaperSlip(this.request, {super.key, this.lift = 1, this.tilt, this.seal});
  final PaperRequest request;
  final double lift;

  /// How it is held, for the light on the gold.
  final ValueListenable<Offset>? tilt;

  /// A key for the seal.
  final Key? seal;

  @override
  Widget build(BuildContext context) {
    final r = request;
    final people = context.campus.people;
    final who = people.byId(r.studentId);
    final registrar = people.persona(Role.admin);
    final sealed = r.status == PaperStatus.sealed;
    final body = switch (r.kind) {
      PaperKind.bonafide => 'This is to certify that ${who.name}, card ${who.cardNo}, is a student of this university in the ${who.title} programme.',
      PaperKind.transcript => 'This is a true record of the grades earned by ${who.name}, card ${who.cardNo}, in every semester completed so far.',
      PaperKind.idCard when sealed => '${who.name} has a new campus card, number ${who.cardNo}. The old one has stopped working.',
      PaperKind.idCard => 'Issue a new campus card to ${who.name}. The old card ${who.cardNo} stops working when this is sealed.',
      PaperKind.nameChange when sealed && r.corrected != null => 'The name on record for card ${who.cardNo} is ${r.corrected!.$1} from now on, as on the ${r.corrected!.$2}.',
      PaperKind.nameChange => 'Correct the name on record for card ${who.cardNo}. ${r.why}',
    };
    final paper = Stamped(
      down: r.status == PaperStatus.refused,
      corner: const Offset(26, 58),
      stamp: const RubberStamp('DECLINED', color: Hues.stampRed, size: 22),
      child: Slip(
        paper: Paper.white,
        lift: lift,
        padding: const EdgeInsets.all(9),
        child: DecoratedBox(
          decoration: BoxDecoration(border: Border.all(color: Hues.stampInk.withValues(alpha: .5), width: 1.4), borderRadius: BorderRadius.circular(3)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
            child: Column(children: [
              Text(University.name, textAlign: TextAlign.center, style: T.heading.width(112).weight(760)),
              Text('${University.town}, since ${University.founded}', style: T.tiny.tint(Hues.slipInkSoft)),
              const SizedBox(height: 16),
              Text(r.kind.label, textAlign: TextAlign.center, style: T.title.size(23)),
              const SizedBox(height: 10),
              Text(body, textAlign: TextAlign.center, style: T.body),
              if (r.declineReason != null) ...[const SizedBox(height: 10), Text('“${r.declineReason}”', textAlign: TextAlign.center, style: T.body.weight(560).tint(Hues.stampRed))],
              const SizedBox(height: 16),
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.bottomLeft,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Signature(registrar.name, signed: sealed, size: const Size(118, 38)),
                      Text('Registrar', style: T.tiny.tint(Hues.slipInkSoft)),
                      const SizedBox(height: 8),
                      Text(r.serial, style: T.figureSmall.tint(Hues.stampRed)),
                    ]),
                  ),
                ),
                StampSpot('Seal', size: 112, used: r.status != PaperStatus.asked),
              ]),
            ]),
          ),
        ),
      ),
    );
    return Stack(clipBehavior: Clip.none, children: [
      paper,
      if (sealed) Positioned(right: 22, bottom: 24, child: GoldSeal(key: seal, tilt: tilt)),
    ]);
  }
}

/// Counter slip for a parcel. The owner reads the four digits to the guard.
class ParcelSlip extends StatelessWidget {
  const ParcelSlip(this.parcel, {super.key, this.showCode = false, this.lift = 1});
  final Parcel parcel;

  /// Only its owner may see the code.
  final bool showCode;
  final double lift;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final who = context.campus.people.byId(parcel.personId);
    return Stamped(
      down: !parcel.waiting,
      at: const Alignment(.86, 0),
      stamp: const RubberStamp('COLLECTED', size: 19),
      child: Slip(
        paper: Paper.lilac,
        lift: lift,
        padding: _small,
        child: Row(children: [
          const Icon(Icons.inventory_2_rounded, color: Hues.slipInk),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(showCode ? parcel.carrier : who.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.lead.weight(700)),
              Text('${showCode ? 'At ${University.mainGate}' : parcel.carrier}, ${Fmt.ago(parcel.at, now)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: T.small.weight(540).tint(Hues.slipInkSoft)),
            ]),
          ),
          if (showCode && parcel.waiting) Text(parcel.otp.split('').join(' '), style: T.figure.size(24)),
        ]),
      ),
    );
  }
}

/// An event ticket in the poster's colour, with a stub to tear at the door.
class EventTicket extends StatelessWidget {
  const EventTicket(this.event, this.person, {super.key, this.lift = 1});
  final CampusEvent event;
  final Person person;
  final double lift;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    return Slip(
      paper: Paper.lilac,
      lift: lift,
      bottom: SlipEdge.cut,
      top: SlipEdge.cut,
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 22),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(event.title, style: T.title),
        Text('Hosted by ${event.host}', style: T.small.tint(Hues.slipInkSoft)),
        const SizedBox(height: 14),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SlipField('When', Fmt.dayTime(event.start, now)),
              const SizedBox(height: 8),
              SlipField('Where', event.place),
              const SizedBox(height: 8),
              SlipField('Admit', person.name),
            ]),
          ),
          const SizedBox(width: 18),
          // Torn at the door, the code is gone.
          if (event.inside.contains(person.id)) const SizedBox.square(dimension: 104, child: Center(child: RubberStamp('INSIDE', size: 21))) else CodeSquare('GU-EV-${event.id}-${person.id}', size: 104),
        ]),
      ]),
    );
  }
}

/// The white hall ticket, with the photograph and every paper on it.
/// A course in which too many classes were missed has a lock instead of a seat.
class HallTicketSlip extends StatelessWidget {
  const HallTicketSlip(this.exams, this.person, {super.key, this.lift = 1});
  final List<Exam> exams;
  final Person person;
  final double lift;

  @override
  Widget build(BuildContext context) {
    final courses = context.campus.timetable;
    final marks = context.campus.attendance;
    return Slip(
      paper: Paper.white,
      lift: lift,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SlipHead(title: 'Hall ticket', number: person.cardNo, issuer: '${University.name}, mid-semester'),
        const SizedBox(height: 14),
        Row(children: [
          FaceAvatar.of(person, size: 72, radius: 6),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(person.name, style: T.lead.weight(720)),
              Text(person.title, style: T.small.tint(Hues.slipInkSoft)),
              Text('Section ${person.section}, roll ${person.roll}', style: T.small.tint(Hues.slipInkSoft)),
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        for (final e in exams) ...[
          const DottedRule(),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(children: [
              SizedBox(
                width: 52,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${e.start.day}', style: T.figure.size(24)),
                  Text(Fmt.month(e.start), style: T.tiny.tint(Hues.slipInkSoft)),
                ]),
              ),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(courses.course(e.code).name, style: T.body.weight(620)),
                  Text(
                    marks.maySit(person.id, e.code) ? '${Fmt.time(e.start)}, ${e.hall}' : 'Came to ${Fmt.percent(marks.tally(person.id, e.code).rate)}, it takes ${Fmt.percent(University.attendanceBar)}',
                    style: T.small.tint(Hues.slipInkSoft),
                  ),
                ]),
              ),
              Swap(
                alignment: Alignment.centerRight,
                child: marks.maySit(person.id, e.code)
                    ? Text(e.seat, key: const ValueKey('seat'), style: T.figure.tint(Hues.stampRed))
                    : const Icon(Icons.lock_rounded, key: ValueKey('lock'), size: 24, color: Hues.slipInkSoft, semanticLabel: 'Not yet'),
              ),
            ]),
          ),
        ],
        const DottedRule(),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: BarStrip(person.cardNo, height: 40)),
          const SizedBox(width: 18),
          Column(children: [
            Signature(context.campus.people.persona(Role.admin).name, size: const Size(100, 34)),
            Text('Controller of exams', style: T.tiny.tint(Hues.slipInkSoft)),
          ]),
        ]),
      ]),
    );
  }
}

/// A small slip with one thing on it, for piles and lists where a whole form
/// would be too much: `Token 14`, `Hold for you until 5 pm`.
class SlipNote extends StatelessWidget {
  const SlipNote({super.key, required this.paper, required this.title, required this.line, this.icon, this.figure, this.urgent = false, this.lift = 1});
  final Paper paper;
  final String title;
  final String line;
  final IconData? icon;

  /// A number worth seeing from across the room, on the right.
  final String? figure;

  /// Writes the line in red.
  final bool urgent;
  final double lift;

  @override
  Widget build(BuildContext context) => Slip(
        paper: paper,
        lift: lift,
        padding: _small,
        child: Row(children: [
          if (icon != null) ...[Icon(icon, size: 24, color: Hues.slipInk), const SizedBox(width: 13)],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.lead.weight(700)),
              const SizedBox(height: 1),
              Text(line, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.small.weight(560).tint(urgent ? Hues.stampRed : Hues.slipInkSoft)),
            ]),
          ),
          if (figure != null) ...[const SizedBox(width: 12), Text(figure!, style: T.figure.size(28))],
        ]),
      );
}
