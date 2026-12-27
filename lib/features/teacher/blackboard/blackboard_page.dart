import 'dart:math' as math;

import '../../../core/core.dart';
import '../../shared/blackboard/board_view.dart';
import '../../shared/blackboard/drawing.dart';
import 'ledge.dart';
import 'slate.dart';

/// The blackboard of one class. The teacher draws on it with a finger and
/// keeps it: the board in the room is wiped, the drawing stays with the class.
class BlackboardPage extends StatefulWidget {
  const BlackboardPage(this.sessionId, {super.key});
  final String sessionId;

  @override
  State<BlackboardPage> createState() => _BlackboardPageState();
}

class _BlackboardPageState extends State<BlackboardPage> with SingleTickerProviderStateMixin {
  late final Blackboard? _was = context.campus.blackboards.forSession(widget.sessionId);
  late final _slate = Slate(_was?.marks ?? const []);
  late final _heading = TextEditingController(text: _was?.title);
  final _focus = FocusNode();
  late final _wipe = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000));
  Blackboard? _kept;

  static const _inset = Gap.page - 12;

  @override
  void dispose() {
    _slate.dispose();
    _heading.dispose();
    _focus.dispose();
    _wipe.dispose();
    super.dispose();
  }

  bool get _changed =>
      _kept == null &&
      (_slate.canUndo && !_slate.empty || _heading.text.trim() != (_was?.title ?? ''));

  void _keep(ClassSession s) {
    _focus.unfocus();
    Buzz.thud(context);
    final b = context.campus.blackboards.keep(
      s,
      title: _heading.text.trim(),
      marks: _slate.marks,
      byId: context.me.id,
    );
    setState(() => _kept = b);
  }

  Future<void> _writeWord() async {
    _focus.unfocus();
    final word = await showCampusSheet<String>(
      context,
      title: 'Write a word',
      lead: 'It goes up in ${_slate.chalk.name} chalk. Then drag it where it belongs.',
      builder: (_) => const _WordForm(),
    );
    if (word == null || !mounted) return;
    Buzz.tap(context);
    _slate.write(word);
  }

  void _wipeAll() {
    Buzz.tap(context);
    if (context.calm) return _slate.wipeAll();
    _wipe.forward(from: 0).whenCompleteOrCancel(() {
      if (!mounted || !_wipe.isCompleted) return;
      _slate.wipeAll();
      _wipe.value = 0;
    });
  }

  Future<void> _leave(bool gone, Object? _) async {
    if (gone) return;
    final yes = await confirm(
      context,
      title: 'Leave without keeping it?',
      line: 'What you drew is gone then.',
      yes: 'Leave it',
      no: 'Go on drawing',
    );
    if (yes && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<TimetableStore>().sessionById(widget.sessionId);
    if (s == null) {
      return const GonePage(
        title: 'Blackboard',
        line: 'This class is not in the timetable any more.',
        action: 'See the class that is on',
        link: AppLink(LinkKind.register),
      );
    }
    final now = context.watchNow();
    final section = s.slot.section, all = context.campus.people.section(section).length;
    return ListenableBuilder(
      listenable: Listenable.merge([_slate, _heading]),
      builder: (context, _) {
        final kept = _kept;
        final named = _heading.text.trim().isNotEmpty;
        return PopScope(
          canPop: !_changed,
          onPopInvokedWithResult: _leave,
          child: CampusPage(
            title: 'Blackboard',
            // The board takes a little more room than text does.
            gutter: 12,
            actions: [
              if (kept == null)
                RoundButton(
                  Icons.undo_rounded,
                  label: 'One step back',
                  onTap: _slate.canUndo ? _slate.undo : null,
                ),
            ],
            footer: Padding(
              padding: const EdgeInsets.symmetric(horizontal: _inset),
              child: kept != null || _was != null && !_changed
                  ? CampusButton('Done', onTap: () => Navigator.of(context).pop())
                  : CampusButton(
                      _slate.empty
                          ? 'Draw something first'
                          : (named ? 'Keep it for $section' : 'Give it a heading'),
                      icon: named && !_slate.empty ? Icons.done_all_rounded : null,
                      onTap: _slate.empty ? null : (named ? () => _keep(s) : _focus.requestFocus),
                    ),
            ),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(_inset, 0, _inset, 14),
                child: Text(
                  '${s.course.name}, $section, ${Fmt.dayTimeIn(s.start, now)}',
                  style: T.body.size(16).tint(context.hues.inkSoft),
                ),
              ),
              kept == null ? _board(context) : BoardView(kept, wiped: true),
              Padding(
                padding: const EdgeInsets.fromLTRB(_inset, 14, _inset, 0),
                child: Resize(child: kept == null ? _hands(context, section) : _After(s, all: all)),
              ),
            ],
          ),
        );
      },
    );
  }

  /// The board takes every finger that lands on it, so the page cannot be
  /// scrolled there. It is never so high that its ledge is out of sight.
  Widget _board(BuildContext context) {
    final media = MediaQuery.of(context);
    final text = media.textScaler.scale(16) / 16;
    final room = media.size.height - media.padding.vertical - 218 - 128 * text;
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: math.max(220, room * Blackboard.wide / Blackboard.high),
        ),
        child: AnimatedBuilder(
          animation: _wipe,
          builder: (context, _) => BoardFrame(
            look: BoardLook.of(context),
            heading: _Heading(_heading, _focus),
            corner: _heading.text.isEmpty
                ? Icon(
                    Icons.edit_rounded,
                    size: 19,
                    color: ChalkColor.white.ink.withValues(alpha: .7),
                  )
                : null,
            over: _wipe.isAnimating
                ? CustomPaint(painter: DusterPainter(_wipe.value, rows: 3, scale: 1.7))
                : null,
            ledge: ToolLedge(_slate),
            child: ClipPath(
              clipper: _wipe.isAnimating ? NotWiped(_wipe.value, rows: 3) : null,
              child: SlateSurface(_slate),
            ),
          ),
        ),
      ),
    );
  }

  Widget _hands(BuildContext context, String section) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(
            child: CampusButton(
              'Write a word',
              icon: Icons.text_fields_rounded,
              small: true,
              tone: Tone.quiet,
              onTap: _writeWord,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: CampusButton(
              'Wipe it all',
              small: true,
              tone: Tone.quiet,
              onTap: _slate.empty || _wipe.isAnimating ? null : _wipeAll,
            ),
          ),
        ],
      ),
      const SizedBox(height: 14),
      Text(
        _slate.duster
            ? 'Rub with a finger. Words go as a whole.'
            : 'Draw with a finger. Everyone in $section gets it, and whoever was away sees what they missed.',
        style: T.body.tint(context.hues.inkSoft),
      ),
    ],
  );
}

