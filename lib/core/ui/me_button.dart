import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../campus/link.dart';
import '../design/hues.dart';
import '../design/theme.dart';
import '../design/type.dart';
import '../face/face_avatar.dart';
import '../motion/motion.dart';
import '../motion/press.dart';
import 'links.dart';

/// Your face, in the upper left corner of every tab. It opens your card, and
/// the card is where you become somebody else.
class MeButton extends StatelessWidget {
  const MeButton({super.key});

  static void _open(BuildContext context) {
    context.session.meet();
    context.openLink(const AppLink(LinkKind.card));
  }

  @override
  Widget build(BuildContext context) => Press(
        onTap: () => _open(context),
        give: .9,
        label: '${context.me.styled}, your campus card',
        child: FaceAvatar.of(context.me, size: 44),
      );
}

/// Says once, beside the face on the very first home, what a tap on it is for.
class MeHint extends StatefulWidget {
  const MeHint({super.key, required this.fill});
  final Color fill;

  @override
  State<MeHint> createState() => _MeHintState();
}

class _MeHintState extends State<MeHint> {
  static const _wait = Duration(milliseconds: 2600), _stay = Duration(seconds: 8);
  Timer? _next;
  bool _on = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_next == null && !context.session.met) _next = Timer(_wait, _say);
  }

  void _say() {
    if (context.session.met) return;
    // Not yet, when another page or tab lies over the face.
    if (!TickerMode.valuesOf(context).enabled || !(ModalRoute.of(context)?.isCurrent ?? true)) {
      _next = Timer(_wait, _say);
      return;
    }
    setState(() => _on = true);
    context.session.meet();
    _next = Timer(_stay, () => setState(() => _on = false));
  }

  @override
  void dispose() {
    _next?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(end: _on ? 1 : 0),
        duration: context.motion(Moves.settle),
        curve: Moves.calm,
        child: Press(
          onTap: () => MeButton._open(context),
          child: DecoratedBox(
            decoration: ShapeDecoration(color: widget.fill, shape: const StadiumBorder()),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
              child: Text('Tap to be someone else', maxLines: 1, style: T.label.tint(Hues.on(widget.fill))),
            ),
          ),
        ),
        // It unrolls out of the face and goes back the same way.
        builder: (context, t, pill) => t <= 0
            ? const SizedBox.shrink()
            : FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: ClipPath(
                  clipper: const ShapeBorderClipper(shape: StadiumBorder()),
                  child: Align(alignment: Alignment.centerLeft, widthFactor: t.clamp(0, 1), child: Opacity(opacity: (t * 1.6 - .4).clamp(0, 1), child: pill)),
                ),
              ),
      );
}
