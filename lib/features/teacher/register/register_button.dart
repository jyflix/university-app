import 'dart:async';

import '../../../core/core.dart';
import '../today/lesson.dart';

/// The one button a register needs. While people are missing from it, it adds
/// them all. Then it closes the register, and last it leaves the page.
class RegisterButton extends StatefulWidget {
  const RegisterButton(this.lesson, {super.key, this.onClosed, this.onDone});
  final Lesson lesson;

  /// Called right after the register was closed.
  final VoidCallback? onClosed;

  /// Leaves the page. Without it there is no button for that.
  final VoidCallback? onDone;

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

  void _once(VoidCallback act) {
    if (_turning?.isActive ?? false) return;
    _turning = Timer(const Duration(milliseconds: 350), () {});
    act();
  }

  void _rest() {
    Buzz.tap(context);
    context.campus.attendance.markRest(widget.lesson.session!, Mark.present);
  }

  void _close() {
    Buzz.thud(context);
    context.campus.attendance.submit(widget.lesson.session!);
    widget.onClosed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.lesson;
    if (l.stage == LessonStage.taken && widget.onDone != null) {
      return CampusButton('Done', icon: Icons.check_rounded, onTap: () => _once(widget.onDone!));
    }
    if (l.left > 0) {
      return CampusButton(
        l.marked == 0 ? 'Everyone is here' : 'Everyone else is here',
        icon: Icons.done_all_rounded,
        onTap: () => _once(_rest),
      );
    }
    return CampusButton('Close the register', icon: Icons.lock_rounded, onTap: () => _once(_close));
  }
}

/// Where the register stands, in a sentence.
String registerLine(Lesson l, {bool asList = false}) {
  final late = l.count(Mark.late), absent = l.count(Mark.absent), excused = l.count(Mark.excused);
  final odd = [
    if (late > 0) '$late late',
    if (absent > 0) '$absent absent',
    if (excused > 0) '$excused excused',
  ];
  if (l.untouched) {
    final ill = Fmt.list([
      for (final p in l.people)
        if (l.register!.marks[p.id] == Mark.excused) p.first,
    ]);
    final note = excused == 0 ? '' : ' $ill ${excused == 1 ? 'has' : 'have'} a doctor’s note.';
    return '${asList ? '${l.left} to go.' : 'Sweep the benches. Everyone you pass is here.'}$note';
  }
  if (l.left > 0) {
    return odd.isEmpty
        ? '${l.left} to go.${asList ? '' : ' Tap a face for late, absent or excused.'}'
        : '${odd.join(', ')}. ${l.left} to go.';
  }
  if (odd.isEmpty) return 'Everyone is here. It happens.';
  return '${odd.join(', ')}. ${absent > 0 ? 'Guardians hear about it when you close.' : 'Close it when you are ready.'}';
}