/// The first line of the board, written in chalk as it is typed.
class _Heading extends StatelessWidget {
  const _Heading(this.text, this.focus);
  final TextEditingController text;
  final FocusNode focus;

  @override
  Widget build(BuildContext context) {
    const none = OutlineInputBorder(borderSide: BorderSide.none);
    return Semantics(
      label: 'Heading',
      child: TextField(
        controller: text,
        focusNode: focus,
        maxLength: 44,
        maxLines: 1,
        style: BoardHeading.style,
        cursorColor: ChalkColor.yellow.ink,
        textCapitalization: TextCapitalization.sentences,
        textInputAction: TextInputAction.done,
        decoration: InputDecoration(
          isDense: true,
          filled: false,
          counterText: '',
          contentPadding: EdgeInsets.zero,
          border: none,
          enabledBorder: none,
          focusedBorder: none,
          hintText: 'What was it about?',
          hintStyle: BoardHeading.style.tint(ChalkColor.white.ink.withValues(alpha: .62)),
        ),
      ),
    );
  }
}

class _WordForm extends StatefulWidget {
  const _WordForm();

  @override
  State<_WordForm> createState() => _WordFormState();
}

class _WordFormState extends State<_WordForm> {
  final _word = TextEditingController();

  @override
  void dispose() {
    _word.dispose();
    super.dispose();
  }

  void _done([String? _]) {
    if (_word.text.trim().isNotEmpty) Navigator.pop(context, _word.text.trim());
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      CampusField(
        label: 'Word',
        controller: _word,
        hint: 'push',
        maxLength: 24,
        autofocus: true,
        capitals: TextCapitalization.none,
        onChanged: (_) => setState(() {}),
        onSubmitted: _done,
      ),
      const SizedBox(height: 8),
      CampusButton('Put it on the board', onTap: _word.text.trim().isEmpty ? null : _done),
    ],
  );
}

/// Shown once the board is kept: who can look at it now, and a way to see it as
/// the student does.
class _After extends StatelessWidget {
  const _After(this.s, {required this.all});
  final ClassSession s;
  final int all;

  @override
  Widget build(BuildContext context) {
    final people = context.campus.people;
    final section = people.section(s.slot.section);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            FaceStack(section, size: 34, max: 4, edge: context.hues.ground),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Wiped in ${s.room}, kept for all $all people in ${s.slot.section}.',
                style: T.lead,
              ),
            ),
          ],
        ),
        if (section.any((p) => p.id == Cast.student)) ...[
          const SizedBox(height: 16),
          Handoff(to: Role.student, doing: 'to look at it', link: AppLink(LinkKind.register, s.id)),
        ],
      ],
    );
  }
}
