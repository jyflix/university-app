import '../../../core/core.dart';
import '../leave/leave_desk_page.dart';
import '../papers/seal_page.dart';
import '../pulse/parts.dart';

/// Opens a decision out of the slip somebody touched.
Future<void> openDecision(BuildContext sheet, Decision d) {
  final navigator = Navigator.of(sheet);
  final slip = sheet.findRenderObject()! as RenderBox;
  return navigator.push<void>(_DecisionRoute(
    builder: (_) => d.link.kind == LinkKind.leave ? LeaveDeskPage(d.link.id!) : SealPage(d.link.id!),
    paper: d.paper,
    from: slip.localToGlobal(Offset.zero, ancestor: navigator.context.findRenderObject()) & slip.size,
    // A decided slip has left the works and the tray.
    decided: () => !sheet.mounted,
  ));
}

/// Goes back to the slip it came from. Once that is decided there is nothing
/// to go back to: the sheet slides off the desk.
class _DecisionRoute extends PaperRoute<void> {
  _DecisionRoute({required super.builder, required super.paper, required super.from, required this.decided});
  final bool Function() decided;

  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) {
    if (animation.status != AnimationStatus.reverse || popGestureInProgress || context.calm || !decided()) {
      return super.buildTransitions(context, animation, secondaryAnimation, child);
    }
    final t = Curves.easeInCubic.transform(1 - animation.value);
    return Transform.translate(
      offset: Offset(0, MediaQuery.sizeOf(context).height * 1.08 * t),
      child: Transform.rotate(
        angle: -.07 * t,
        alignment: Alignment.bottomLeft,
        child: DecoratedBox(
          decoration: const BoxDecoration(boxShadow: [BoxShadow(color: Color(0x40150A1E), blurRadius: 30)]),
          child: child,
        ),
      ),
    );
  }
}
