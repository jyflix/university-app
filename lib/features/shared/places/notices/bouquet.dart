import '../../../../core/core.dart';

/// What a group of people of one role is called.
String groupOf(Role r) => switch (r) {
  Role.student => 'Students',
  Role.teacher => 'Teachers',
  Role.guardian => 'Guardians',
  Role.warden => 'Wardens',
  Role.librarian => 'Librarians',
  Role.admin => 'Registrar',
  Role.health => 'Health',
  _ => r.label,
};

/// All roles as flowers. The chosen ones are open, the others are buds.
class Bouquet extends StatelessWidget {
  const Bouquet({super.key, required this.picked, required this.onPick});

  /// Null while nothing is picked, empty for everyone.
  final Set<Role>? picked;
  final ValueChanged<Set<Role>?> onPick;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final roles = picked ?? const <Role>{}, everyone = picked?.isEmpty ?? false;
    bool on(Role r) => everyone || roles.contains(r);
    void turn(Role r) {
      final next = roles.contains(r) ? roles.difference({r}) : {...roles, r};
      onPick(next.isEmpty ? null : next);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: ChoicePill(
            'Everyone',
            on: everyone,
            onTap: () => onPick(everyone ? null : const {}),
            icon: Icons.groups_rounded,
          ),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, box) {
            final across = MediaQuery.textScalerOf(context).scale(1) > 1.15 ? 3 : 4;
            return Wrap(
              children: [
                for (final r in Role.values)
                  if (r != Role.admin)
                    SizedBox(
                      width: box.maxWidth / across,
                      child: Press(
                        selected: on(r),
                        label: r.label,
                        onTap: () {
                          Buzz.tick(context);
                          turn(r);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Column(
                            children: [
                              TweenAnimationBuilder<double>(
                                tween: Tween(end: on(r) ? 1 : .3),
                                duration: context.motion(Moves.settle),
                                curve: Moves.spring,
                                builder: (context, open, _) => DecoratedBox(
                                  // On a leaf, so that the white ones show on white paper too.
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: h.dark
                                        ? const Color(0xFF23614C)
                                        : const Color(0xFF3F9A5B),
                                    border: Border.all(
                                      color: on(r) ? h.bloomText : h.ground,
                                      width: 3,
                                    ),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.all(9),
                                    child: Blossom(
                                      RoleLook.of(r).flower,
                                      size: 40,
                                      open: open.clamp(0, 1),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                groupOf(r),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: T.tiny
                                    .weight(on(r) ? 720 : 520)
                                    .tint(on(r) ? h.ink : h.inkSoft),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
              ],
            );
          },
        ),
      ],
    );
  }
}
