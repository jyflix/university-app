import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../../../../core/core.dart';
import 'envelope.dart';
import 'grade_letter.dart';
import 'grades_page.dart';

/// One term's result. The first time it is a sealed letter to pull out of its
/// envelope; after that it is the letter, with what it means below.
class ResultPage extends StatefulWidget {
  const ResultPage(this.termId, {super.key});
  final String termId;

  @override
  State<ResultPage> createState() => _ResultPageState();
}

class _ResultPageState extends State<ResultPage> {
  late final bool _wasOpen = context.campus.exams.opened(widget.termId);

  /// Whether the letter has left the envelope, and whether it lies on the page.
  late bool _out = _wasOpen, _down = _wasOpen;

  /// Whether the letter is printed to its end. Only then does the page say what
  /// the result means.
  late bool _read = _wasOpen;

  /// The letter is one and the same in the envelope and on the page, so it goes
  /// on printing while it moves. [_place] keeps its room on the page.
  final _letter = GlobalKey(), _place = GlobalKey();
  double _tall = 0;

  void _leave() {
    context.campus.exams.open(widget.termId);
    setState(() {
      _out = true;
      _tall = _letter.currentContext?.size?.height ?? 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final term = context.campus.exams.term(widget.termId);
    final letter = GradeLetter(
      term,
      key: _letter,
      fresh: !_wasOpen,
      waits: !_out,
      onRead: () => _read ? null : setState(() => _read = true),
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeSemantics(
          excluding: !_down,
          child: _Page(
            termId: widget.termId,
            read: _read,
            letter: _down ? letter : SizedBox(key: _place, height: _tall),
          ),
        ),
        if (!_down)
          _Opening(
            term: term,
            letter: letter,
            place: _place,
            onOut: _leave,
            onDown: () => setState(() => _down = true),
          ),
      ],
    );
  }
}

/// The envelope, large. Pulling up opens the flap, breaks the seal and draws
/// the letter out under the finger. Then the letter goes to its place on the
/// page below, and the envelope drops away.
class _Opening extends StatefulWidget {
  const _Opening({
    required this.term,
    required this.letter,
    required this.place,
    required this.onOut,
    required this.onDown,
  });
  final Term term;
  final Widget letter;

  /// Where the letter comes to lie on the page below.
  final GlobalKey place;

  /// [onOut] is called when the letter has left the envelope, [onDown] when it has
  /// arrived on the page.
  final VoidCallback onOut;
  final VoidCallback onDown;

  @override
  State<_Opening> createState() => _OpeningState();
}

class _OpeningState extends State<_Opening> with TickerProviderStateMixin {
  /// 0 sealed, 1 with the letter fully drawn.
  late final _pull = AnimationController(vsync: this)..addListener(_feel);

  /// Seal halves falling.
  late final _crack = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  /// The letter going to its place.
  late final _fly = AnimationController(vsync: this, duration: const Duration(milliseconds: 720));
  Offset _landing = Offset.zero;

  static const _breaks = .07;

  void _feel() {
    if (_pull.value > _breaks && _crack.value == 0 && !_crack.isAnimating) {
      Buzz.thud(context);
      _crack.forward();
    }
  }

  @override
  void dispose() {
    _pull.dispose();
    _crack.dispose();
    _fly.dispose();
    super.dispose();
  }

  Future<void> _finish([double velocity = 0]) async {
    if (!context.calm) {
      await _pull
          .animateWith(
            SpringSimulation(
              SpringDescription.withDampingRatio(mass: 1, stiffness: velocity > 1 ? 90 : 52),
              _pull.value,
              1,
              math.max(0, velocity),
              tolerance: const Tolerance(distance: .05, velocity: .5),
            ),
          )
          .orCancel
          .catchError((_) {});
      if (!mounted) return;
      Buzz.tap(context);
      _landing = (context.findRenderObject()! as RenderBox).globalToLocal(
        (widget.place.currentContext!.findRenderObject()! as RenderBox).localToGlobal(Offset.zero),
      );
    }
    widget.onOut();
    if (!context.calm) await _fly.forward().orCancel.catchError((_) {});
    if (mounted) widget.onDown();
  }

