import '../../../../core/core.dart';

/// The field at the bottom of a conversation. Above it are [replies] to send
/// with one tap. [onSend] also gets the place on screen the words came from.
class Composer extends StatefulWidget {
  const Composer({super.key, required this.replies, required this.hint, required this.onSend});
  final List<String> replies;
  final String hint;
  final void Function(String text, Rect from) onSend;

  @override
  State<Composer> createState() => _ComposerState();
}

class _ComposerState extends State<Composer> {
  final _text = TextEditingController();
  final _field = GlobalKey();

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  static Rect _place(BuildContext context) {
    final box = context.findRenderObject()! as RenderBox;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  void _send() {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    Buzz.tap(context);
    final from = _place(_field.currentContext!);
    _text.clear();
    widget.onSend(text, from);
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final media = MediaQuery.of(context);
    final ready = _text.text.trim().isNotEmpty;
    return ColoredBox(
      color: h.ground,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: media.viewInsets.bottom > 0 ? 8 : media.padding.bottom.clamp(10, 40),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Fold(
              open: !ready,
              alignment: Alignment.bottomCenter,
              child: SizedBox(
                width: double.infinity,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 2),
                  child: Row(
                    children: [
                      for (final (i, r) in widget.replies.indexed)
                        Padding(
                          key: ValueKey(r),
                          padding: EdgeInsets.only(left: i == 0 ? 0 : 8),
                          child: Appear(
                            index: i,
                            from: const Offset(26, 0),
                            child: Builder(
                              builder: (chip) => Press(
                                onTap: () {
                                  Buzz.tap(context);
                                  widget.onSend(r, _place(chip));
                                },
                                give: .94,
                                child: Container(
                                  constraints: const BoxConstraints(minHeight: 44),
                                  alignment: Alignment.center,
                                  padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
                                  decoration: ShapeDecoration(
                                    shape: Corners.soft(
                                      18,
                                      BorderSide(
                                        color: h.bloomText.withValues(alpha: .5),
                                        width: 1.4,
                                      ),
                                    ),
                                  ),
                                  child: Text(r, style: T.label.tint(h.bloomText)),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      key: _field,
                      controller: _text,
                      minLines: 1,
                      maxLines: 5,
                      textCapitalization: TextCapitalization.sentences,
                      style: T.body.size(16).weight(480).tint(h.ink),
                      decoration: InputDecoration(
                        hintText: widget.hint,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                      ),
                    ),
                  ),
                  const SizedBox(width: 9),
                  AnimatedRotation(
                    turns: ready ? 0 : -.08,
                    duration: context.motion(Moves.brisk),
                    curve: Moves.bouncy,
                    child: RoundButton(
                      Icons.send_rounded,
                      label: 'Send',
                      size: 50,
                      onTap: ready ? _send : null,
                      fill: ready ? h.bloom : h.well,
                      ink: h.onBloom,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
