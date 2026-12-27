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
  Widget build(BuildContext context) => OpenAs(
    to,
    line:
        'Waiting for ${context.campus.people.persona(to).styled.replaceAll(' ', '\u00A0')} $doing',
    link: link,
  );
}

/// Leads to the same thing as somebody else sees it. Their face goes to the
/// middle of the screen, and their flower fills it.
class OpenAs extends StatefulWidget {
  const OpenAs(this.role, {super.key, required this.line, required this.link});
  final Role role;

  /// Why anybody would want to.
  final String line;
  final AppLink link;

  @override
  State<OpenAs> createState() => _OpenAsState();
}

class _OpenAsState extends State<OpenAs> {
  final _flower = GlobalKey(), _face = GlobalKey();

  /// The face is on its way.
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
