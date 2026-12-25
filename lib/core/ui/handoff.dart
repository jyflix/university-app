import 'package:material_ui/material_ui.dart';

import '../blossom/blossom.dart';
import '../campus/link.dart';
import '../campus/people.dart';
import '../design/role_look.dart';
import '../design/theme.dart';
import '../design/type.dart';
import '../face/face_avatar.dart';
import '../motion/press.dart';
import 'even_text.dart';
import 'links.dart';

/// Says whose turn it is, and lets you go and be them. This is how one person
/// can walk a slip across the whole campus on a single phone.
class Handoff extends StatelessWidget {
  const Handoff({super.key, required this.to, required this.doing, required this.link});

  /// Role that has to act next.
  final Role to;

  /// `to sign`, `to stamp it`, `to cook it`.
  final String doing;

  /// What to open there.
  final AppLink link;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final person = context.campus.people.persona(to);
    final look = RoleLook.of(to);
    return Press(
      onTap: () => context.switchTo(to, open: link),
      give: .98,
      hint: 'Switches to ${to.label}',
      child: DecoratedBox(
        decoration: ShapeDecoration(color: h.well, shape: Corners.soft(20)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 11, 14, 11),
          child: Row(children: [
            FaceAvatar.of(person, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                EvenText('Waiting for ${person.styled.replaceAll(' ', '\u00A0')} $doing', style: T.small.weight(560).tint(h.ink)),
                const SizedBox(height: 2),
                Text('Open as ${to.label.toLowerCase()}', style: T.label.tint(h.bloomText)),
              ]),
            ),
            const SizedBox(width: 10),
            Blossom(look.flower, size: 34, sway: true),
          ]),
        ),
      ),
    );
  }
}
