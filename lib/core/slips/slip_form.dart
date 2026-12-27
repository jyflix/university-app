import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

import '../campus/people.dart';
import '../design/hues.dart';
import '../design/theme.dart';
import '../design/type.dart';
import '../face/face_avatar.dart';
import '../motion/appear.dart';
import '../motion/motion.dart';
import '../ui/buttons.dart';
import '../ui/even_text.dart';
import '../ui/page.dart';
import '../ui/page_scroll.dart';
import '../ui/sheet.dart';
import 'pad.dart';
import 'slip.dart';

/// One blank on a slip and the question that fills it.
class SlipStep {
  const SlipStep({
    required this.label,
    required this.question,
    required this.value,
    required this.ask,
    this.hint,
    this.auto = false,
    this.optional = false,
    this.half = false,
    this.onTurn,
  });

  /// Printed above the dotted line: `Where to`.
  final String label;

  /// Asked below the slip: `Where are you going?`
  final String question;

  /// A line under the question.
  final String? hint;

  /// What is written on the line now. Null while it is blank.
  final String? value;

  /// The control that answers it: chips, a day strip, a field.
  final WidgetBuilder ask;

  /// Whether the form moves on by itself once this is answered. For single
  /// choices.
  final bool auto;
  final bool optional;

  /// Shares its line on the slip with the next step.
  final bool half;

  /// Runs when it is this blank's turn and nothing is written on it yet. Use it
  /// to write down what the control already shows, such as a likely time.
  final VoidCallback? onTurn;
}

/// How every request on campus is made: you fill in the top slip of a pad, one
/// blank at a time, tear it off, and it flies to whoever acts next.
///
/// The page that uses this keeps the answers in its own state and rebuilds
/// [steps] when they change.
class SlipForm extends StatefulWidget {
  const SlipForm({
    super.key,
    required this.title,
    required this.paper,
    required this.form,
    required this.issuer,
    required this.steps,
    required this.send,
    required this.onSend,
    this.to,
    this.toDoes,
    this.ready,
    this.skipKnown = false,
  });

  /// Page title: `New outpass`.
  final String title;
  final Paper paper;

  /// Printed at the top of the slip: `Outpass`.
  final String form;
  final String issuer;
  final List<SlipStep> steps;

  /// The final button: `Tear off and send`.
  final String send;

  /// Runs after the slip has flown away. Do the real thing here, then replace
  /// or close the page.
  final void Function(BuildContext context) onSend;

  /// Who receives the slip, and what they do with it: `signs first`. Without
  /// [toDoes] the form says that they get it.
  final Person? to;
  final String? toDoes;

  /// Shown below the slip once every blank is filled: what happens next.
  final WidgetBuilder? ready;

  /// Whether the form opens at the first empty blank, past those that were
  /// filled in before.
  final bool skipKnown;

  @override
  State<SlipForm> createState() => _SlipFormState();
}

class _SlipFormState extends State<SlipForm> with SingleTickerProviderStateMixin {
  late final _tear = AnimationController(vsync: this, duration: const Duration(milliseconds: 1350));
  final _slip = GlobalKey();
  final _ask = GlobalKey();
  final _face = GlobalKey();
  final _scroll = PageScroll();
  Offset _goal = const Offset(0, -500);
  Timer? _next;
  bool _sent = false;

  /// The blank being filled. Equal to the number of steps when all are done.
  int _at = 0;

