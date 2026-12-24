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
  late bool _out = _wasOpen;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: context.motion(const Duration(milliseconds: 220)),
        child: _out
            ? _Letter(termId: widget.termId, fresh: !_wasOpen)
            : _Opening(
                term: context.campus.exams.term(widget.termId),
                onOut: () {
                  context.campus.exams.open(widget.termId);
                  setState(() => _out = true);
                },
              ),
      );
}

/// The envelope, large. Pulling up opens the flap, breaks the seal and draws
/// the letter out under the finger.
class _Opening extends StatefulWidget {
  const _Opening({required this.term, required this.onOut});
  final Term term;
  final VoidCallback onOut;

  @override
  State<_Opening> createState() => _OpeningState();
}

class _OpeningState extends State<_Opening> with TickerProviderStateMixin {
  /// 0 sealed, 1 with the letter fully drawn.
  late final _pull = AnimationController(vsync: this)..addListener(_feel);

  /// Seal halves falling.
  late final _crack = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  /// The letter growing into the page.
  late final _grow = AnimationController(vsync: this, duration: const Duration(milliseconds: 640));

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
    _grow.dispose();
    super.dispose();
  }

  Future<void> _finish([double velocity = 0]) async {
    if (context.calm) return widget.onOut();
    await _pull.animateWith(SpringSimulation(SpringDescription.withDampingRatio(mass: 1, stiffness: velocity > 1 ? 70 : 34), _pull.value, 1, math.max(0, velocity), tolerance: const Tolerance(distance: .02, velocity: .2))).orCancel.catchError((_) {});
    if (!mounted) return;
    Buzz.tap(context);
    await _grow.forward().orCancel.catchError((_) {});
    if (mounted) widget.onOut();
  }

  void _release(double velocity) {
    if (_pull.value > .42 || velocity > 1.1) {
      _finish(velocity);
    } else {
      _pull.animateWith(SpringSimulation(const SpringDescription(mass: 1, stiffness: 170, damping: 20), _pull.value, 0, velocity));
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
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayFor(onDark: true),
      child: Material(
        color: stage,
        child: AnimatedBuilder(
          animation: Listenable.merge([_pull, _crack, _grow]),
          builder: (context, _) {
            final p = _pull.value.clamp(0.0, 1.0), g = Moves.inOut.transform(_grow.value);
            final flap = Curves.easeInOut.transform((p / .34).clamp(0, 1));
            final slide = ((p - .26) / .74).clamp(0.0, 1.0);
            final words = (1 - p * 5).clamp(0.0, 1.0);
            final top = size.height * .47 + p * size.height * .1 + g * size.height * .7;
            final paper = Size(box.width - 26, box.height * 1.28);
            // The letter starts hidden in the pocket and ends as the page.
            final rest = Rect.fromLTWH((size.width - paper.width) / 2, top + 12 - slide * (box.height * .92), paper.width, paper.height);
            final sheet = Rect.lerp(rest, Offset.zero & size, g)!;
            final front = slide <= 0;
            Widget part(void Function(Canvas, Size) paint) => Positioned.fromRect(rect: Offset((size.width - box.width) / 2, top) & box, child: IgnorePointer(child: CustomPaint(painter: _Part(paint))));
            return Semantics(
              button: true,
              label: 'Sealed envelope with your ${widget.term.name} result',
              hint: 'Opens it',
              onTap: _finish,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTap: _grow.isAnimating || _pull.isAnimating ? null : _finish,
                onVerticalDragStart: (_) => _pull.stop(),
                onVerticalDragUpdate: (d) => _pull.value -= d.delta.dy / travel,
                onVerticalDragEnd: (d) => _release(-d.primaryVelocity! / travel),
                child: Stack(clipBehavior: Clip.none, children: [
                  part((c, s) => Envelope.back(c, s, dark: h.dark)),
                  if (!front) part((c, s) => Envelope.flap(c, s, flap, dark: h.dark)),
                  if (!front)
                    Positioned.fromRect(
                      rect: sheet,
                      child: ClipRect(
                        // Only what has left the pocket may be seen below it.
                        clipper: g > 0 ? null : _AbovePocket(top + box.height - rest.top - 8),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Color.lerp(Paper.white.of(context), h.ground, Curves.easeIn.transform(g)),
                            borderRadius: BorderRadius.circular(lerpDouble(5, 0, g)!),
                          ),
                          child: Opacity(
                            opacity: 1 - g,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.topCenter,
                              child: SizedBox(width: paper.width, child: _LetterTop(widget.term)),
                            ),
                          ),
                        ),
                      ),
                    ),
                  part((c, s) => Envelope.pocket(c, s, dark: h.dark)),
                  if (front) part((c, s) => Envelope.flap(c, s, flap, dark: h.dark)),
                  part((c, s) {
                    if (_crack.value < 1) Envelope.seal(c, Envelope.sealAt(s), s.height * .17, broken: _crack.value == 0 ? 0 : math.max(.001, _crack.value));
                  }),
                  Positioned(
                    left: Gap.page,
                    right: Gap.page,
                    top: pad.top + 74,
                    child: IgnorePointer(
                      child: Opacity(
                        opacity: words,
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(widget.term.name, style: T.lead.size(17).tint(Colors.white)),
                          const SizedBox(height: 4),
                          MediaQuery.withClampedTextScaling(maxScaleFactor: 1.15, child: Text('Your results are in', style: T.display.size(40).tint(Colors.white))),
                        ]),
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
                        child: Column(children: [
                          _Hint(Ambient.of(context)),
                          const SizedBox(height: 6),
                          Text('Pull up to break the seal, or tap', textAlign: TextAlign.center, style: T.lead.tint(Colors.white)),
                        ]),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 14,
                    top: pad.top + 8,
                    child: Opacity(
                      opacity: 1 - g,
                      child: RoundButton(Icons.arrow_back_rounded, label: 'Back', fill: Colors.white.withValues(alpha: .16), ink: Colors.white, onTap: () => Navigator.of(context).maybePop()),
                    ),
                  ),
                ]),
              ),
            );
          },
        ),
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