  void _release(double velocity) {
    if (_pull.value > .42 || velocity > 1.1) {
      _finish(velocity);
    } else {
      _pull.animateWith(
        SpringSimulation(
          const SpringDescription(mass: 1, stiffness: 170, damping: 20),
          _pull.value,
          0,
          velocity,
        ),
      );
      if (_pull.value < .3) _crack.value = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final size = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    final stage = h.dark ? const Color(0xFF4F120C) : const Color(0xFFD2331A);
    final wide = math.min(size.width - 56, size.height * .5);
    final box = Size(wide, wide / Envelope.ratio);
    final travel = size.height * .42;
    final full = size.width - Gap.page * 2;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayFor(onDark: true),
      child: AnimatedBuilder(
        animation: Listenable.merge([_pull, _crack, _fly]),
        builder: (context, _) {
          final p = _pull.value.clamp(0.0, 1.0), g = Moves.inOut.transform(_fly.value);
          final flap = Curves.easeInOut.transform((p / .34).clamp(0, 1));
          final slide = ((p - .26) / .74).clamp(0.0, 1.0);
          final words = (1 - p * 5).clamp(0.0, 1.0);
          final pocket = size.height * .47 + p * size.height * .1,
              top = pocket + Curves.easeIn.transform(_fly.value) * size.height * .8;
          // The letter starts hidden in the pocket and ends on the page.
          final at = Offset.lerp(
            Offset((size.width - box.width) / 2 + 13, pocket + 12 - slide * box.height * .92),
            _landing,
            g,
          )!;
          final scale = lerpDouble((box.width - 26) / full, 1, g)!;
          final front = slide <= 0;
          Widget part(void Function(Canvas, Size) paint) => Positioned.fromRect(
            rect: Offset((size.width - box.width) / 2, top) & box,
            child: IgnorePointer(child: CustomPaint(painter: _Part(paint))),
          );
          return ColoredBox(
            color: stage.withValues(alpha: 1 - Curves.easeIn.transform(g)),
            child: Material(
              type: MaterialType.transparency,
              child: Semantics(
                button: true,
                label: 'Sealed envelope with your ${widget.term.name} result',
                hint: 'Opens it',
                onTap: _finish,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onTap: _fly.isAnimating || _pull.isAnimating ? null : _finish,
                  onVerticalDragStart: _fly.isAnimating ? null : (_) => _pull.stop(),
                  onVerticalDragUpdate: _fly.isAnimating
                      ? null
                      : (d) => _pull.value -= d.delta.dy / travel,
                  onVerticalDragEnd: _fly.isAnimating
                      ? null
                      : (d) => _release(-d.primaryVelocity! / travel),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      part((c, s) => Envelope.back(c, s, dark: h.dark)),
                      if (!front) part((c, s) => Envelope.flap(c, s, flap, dark: h.dark)),
                      Positioned(
                        left: at.dx,
                        top: at.dy,
                        width: full,
                        child: Offstage(
                          offstage: front,
                          child: ExcludeSemantics(
                            child: Transform.scale(
                              scale: scale,
                              alignment: Alignment.topLeft,
                              // Only what has left the pocket may be seen below it.
                              child: ClipRect(
                                clipper: _AbovePocket((top + box.height - 8 - at.dy) / scale),
                                child: widget.letter,
                              ),
                            ),
                          ),
                        ),
                      ),
                      part((c, s) => Envelope.pocket(c, s, dark: h.dark)),
                      if (front) part((c, s) => Envelope.flap(c, s, flap, dark: h.dark)),
                      part((c, s) {
                        if (_crack.value < 1) {
                          Envelope.seal(
                            c,
                            Envelope.sealAt(s),
                            s.height * .17,
                            broken: _crack.value == 0 ? 0 : math.max(.001, _crack.value),
                          );
                        }
                      }),
                      Positioned(
                        left: Gap.page,
                        right: Gap.page,
                        top: pad.top + 74,
                        child: IgnorePointer(
                          child: Opacity(
                            opacity: words,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(widget.term.name, style: T.lead.size(17).tint(Colors.white)),
                                const SizedBox(height: 4),
                                MediaQuery.withClampedTextScaling(
                                  maxScaleFactor: 1.15,
                                  child: Text(
                                    'Your results are in',
                                    style: T.display.size(40).tint(Colors.white),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: Gap.page,
                        right: Gap.page,
                        bottom: pad.bottom + 22,
                        child: IgnorePointer(
                          child: Opacity(
                            opacity: words,
                            child: Column(
                              children: [
                                const _Hint(),
                                const SizedBox(height: 6),
                                Text(
                                  'Pull up to break the seal, or tap',
                                  textAlign: TextAlign.center,
                                  style: T.lead.tint(Colors.white),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 14,
                        top: pad.top + 8,
                        child: Opacity(
                          opacity: 1 - g,
                          child: RoundButton(
                            Icons.arrow_back_rounded,
                            label: 'Back',
                            fill: Colors.white.withValues(alpha: .16),
                            ink: Colors.white,
                            onTap: () => Navigator.of(context).maybePop(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Part extends CustomPainter {
  const _Part(this.draw);
  final void Function(Canvas, Size) draw;

  @override
  void paint(Canvas canvas, Size size) => draw(canvas, size);

  @override
  bool shouldRepaint(_Part old) => true;
}

class _AbovePocket extends CustomClipper<Rect> {
  const _AbovePocket(this.line);
  final double line;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(-20, -20, size.width + 20, line);

  @override
  bool shouldReclip(_AbovePocket old) => old.line != line;
}

/// Two chevrons that move upwards, to show that the letter is pulled up.
class _Hint extends StatelessWidget {
  const _Hint();

  @override
  Widget build(BuildContext context) => Sway(
    slide: (t) => Offset(0, 5 - t * .8 % 1 * 10),
    fade: context.calm ? null : (t) => math.sin(t * .8 % 1 * math.pi),
    child: const Icon(Icons.keyboard_double_arrow_up_rounded, size: 34, color: Colors.white),
  );
}

/// The page the letter lies on, and what can be said about it once it is read.
class _Page extends StatelessWidget {
  const _Page({required this.termId, required this.letter, required this.read});
  final String termId;
  final Widget letter;
  final bool read;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final exams = context.watch<ExamStore>();
    final term = exams.term(termId);
    final at = ExamStore.terms.indexOf(term);
    final before = at > 0 ? ExamStore.terms[at - 1] : null;
    final by = before == null ? 0.0 : term.sgpa - before.sgpa;
    final best = term.grades.reduce((a, b) => b.marks > a.marks ? b : a);
    return CampusPage(
      title: term.name,
      children: [
        const SizedBox(height: 6),
        letter,
        const SizedBox(height: 24),
        if (read)
          Appear(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  [
                    if (before != null)
                      by.abs() < .005
                          ? 'The same average as ${before.name}.'
                          : '${by.abs().toStringAsFixed(2)} ${by > 0 ? 'higher' : 'lower'} than ${before.name}.',
                    '${best.name} went best.',
                  ].join(' '),
                  style: T.title.size(22),
                ),
                const SizedBox(height: 8),
                Text(
                  'Your average over every opened semester is ${exams.cgpa.toStringAsFixed(2)}.',
                  style: T.body.size(16.5).tint(h.inkSoft),
                ),
                const SizedBox(height: 20),
                CampusButton(
                  'All grades',
                  tone: Tone.quiet,
                  onTap: () => context.push(const GradesPage()),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
