import 'dart:async';

import '../../../core/core.dart';
import '../today/lesson.dart';

/// The one button a register needs. While people are missing from it, it adds
/// them all. After that it closes the register.
class RegisterButton extends StatefulWidget {
  const RegisterButton(this.lesson, {super.key});
  final Lesson lesson;

  @override
  State<RegisterButton> createState() => _RegisterButtonState();
}

class _RegisterButtonState extends State<RegisterButton> {
  /// Runs just after the button changed its meaning. A second tap that quick
  /// was meant for the old one.
  Timer? _turning;

  @override
  void dispose() {
    _turning?.cancel();
    super.dispose();
  }

  void _rest() {
    Buzz.tap(context);
    _turning = Timer(const Duration(milliseconds: 350), () {});
    context.campus.attendance.markRest(widget.lesson.session!, Mark.present);
  }

  void _close() {
    if (_turning?.isActive ?? false) return;
    Buzz.thud(context);
    context.campus.attendance.submit(widget.lesson.session!);
  }

  @override
  Widget build(BuildContext context) {
    final left = widget.lesson.left;
    return left > 0
        ? CampusButton(widget.lesson.marked == 0 ? 'Everyone is here' : 'Everyone else is here', icon: Icons.done_all_rounded, onTap: _rest)
        : CampusButton('Close the register', icon: Icons.lock_rounded, onTap: _close);
  }
}

/// Where the register stands, in a sentence.
String registerLine(Lesson l, {bool asList = false}) {
  final late = l.count(Mark.late), absent = l.count(Mark.absent), excused = l.count(Mark.excused);
  final odd = [if (late > 0) '$late late', if (absent > 0) '$absent absent', if (excused > 0) '$excused excused'];
  if (l.marked == 0) return asList ? '${l.total} to go.' : 'Sweep a finger along the benches. Everyone you pass is here.';
  if (l.left > 0) return '${odd.isEmpty ? '' : '${odd.join(', ')}. '}${l.left} to go.${asList ? '' : ' Tap a face for late, absent or excused.'}';
  if (odd.isEmpty) return 'Everyone is here. It happens.';
  return '${odd.join(', ')}. ${absent > 0 ? 'Guardians hear about it when you close.' : 'Close it when you are ready.'}';
}