/// Two chevrons that climb.
class _Hint extends StatelessWidget {
  const _Hint(this.time);
  final ValueNotifier<double> time;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: time,
        builder: (_, _) {
          final k = (time.value * .8) % 1;
          return Transform.translate(offset: Offset(0, 5 - k * 10), child: Opacity(opacity: context.calm ? 1 : math.sin(k * math.pi), child: const Icon(Icons.keyboard_double_arrow_up_rounded, size: 34, color: Colors.white)));
        },
      );
}

/// What can be read while the letter is still half in the envelope.
class _LetterTop extends StatelessWidget {
  const _LetterTop(this.term);
  final Term term;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Blossom(Flowers.gulmohar, size: 34),
            const SizedBox(width: 10),
            Expanded(child: Text(University.name, style: T.heading.tint(Hues.slipInk))),
          ]),
          const SizedBox(height: 14),
          Text('Statement of grades, ${term.name}', style: T.lead.tint(Hues.slipInk)),
          const SizedBox(height: 4),
          Text(context.me.name, style: T.body.tint(Hues.slipInkSoft)),
        ]),
      );
}

/// The letter as a page of its own.
class _Letter extends StatelessWidget {
  const _Letter({required this.termId, required this.fresh});
  final String termId;
  final bool fresh;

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
        GradeLetter(term, fresh: fresh),
        const SizedBox(height: 24),
        Text(
          [
            if (before != null) by.abs() < .005 ? 'The same average as ${before.name}.' : '${by.abs().toStringAsFixed(2)} ${by > 0 ? 'higher' : 'lower'} than ${before.name}.',
            '${best.name} went best.',
          ].join(' '),
          style: T.title.size(22),
        ),
        const SizedBox(height: 8),
        Text('Your average over every opened term is ${exams.cgpa.toStringAsFixed(2)}.', style: T.body.size(16.5).tint(h.inkSoft)),
        const SizedBox(height: 20),
        CampusButton('All grades', tone: Tone.quiet, onTap: () => context.push(const GradesPage())),
      ],
    );
  }
}
