import 'dart:math' as math;

import 'package:flutter/physics.dart';

import '../../../core/core.dart';
import '../pulse/parts.dart';
import 'open.dart';

/// The wooden tray on the registrar's desk with everything that waits, longest
/// wait on top. Tap the top slip to decide it, or flick it aside to look at
/// the next one: it goes back in at the bottom.
class InTray extends StatefulWidget {
  const InTray(this.waiting, {super.key});
  final List<Decision> waiting;

  static const _tall = 318.0;

  @override
  State<InTray> createState() => _InTrayState();
}

class _InTrayState extends State<InTray> with SingleTickerProviderStateMixin {
  late final _x = AnimationController.unbounded(vsync: this);

  /// Slips that were put aside, in that order. They come after all others.
  final _aside = <AppLink>[];

  /// The slip that [_x] belongs to.
  AppLink? _moving;

  @override
  void dispose() {
    _x.dispose();
    super.dispose();
  }

  List<Decision> get _pile {
    int rank(Decision d) => _aside.lastIndexOf(d.link);
    return [...widget.waiting]
      ..sort((a, b) => rank(a) == rank(b) ? a.at.compareTo(b.at) : rank(a) - rank(b));
  }

  Future<void> _flick(AppLink link, double way, double speed) async {
    final wide = MediaQuery.sizeOf(context).width;
    Buzz.tick(context);
    if (!context.calm) {
      _moving = link;
      await _x
          .animateTo(
            way * wide * 1.05,
            duration: const Duration(milliseconds: 210),
            curve: Curves.easeOut,
          )
          .orCancel
          .catchError((_) {});
      if (!mounted) return;
    }
    setState(() {
      _aside
        ..remove(link)
        ..add(link);
    });
    if (context.calm) {
      _x.value = 0;
    } else {
      await _x
          .animateTo(0, duration: const Duration(milliseconds: 380), curve: Curves.easeInOutCubic)
          .orCancel
          .catchError((_) {});
    }
  }

  void _drop(AppLink link, double speed) {
    if (_x.value.abs() > 84 || speed.abs() > 620) {
      _flick(link, speed.abs() > 620 ? speed.sign : _x.value.sign, speed);
    } else if (context.calm) {
      _x.value = 0;
    } else {
      _x.animateWith(
        SpringSimulation(
          const SpringDescription(mass: 1, stiffness: 320, damping: 22),
          _x.value,
          0,
          speed,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final pile = _pile;
    final h = context.hues;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: InTray._tall,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              const Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 150,
                child: CustomPaint(painter: _TrayPainter(back: true)),
              ),
              for (final (i, d) in pile.indexed.toList().reversed)
                if (i < 4 || d.link == _moving) _card(context, d, i, pile.length),
              const Positioned(
                left: -6,
                right: -6,
                bottom: 0,
                height: 64,
                child: IgnorePointer(child: CustomPaint(painter: _TrayPainter(back: false))),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 12,
                child: IgnorePointer(
                  child: Center(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF4E2),
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(color: const Color(0xFFC08A35), width: 2),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        child: MediaQuery.withClampedTextScaling(
                          maxScaleFactor: 1.2,
                          child: Text(
                            '${pile.length} to decide',
                            style: T.label.tint(Hues.slipInk),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Text(
                pile.length > 1
                    ? 'Tap the top slip to decide it, or flick it aside.'
                    : 'Tap the slip to decide it.',
                style: T.small.tint(h.inkSoft),
              ),
            ),
            if (pile.length > 1)
              CampusButton(
                'Next slip',
                tone: Tone.ghost,
                small: true,
                wide: false,
                onTap: () => _flick(pile.first.link, -1, 0),
              ),
          ],
        ),
      ],
    );
  }

  Widget _card(BuildContext context, Decision d, int i, int count) {
    final top = i == 0;
    final lean = (stableHash('${d.link}') % 100 / 100 - .5) * .07;
    final depth = math.min(i, 3);
    final slip = Builder(
      builder: (sheet) => Semantics(
        button: top,
        label: '${d.name}, ${d.what}',
        hint: 'Opens it to decide',
        onTap: top ? () => openDecision(sheet, d) : null,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: top ? () => openDecision(sheet, d) : null,
          onHorizontalDragStart: !top
              ? null
              : (_) {
                  _x.stop();
                  _moving = d.link;
                },
          onHorizontalDragUpdate: top ? (e) => _x.value += e.delta.dx : null,
          onHorizontalDragEnd: top ? (e) => _drop(d.link, e.velocity.pixelsPerSecond.dx) : null,
          onHorizontalDragCancel: top ? () => _drop(d.link, 0) : null,
          child: _Paper(d),
        ),
      ),
    );
    return AnimatedPositioned(
      key: ValueKey(d.link),
      duration: context.motion(Moves.settle),
      curve: Moves.spring,
      left: 14,
      right: 14,
      top: 34.0 - depth * 11,
      bottom: 22,
      child: AnimatedBuilder(
        animation: _x,
        child: AnimatedRotation(
          turns: (top ? 0 : lean) / 6.28,
          duration: context.motion(Moves.settle),
          curve: Moves.spring,
          child: AnimatedScale(
            scale: 1 - depth * .035,
            duration: context.motion(Moves.settle),
            curve: Moves.spring,
            child: slip,
          ),
        ),
        builder: (context, child) {
          final x = d.link == _moving ? _x.value : 0.0;
          return Transform.translate(
            offset: Offset(x, x.abs() * .06),
            child: Transform.rotate(angle: x / 1700, child: child),
          );
        },
      ),
    );
  }
}

