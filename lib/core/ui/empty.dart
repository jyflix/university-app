import 'package:material_ui/material_ui.dart';

import '../blossom/blossom_painter.dart';
import '../campus/people.dart';
import '../design/role_look.dart';
import '../design/theme.dart';
import '../design/type.dart';
import '../motion/ambient.dart';
import 'buttons.dart';

/// Shown where a list has nothing in it: the role's flower, still in bud.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.title, required this.line, this.action, this.onAction, this.compact = false});

  /// What is true: `Nothing on the rail`.
  final String title;

  /// What will change it, or what to do.
  final String line;
  final String? action;
  final VoidCallback? onAction;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final look = RoleLook.of(context.session.role ?? Role.student);
    final time = Ambient.of(context);
    final h = context.hues;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: compact ? 18 : 44, horizontal: 8),
      child: Column(children: [
        ExcludeSemantics(
          child: AnimatedBuilder(
            animation: time,
            builder: (_, _) {
              // Breathes, never quite opening.
              final t = (time.value / 4.6) % 1;
              final breath = Curves.easeInOutSine.transform(t < .5 ? t * 2 : 2 - t * 2);
              return CustomPaint(
                size: Size.square(compact ? 54 : 84),
                painter: BlossomPainter(spec: look.flower, open: .3 + .14 * breath),
              );
            },
          ),
        ),
        SizedBox(height: compact ? 10 : 16),
        Text(title, textAlign: TextAlign.center, style: T.heading.tint(h.ink)),
        const SizedBox(height: 5),
        ConstrainedBox(constraints: const BoxConstraints(maxWidth: 300), child: Text(line, textAlign: TextAlign.center, style: T.body.tint(h.inkSoft))),
        if (action != null) ...[const SizedBox(height: 16), CampusButton(action!, onTap: onAction, tone: Tone.quiet, wide: false, small: true)],
      ]),
    );
  }
}
