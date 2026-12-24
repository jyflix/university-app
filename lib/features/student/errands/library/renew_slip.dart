import 'package:flutter/scheduler.dart';

import '../../../../core/core.dart';

/// A [LoanSlip] whose new date is stamped when [RenewSlipState.renew] is
/// called: the stamp comes down, and the loan changes the moment it hits.
class RenewSlip extends StatefulWidget {
  const RenewSlip(this.loan, {super.key});
  final Loan loan;

  @override
  State<RenewSlip> createState() => RenewSlipState();
}

class RenewSlipState extends State<RenewSlip> {
  final _slip = GlobalKey();

  /// The slip as it will be, laid out unseen to learn where the date goes.
  Loan? _next;
  Rect? _spot;
  bool _down = false;

  bool get busy => _next != null;

  void renew() {
    final l = widget.loan;
    if (busy) return;
    if (context.calm) {
      context.campus.library.renew(l.id);
      return;
    }
    setState(() => _next = Loan(id: l.id, bookId: l.bookId, personId: l.personId, issuedAt: l.issuedAt, dueAt: l.dueAt.add(const Duration(days: LibraryStore.loanDays)), renewals: l.renewals + 1));
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final sheet = _slip.currentContext!.findRenderObject()! as RenderBox;
      RenderBox? stamp;
      void look(Element e) {
        if (e.widget is Stamped) stamp = e.renderObject as RenderBox?;
        e.visitChildren(look);
      }

      (_slip.currentContext! as Element).visitChildren(look);
      setState(() => _spot = stamp!.localToGlobal(Offset.zero, ancestor: sheet) & stamp!.size);
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _down = true);
      });
    });
  }

  void _hit() {
    context.campus.library.renew(widget.loan.id);
    // The real slip carries the new date now.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => (_next = null, _spot = null, _down = false));
    });
  }

  @override
  Widget build(BuildContext context) {
    final next = _next, spot = _spot;
    return Stack(clipBehavior: Clip.none, children: [
      LoanSlip(widget.loan),
      if (next != null) Positioned.fill(child: Visibility.maintain(visible: false, child: OverflowBox(alignment: Alignment.topCenter, maxHeight: double.infinity, child: KeyedSubtree(key: _slip, child: LoanSlip(next))))),
      if (next != null && spot != null)
        Positioned.fromRect(
          rect: spot,
          child: Stamped(
            down: _down,
            at: Alignment.centerLeft,
            stamp: RubberStamp(Fmt.dayMonth(next.dueAt).toUpperCase(), size: 20, angle: -.05),
            onHit: _hit,
            child: const SizedBox.expand(),
          ),
        ),
    ]);
  }
}
