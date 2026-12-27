import 'dart:math' as math;

import '../../../core/core.dart';
import 'desk_job.dart';
import 'desk_plan.dart';
import 'hall_case.dart';

/// Makes the things on the desk and the gaps on the shelf known to screen
/// readers. It shows nothing, and touches go through to the picture.
class DeskSpots extends StatelessWidget {
  const DeskSpots(
    this.plan,
    this.shelf,
    this.job, {
    super.key,
    required this.onAct,
    this.onBell,
    this.onGap,
  });
  final DeskPlan plan;
  final HallCase shelf;
  final DeskJob? job;

  /// Stamps the slip, or pushes the book through.
  final VoidCallback onAct;
  final VoidCallback? onBell;
  final ValueChanged<Loan>? onGap;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      if (job case LendJob(:final ready))
        _spot(
          Rect.fromLTWH(plan.pad.dx - 46, plan.pad.dy - 98, 92, 104),
          'Date stamp',
          ready ? onAct : null,
          hint: 'Stamps the slip',
        ),
      if (job case BackJob(:final book?))
        _spot(
          Rect.fromCenter(center: plan.book, width: 70, height: 70),
          book.title,
          onAct,
          hint: 'Pushes it through the returns slit',
        ),
      if (onBell case final ring?)
        _spot(
          Rect.fromCenter(
            center: plan.bell,
            width: math.max(44, 46 / plan.u),
            height: math.max(44, 46 / plan.u),
          ),
          'Bell',
          ring,
          hint: 'Calls the next reader',
        ),
      if (onGap case final open?)
        for (final s in shelf.slots)
          if (s.loan case final loan?)
            _spot(
              s.box,
              '${s.book.title}, ${s.late ? '${Fmt.plural(s.days, 'day')} late' : 'out'}',
              () => open(loan),
            ),
    ],
  );

  Widget _spot(Rect unit, String label, VoidCallback? onTap, {String? hint}) => Positioned.fromRect(
    rect: plan.pxRect(unit),
    child: Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      hint: hint,
      onTap: onTap,
      child: const SizedBox.expand(),
    ),
  );
}