/// The slip of a decision, as far as it sticks out of the tray.
class _Paper extends StatelessWidget {
  const _Paper(this.d);
  final Decision d;

  @override
  Widget build(BuildContext context) {
    final c = context.campus, id = d.link.id!;
    final slip = switch (d.link.kind) {
      LinkKind.leave => LeaveSlip(c.leave.byId(id), lift: .6),
      LinkKind.applicant => OfferLetter(c.admissions.byId(id), signed: true, sealed: false),
      _ => PaperSlip(c.papers.byId(id), lift: .6),
    };
    return ClipRect(
      clipper: const _Below(),
      child: OverflowBox(
        alignment: Alignment.topCenter,
        maxHeight: double.infinity,
        child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.1, child: slip),
      ),
    );
  }
}

/// Cuts off the part that is inside the tray, but not the shadow at the sides.
class _Below extends CustomClipper<Rect> {
  const _Below();

  @override
  Rect getClip(Size size) => Rect.fromLTRB(-20, -20, size.width + 20, size.height);

  @override
  bool shouldReclip(_Below old) => false;
}

class _TrayPainter extends CustomPainter {
  const _TrayPainter({required this.back});
  final bool back;

  static const _wood = Color(0xFFB4714A),
      _light = Color(0xFFD39366),
      _dark = Color(0xFF7E4632),
      _deep = Color(0xFF57302A);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, p = Paint();
    if (back) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTRB(-2, 0, w + 2, h), const Radius.circular(8)),
        p..color = _deep,
      );
      return;
    }
    final front = RRect.fromRectAndCorners(
      Rect.fromLTRB(0, 0, w, h),
      topLeft: const Radius.circular(4),
      topRight: const Radius.circular(4),
      bottomLeft: const Radius.circular(9),
      bottomRight: const Radius.circular(9),
    );
    canvas
      ..drawRect(Rect.fromLTRB(6, -7, w - 6, 0), p..color = const Color(0x33150A1E))
      ..drawRRect(front, p..color = _wood)
      ..drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTRB(0, 0, w, 7), const Radius.circular(4)),
        p..color = _light,
      )
      ..drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTRB(0, h - 9, w, h),
          bottomLeft: const Radius.circular(9),
          bottomRight: const Radius.circular(9),
        ),
        p..color = _dark,
      );
    for (final (x, y, long) in const [
      (.06, .36, .2),
      (.7, .3, .22),
      (.12, .62, .12),
      (.78, .64, .14),
    ]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(w * x, h * y, w * long, 2.4),
          const Radius.circular(2),
        ),
        p..color = _dark.withValues(alpha: .45),
      );
    }
  }

  @override
  bool shouldRepaint(_TrayPainter old) => old.back != back;
}
