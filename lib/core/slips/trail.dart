import 'package:material_ui/material_ui.dart';

import '../blossom/blossom.dart';
import '../campus/people.dart';
import '../design/role_look.dart';
import '../design/theme.dart';
import '../design/type.dart';
import '../face/face_avatar.dart';
import '../motion/motion.dart';
import '../ui/rows.dart';

/// One thing that happened to a request, or will.
class TrailStep {
  const TrailStep(
    this.title, {
    required this.sub,
    required this.done,
    this.who,
    this.icon,
    this.stopped = false,
  });
  final String title;
  final String sub;
  final bool done;

  /// Whoever does it. Without a person, [icon] stands in.
  final Person? who;
  final IconData? icon;

  /// Whether the request ended here without success, for example because it was
  /// declined.
  final bool stopped;
}

/// The life of a request, top to bottom: who did what, and what comes next.
/// `Hands` shows the same in one row of faces, for a slip that passes from one
/// person to the next.
class Trail extends StatelessWidget {
  const Trail(this.steps, {super.key});
  final List<TrailStep> steps;

  @override
  Widget build(BuildContext context) {
    final stopped = steps.any((s) => s.stopped);
    final at = stopped ? -1 : steps.indexWhere((s) => !s.done);
    return Column(
      children: [
        for (final (i, s) in steps.indexed)
          _Step(
            s,
            now: i == at,
            last: i == steps.length - 1,
            reached: i + 1 < steps.length && steps[i + 1].done,
          ),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step(this.step, {required this.now, required this.last, required this.reached});
  final TrailStep step;
  final bool now;
  final bool last;
  final bool reached;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final faint = !step.done && !now;
    final who = step.who;
    return Semantics(
      container: true,
      label: '${step.title}. ${step.sub}${now ? '. Now' : ''}',
      child: ExcludeSemantics(
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 44,
                child: Column(
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        AnimatedOpacity(
                          duration: context.motion(Moves.brisk),
                          opacity: faint ? .45 : 1,
                          child: who != null
                              ? FaceAvatar.of(who, size: 40)
                              : GlyphDisc(
                                  step.icon ?? Icons.circle,
                                  size: 40,
                                  fill: step.stopped ? h.badWash : h.well,
                                  ink: step.stopped ? h.bad : h.ink,
                                ),
                        ),
                        if (now && who != null)
                          Positioned(
                            right: -7,
                            bottom: -6,
                            child: Blossom(
                              RoleLook.of(who.role).flower,
                              size: 24,
                              bloomIn: true,
                              sway: true,
                            ),
                          ),
                      ],
                    ),
                    if (!last)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: AnimatedContainer(
                            duration: context.motion(const Duration(milliseconds: 700)),
                            width: 3,
                            decoration: BoxDecoration(
                              color: reached ? h.bloom : h.line,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(top: 2, bottom: last ? 0 : 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(step.title, style: T.lead.tint(faint ? h.inkSoft : h.ink)),
                      const SizedBox(height: 1),
                      Text(step.sub, style: T.small.tint(step.stopped ? h.bad : h.inkSoft)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
