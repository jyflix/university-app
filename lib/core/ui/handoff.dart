import 'package:material_ui/material_ui.dart';

import '../blossom/blossom.dart';
import '../campus/link.dart';
import '../campus/people.dart';
import '../design/role_look.dart';
import '../design/theme.dart';
import '../design/type.dart';
import '../face/face_avatar.dart';
import '../motion/motion.dart';
import '../motion/press.dart';
import 'even_text.dart';
import 'links.dart';

/// Says who has to act next, and switches to that role on a tap. This is how one
/// person can take a slip across the whole campus on a single phone.
class Handoff extends StatelessWidget {
  const Handoff({super.key, required this.to, required this.doing, required this.link});

  /// Role that has to act next.
  final Role to;

  /// What they have to do, as the end of the sentence `Waiting for ...`:
  /// `to sign`, `to stamp it`, `to cook it`.
  final String doing;

  /// What to open after the switch.
  final AppLink link;

  @override
  Widget build(BuildContext context) => OpenAs(
    to,
    line:
        'Waiting for ${context.campus.people.persona(to).styled.replaceAll(' ', '\u00A0')} $doing',
    link: link,
  );
}

/// Switches to [role] on a tap and opens [link] there, to show how that person
/// sees it. On the way their face goes to the middle of the screen, and their
/// flower grows until it fills it.
class OpenAs extends StatefulWidget {
  const OpenAs(this.role, {super.key, required this.line, required this.link});
  final Role role;

  /// The reason to switch, in one sentence.
  final String line;
  final AppLink link;

  @override
  State<OpenAs> createState() => _OpenAsState();
}

class _OpenAsState extends State<OpenAs> {
  final _flower = GlobalKey(), _face = GlobalKey();

  /// Whether the face has left the row for the middle of the screen.
  bool _gone = false;

  void _go() {
    final from = (flower: placeOnScreen(_flower), face: placeOnScreen(_face));
    setState(() => _gone = !context.calm);
    context.switchTo(widget.role, open: widget.link, from: from);
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues, role = widget.role;
    return Press(
      onTap: _go,
      give: .98,
      hint: 'Switches to ${role.label}',
      child: DecoratedBox(
        decoration: ShapeDecoration(color: h.well, shape: Corners.soft(20)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 11, 14, 11),
          child: Row(
            children: [
              SizedBox.square(
                key: _face,
                dimension: 40,
                child: _gone ? null : FaceAvatar.of(context.campus.people.persona(role), size: 40),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    EvenText(widget.line, style: T.small.weight(560).tint(h.ink)),
                    const SizedBox(height: 2),
                    Text('Open as ${role.label.toLowerCase()}', style: T.label.tint(h.bloomText)),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              SizedBox.square(
                key: _flower,
                dimension: 34,
                child: Blossom(RoleLook.of(role).flower, size: 34, sway: true),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