  @override
  void dispose() {
    _next?.cancel();
    _tear.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// The value of every blank when the form was opened.
  late final List<String?> _before;

  @override
  void initState() {
    super.initState();
    _before = [for (final s in widget.steps) s.value];
    if (widget.skipKnown) _at = _before.takeWhile((v) => v != null).length;
    // By then the page has finished opening out of its pad.
    _next = Timer(const Duration(milliseconds: 900), _reveal);
  }

  /// Scrolls to the question, which may lie below the edge of a small screen.
  void _reveal() {
    final box = _ask.currentContext;
    if (!mounted || box == null || !box.mounted) return;
    // A question that is taller than the window is shown from its top.
    final tall =
        _scroll.hasClients && (box.size?.height ?? 0) > _scroll.position.viewportDimension - 70;
    Scrollable.ensureVisible(
      box,
      alignment: tall ? .1 : 0,
      alignmentPolicy: tall
          ? ScrollPositionAlignmentPolicy.explicit
          : ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      duration: context.motion(const Duration(milliseconds: 380)),
      curve: Curves.easeOutCubic,
    );
  }

  bool _filled(SlipStep s) => s.value != null;

  /// Whether so much has been written that losing it would hurt: more than one
  /// answer, or a long one. A single short choice is quickly made again.
  bool get _precious {
    final written = [
      for (final (i, s) in widget.steps.indexed)
        if (s.value != null && s.value != _before.elementAtOrNull(i)) s.value!,
    ];
    return written.length > 1 || written.any((w) => w.length > 24);
  }

  /// Back was pressed. The form asks before it throws the slip away. A slip that
  /// is already flying cannot be called back, so it lands at once.
  Future<void> _leave() async {
    if (_sent) {
      _tear.value = 1;
      return;
    }
    final sure = await confirm(
      context,
      title: 'Leave this slip?',
      line: 'What you wrote on it is not kept.',
      yes: 'Throw it away',
      no: 'Keep writing',
    );
    if (sure && mounted) Navigator.of(context).pop();
  }

  bool get _ready => _at >= widget.steps.length;

  @override
  void didUpdateWidget(SlipForm old) {
    super.didUpdateWidget(old);
    if (_ready || _sent) return;
    final now = widget.steps[_at], was = old.steps[_at];
    if (now.auto && now.value != null && now.value != was.value) {
      _next?.cancel();
      _next = Timer(context.motion(const Duration(milliseconds: 420)), _advance);
    }
  }

  /// The blank to fill after this one, or the number of steps when none is left.
  int get _after {
    final n = widget.steps.length;
    for (var i = 1; i <= n; i++) {
      final k = (_at + i) % (n + 1);
      if (k < n && !_filled(widget.steps[k]) && !(widget.steps[k].optional && k < _at)) return k;
    }
    return n;
  }

  void _advance() {
    if (mounted) _go(_after);
  }

  /// `Next` was tapped, maybe before the likely answer was written down.
  void _done() {
    final step = widget.steps[_at];
    if (!_filled(step)) step.onTurn?.call();
    _advance();
  }

  void _go(int i) {
    if (_sent) return;
    _next?.cancel();
    FocusScope.of(context).unfocus();
    Buzz.tick(context);
    setState(() => _at = i);
    WidgetsBinding.instance.addPostFrameCallback((_) => _reveal());
    if (_ready || _filled(widget.steps[i]) || widget.steps[i].onTurn == null) return;
    _next = Timer(context.motion(const Duration(milliseconds: 380)), () {
      if (mounted && _at == i && !_filled(widget.steps[i])) widget.steps[i].onTurn!();
    });
  }

  Future<void> _send() async {
    if (_sent) return;
    FocusScope.of(context).unfocus();
    final from = _slip.currentContext?.findRenderObject() as RenderBox?,
        face = _face.currentContext?.findRenderObject() as RenderBox?;
    if (from != null && face != null) {
      _goal =
          face.localToGlobal(face.size.center(Offset.zero)) -
          from.localToGlobal(from.size.center(Offset.zero));
    }
    setState(() => _sent = true);
    Buzz.thud(context);
    if (!context.calm) {
      if (_scroll.hasClients && _scroll.offset > 0) {
        unawaited(
          _scroll.animateTo(0, duration: const Duration(milliseconds: 260), curve: Curves.easeOut),
        );
      }
      await _tear.forward().orCancel.catchError((_) {});
    }
    if (mounted) widget.onSend(context);
  }

  @override
  Widget build(BuildContext context) {
    final step = _ready ? null : widget.steps[_at];
    return PopScope(
      canPop: !_sent && !_precious,
      onPopInvokedWithResult: (left, _) => left ? null : _leave(),
      child: CampusPage(
        title: widget.title,
        controller: _scroll,
        footer: _ready
            ? CampusButton(widget.send, icon: Icons.send_rounded, busy: _sent, onTap: _send)
            : CampusButton(
                _after == widget.steps.length ? 'Done' : 'Next',
                onTap: _filled(step!) || step.optional || step.onTurn != null ? _done : null,
              ),
        children: [
          if (widget.to != null) _recipient(context, widget.to!),
          _pad(context),
          const SizedBox(height: 26),
          Swap(
            key: _ask,
            child: KeyedSubtree(
              key: ValueKey(_at),
              child: _ready
                  ? SizedBox(
                      width: double.infinity,
                      child:
                          widget.ready?.call(context) ??
                          Text(
                            'All filled in. Check it, then tear it off.',
                            style: T.body.size(16.5).tint(context.hues.inkSoft),
                          ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Semantics(
                          container: true,
                          header: true,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(step!.question, style: T.title.size(23)),
                              if (step.hint != null) ...[
                                const SizedBox(height: 5),
                                EvenText(step.hint!, style: T.body.tint(context.hues.inkSoft)),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        step.ask(context),
                        if (step.optional && !_filled(step)) ...[
                          const SizedBox(height: 10),
                          Semantics(
                            container: true,
                            child: Text(
                              'You can leave this blank.',
                              style: T.small.tint(context.hues.inkSoft),
                            ),
                          ),
                        ],
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _recipient(BuildContext context, Person to) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Row(
      children: [
        AnimatedBuilder(
          animation: _tear,
          builder: (_, child) {
            // The face of the receiver jumps a little when the slip lands.
            final t = ((_tear.value - .88) / .12).clamp(0.0, 1.0);
            return Transform.scale(scale: 1 + .22 * math.sin(math.pi * t), child: child);
          },
          child: FaceAvatar.of(to, key: _face, size: 38),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Text(
            '${to.styled} ${widget.toDoes ?? 'gets this'}',
            style: T.body.weight(540).tint(context.hues.inkSoft),
          ),
        ),
      ],
    ),
  );

  Widget _pad(BuildContext context) {
    final color = widget.paper.of(context);
    return AnimatedBuilder(
      animation: _tear,
      builder: (context, _) {
        final t = _tear.value;
        final rip = Curves.easeInOut.transform((t / .3).clamp(0, 1));
        final up = Curves.easeOut.transform(((t - .22) / .16).clamp(0, 1));
        final fly = Curves.easeInCubic.transform(((t - .4) / .56).clamp(0, 1));
        final binding = Positioned(
          key: const ValueKey('binding'),
          left: 0,
          right: 0,
          top: 0,
          child: Binding(widget.paper, height: 16),
        );
        return Stack(
          clipBehavior: Clip.none,
          children: [
            // The next blank sheet, and the ones under it.
            for (var i = 2; i >= 0; i--)
              Positioned.fill(
                top: 8,
                bottom: -4.0 * i,
                child: Transform.rotate(
                  angle: i == 0 ? 0 : (i.isOdd ? .006 : -.005),
                  alignment: Alignment.topCenter,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Color.lerp(color, const Color(0xFF2A1A3E), .03 + i * .04),
                      borderRadius: BorderRadius.circular(5),
                      boxShadow: i == 2
                          ? [
                              BoxShadow(
                                color: const Color(0xFF1C1030).withValues(alpha: .14),
                                blurRadius: 18,
                                offset: const Offset(0, 8),
                              ),
                            ]
                          : null,
                    ),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Opacity(
                opacity: t > 0 ? 1 : 0,
                child: IgnorePointer(child: _form(context, blank: true)),
              ),
            ),
            if (up > 0) binding,
            Padding(
              key: const ValueKey('top'),
              padding: const EdgeInsets.only(top: 14),
              child: Transform.translate(
                offset: Offset(
                  _goal.dx * fly + math.sin(fly * math.pi) * 46,
                  5 * rip - 12 * up + _goal.dy * fly,
                ),
                child: Transform.rotate(
                  alignment: Alignment.lerp(Alignment.topRight, Alignment.center, up),
                  angle: -.055 * rip * (1 - up) + .05 * up + fly * .5,
                  child: Transform.scale(
                    scale: lerpDouble(1 + .02 * up, .07, fly),
                    child: Opacity(
                      opacity: 1 - ((fly - .86) / .14).clamp(0.0, 1.0),
                      child: KeyedSubtree(
                        key: _slip,
                        child: _form(context, lift: up),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (up <= 0) binding,
          ],
        );
      },
    );
  }

  Widget _form(BuildContext context, {bool blank = false, double lift = 0}) {
    final rows = <Widget>[];
    for (var i = 0; i < widget.steps.length; i++) {
      final s = widget.steps[i];
      Widget cell(int k) => _Blank(
        step: widget.steps[k],
        blank: blank,
        on: !blank && k == _at && !_sent,
        mark: widget.paper == Paper.white
            ? Paper.canary.day.withValues(alpha: .8)
            : const Color(0xA6FFFFFF),
        onTap: () => _go(k),
      );
      if (s.half && i + 1 < widget.steps.length) {
        rows.add(
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: cell(i)),
              const SizedBox(width: 16),
              Expanded(child: cell(i + 1)),
            ],
          ),
        );
        i++;
      } else {
        rows.add(cell(i));
      }
    }
    return Slip(
      paper: widget.paper,
      top: SlipEdge.cut,
      lift: lift * 1.6,
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SlipHead(title: widget.form, issuer: widget.issuer),
          const SizedBox(height: 8),
          ...rows,
        ],
      ),
    );
  }
}

/// A blank on the slip: label, dotted line, and what has been written on it in
/// blue pen. The one being filled is marked with a highlighter.
class _Blank extends StatelessWidget {
  const _Blank({
    required this.step,
    required this.blank,
    required this.on,
    required this.mark,
    required this.onTap,
  });
  final SlipStep step;
  final bool blank;
  final bool on;
  final Color mark;
  final VoidCallback onTap;

  static const pen = Color(0xFF1B2E8A);

  @override
  Widget build(BuildContext context) {
    final value = blank ? null : step.value;
    return Semantics(
      button: true,
      label: '${step.label}: ${value ?? 'blank'}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ExcludeSemantics(
          child: Padding(
            padding: const EdgeInsets.only(top: 9),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(step.label, style: T.tiny.tint(Hues.slipInkSoft)),
                const SizedBox(height: 2),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: on ? 1 : 0),
                  duration: context.motion(const Duration(milliseconds: 420)),
                  curve: Curves.easeInOutCubic,
                  builder: (context, t, child) =>
                      CustomPaint(painter: _MarkerPainter(t, mark), child: child),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 26, minWidth: double.infinity),
                    child: Row(
                      children: [
                        if (value != null)
                          Flexible(child: _Written(value, caret: on))
                        else if (on)
                          const _Caret(),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                const DottedRule(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Text that is written in from the left, with the caret where the pen is.
class _Written extends StatefulWidget {
  const _Written(this.text, {required this.caret});
  final String text;
  final bool caret;

  @override
  State<_Written> createState() => _WrittenState();
}

class _WrittenState extends State<_Written> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 380));
  bool _begun = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_begun) return;
    _begun = true;
    context.calm || widget.text.length < 3 ? _c.value = 1 : _c.forward();
  }

  @override
  void didUpdateWidget(_Written old) {
    super.didUpdateWidget(old);
    // Typing adds one letter at a time and needs no animation. A new choice
    // is written in from the left.
    if ((old.text.length - widget.text.length).abs() > 1 && !context.calm) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    child: Text(
      widget.text,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: T.lead.size(17).weight(560).width(96).tint(_Blank.pen),
    ),
    builder: (context, text) => Stack(
      clipBehavior: Clip.none,
      children: [
        ClipRect(clipper: _FromLeft(_c.value), child: text),
        if (widget.caret)
          Positioned.fill(
            child: Align(alignment: Alignment(_c.value * 2 - 1, 1), child: const _Caret()),
          ),
      ],
    ),
  );
}

class _FromLeft extends CustomClipper<Rect> {
  _FromLeft(this.t);
  final double t;

  @override
  Rect getClip(Size size) => Rect.fromLTWH(-4, -4, (size.width + 8) * t, size.height + 8);

  @override
  bool shouldReclip(_FromLeft old) => old.t != t;
}

/// The blinking caret. It takes no room, so a line does not break when the
/// caret appears at its end.
class _Caret extends StatefulWidget {
  const _Caret();

  @override
  State<_Caret> createState() => _CaretState();
}

class _CaretState extends State<_Caret> {
  final _shown = ValueNotifier(true);
  Timer? _beat;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _beat?.cancel();
    _shown.value = true;
    if (!context.calm && TickerMode.valuesOf(context).enabled) {
      _beat = Timer.periodic(
        const Duration(milliseconds: 500),
        (_) => _shown.value = !_shown.value,
      );
    }
  }

  @override
  void dispose() {
    _beat?.cancel();
    _shown.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(size: const Size(0, 21), painter: _CaretPainter(_shown)),
  );
}

class _CaretPainter extends CustomPainter {
  _CaretPainter(this.shown) : super(repaint: shown);
  final ValueNotifier<bool> shown;

  @override
  void paint(Canvas canvas, Size size) {
    if (shown.value) {
      canvas.drawRect(Rect.fromLTWH(2, 1, 2, size.height - 2), Paint()..color = _Blank.pen);
    }
  }

  @override
  bool shouldRepaint(_CaretPainter old) => false;
}

/// A stroke of highlighter drawn across the line.
class _MarkerPainter extends CustomPainter {
  _MarkerPainter(this.t, this.color);
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0) return;
    final w = (size.width + 12) * t, h = size.height;
    canvas.drawPath(
      Path()
        ..moveTo(-6, 3)
        ..quadraticBezierTo(w * .4, -1.5, w - 7, 1)
        ..lineTo(w - 4, h * .5)
        ..lineTo(w - 9, h + 1)
        ..quadraticBezierTo(w * .5, h + 2.5, -7, h)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_MarkerPainter old) => old.t != t || old.color != color;
}
