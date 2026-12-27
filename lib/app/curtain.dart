import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/scheduler.dart';

import '../core/core.dart';

/// Carries you from one role to the next. A flower grows until it fills the
/// screen, the app changes behind it, and a flower-shaped opening lets the new
/// home through. Whoever signs out sees the flower shrink into its place in the
/// list of roles instead.
class Curtain extends StatefulWidget {
  const Curtain({super.key, required this.child});
  final Widget child;

  @override
  State<Curtain> createState() => CurtainState();
}

/// Public, so that the app can start the change with [travel].
class CurtainState extends State<Curtain> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this);

  Role _flower = Role.student;
  bool _named = false;
  bool _covering = false;
  bool _on = false;

  /// Whether the change from one role to another is still running.
  bool get travelling => _on;

  /// The badge on the screen that the flower grows out of. Null when it grows from
  /// the middle.
  TakeOff? _from;

  /// The badge that the flower shrinks into at the end. Null when it opens up to
  /// show the new page instead.
  Rect? _into;

  /// Milliseconds until the flower fills the screen, until its name has been
  /// read, and until it is gone again.
  static const _cover = 440, _read = 680, _open = 520;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  /// Covers the screen with the flower of the role [flower], runs [change], then
  /// opens again. With [named] the person and the role are shown in between.
  ///
  /// The flower grows out of [from], or out of the middle of the screen. [into] is
  /// asked for the badge to shrink into, once the new page is there. With motion
  /// switched off, only [change] happens.
  Future<void> travel({
    required Role flower,
    required VoidCallback change,
    bool named = true,
    TakeOff? from,
    Rect? Function()? into,
  }) async {
    if (_on) return;
    if (context.calm) {
      change();
      return;
    }
    Buzz.tap(context);
    setState(() {
      _on = _covering = true;
      _flower = flower;
      _named = named;
      _from = from == null ? null : (flower: _here(from.flower), face: _here(from.face));
      _into = null;
    });
    if (!await _run(Duration(milliseconds: named ? _read : _cover))) return;
    change();
    // The new home lays itself out while it cannot be seen.
    await SchedulerBinding.instance.endOfFrame;
    await SchedulerBinding.instance.endOfFrame;
    if (!mounted) return;
    final to = into?.call();
    setState(() {
      _covering = false;
      _into = to == null ? null : _here(to);
    });
    if (await _run(const Duration(milliseconds: _open))) setState(() => _on = false);
  }

  /// A place on the screen, measured from the corner of the app. On a tablet the
  /// app does not begin at the edge of the screen.
  Rect _here(Rect onScreen) =>
      (context.findRenderObject()! as RenderBox).globalToLocal(onScreen.topLeft) & onScreen.size;

  Future<bool> _run(Duration d) async {
    _c
      ..duration = d
      ..value = 0;
    await _c.forward().orCancel.catchError((_) {});
    return mounted;
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      widget.child,
      if (_on)
        AnimatedBuilder(
          animation: _c,
          builder: (context, _) => AbsorbPointer(
            // The new home can be used before the last petal is gone.
            absorbing: _covering || _c.value < .5,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CustomPaint(
                  painter: _CurtainPainter(
                    look: RoleLook.of(_flower),
                    t: _covering && _named ? math.min(1, _c.value * _read / _cover) : _c.value,
                    covering: _covering,
                    from: _from?.flower,
                    into: _into,
                  ),
                ),
                if (_named) ..._name(context),
              ],
            ),
          ),
        ),
    ],
  );

  static double _span(double t, double from, double to) =>
      ((t - from) / (to - from)).clamp(0.0, 1.0);

  /// The face and the words for the role that is about to come. The face moves in
  /// from where it was on the page. The words follow once the flower is one plain
  /// colour behind them. Both leave before the opening cuts into them.
  List<Widget> _name(BuildContext context) {
    final look = RoleLook.of(_flower), person = context.campus.people.persona(_flower);
    final ink = look.darkOnBloom ? Hues.slipInk : Colors.white;
    final words = _covering
        ? Curves.easeOutCubic.transform(_span(_c.value, .44, .72))
        : 1 - _span(_c.value, 0, .16);
    if (words == 0 && !_covering) return const [];
    final home = Rect.fromCenter(
      center: MediaQuery.sizeOf(context).center(const Offset(0, -56)),
      width: 96,
      height: 96,
    );
    final from = _from?.face,
        way = _covering ? Curves.easeInOutCubic.transform(_span(_c.value, .02, .62)) : 1.0;
    final at = from == null ? home.center : Offset.lerp(from.center, home.center, way)!;
    return [
      Positioned.fromRect(
        rect: home.shift(at - home.center),
        child: Opacity(
          opacity: from != null && _covering ? 1 : words,
          child: Transform.scale(
            scale: from == null ? .6 + .4 * words : lerpDouble(from.width / home.width, 1, way),
            child: FaceAvatar.of(person, size: home.width),
          ),
        ),
      ),
      Positioned(
        left: 28,
        right: 28,
        top: home.bottom + 18,
        child: Opacity(
          opacity: words,
          child: Column(
            children: [
              FittedBox(
                child: Text(
                  _flower.label,
                  style: T
                      .style(50, 420 + 340 * words, width: 76 + 40 * words, height: 1, track: -1)
                      .tint(ink),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                person.styled,
                textAlign: TextAlign.center,
                style: T.lead.size(18).tint(ink.withValues(alpha: .92)),
              ),
            ],
          ),
        ),
      ),
    ];
  }
}

class _CurtainPainter extends CustomPainter {
  _CurtainPainter({
    required this.look,
    required this.t,
    required this.covering,
    required this.from,
    required this.into,
  });
  final RoleLook look;
  final double t;
  final bool covering;
  final Rect? from;
  final Rect? into;

  /// The radius at which the solid middle of a flower around [c] covers every
  /// corner of [whole].
  double _full(Rect whole, Offset c) =>
      [
        whole.topLeft,
        whole.topRight,
        whole.bottomLeft,
        whole.bottomRight,
      ].map((k) => (k - c).distance).reduce(math.max) /
      .36;

  /// Paints the flower at [at]. [there] is its opacity, less than 1 while it comes
  /// out of a badge or turns into one.
  void _flower(Canvas canvas, Offset at, double r, double spin, {required double there}) {
    if (there < 1) {
      canvas.saveLayer(
        Rect.fromCircle(center: at, radius: r * 1.2),
        Paint()..color = Color.fromRGBO(0, 0, 0, there),
      );
    }
    canvas
      ..save()
      ..translate(at.dx, at.dy);
    paintBlossom(canvas, math.max(.1, r), look.flower, spin: spin);
    canvas.restore();
    if (there < 1) canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final whole = Offset.zero & size;
    if (covering) {
      final c = from?.center ?? whole.center, start = (from?.width ?? 0) / 2;
      _flower(
        canvas,
        c,
        lerpDouble(start, _full(whole, c), math.pow(t, 2.7).toDouble())!,
        Curves.easeInOut.transform(t) * .16,
        there: from == null ? 1 : math.min(1, t / .16),
      );
      final wash = ((t - .3) / .5).clamp(0.0, 1.0);
      if (wash > 0) {
        canvas.drawRect(
          whole,
          Paint()..color = look.bloom.withValues(alpha: Curves.easeIn.transform(wash)),
        );
      }
      return;
    }
    if (into case final to?) {
      final k = Curves.easeInOutCubicEmphasized.transform(t), full = _full(whole, whole.center);
      _flower(
        canvas,
        Offset.lerp(whole.center, to.center, k)!,
        full * math.pow(to.width / 2 / full, k),
        (1 - k) * -.16,
        there: ((1 - t) / .2).clamp(0, 1),
      );
      final wash = 1 - (t / .3).clamp(0.0, 1.0);
      if (wash > 0) canvas.drawRect(whole, Paint()..color = look.bloom.withValues(alpha: wash));
      return;
    }
    final r = size.longestSide * 1.6 * math.pow(((t - .1) / .9).clamp(0, 1), 1.8);
    canvas
      ..saveLayer(whole, Paint())
      ..drawRect(whole, Paint()..color = look.bloom);
    if (r > 0) {
      canvas
        ..translate(whole.center.dx, whole.center.dy)
        ..drawPath(
          blossomOutline(look.flower, r.toDouble(), spin: -t * .12, heart: .66),
          Paint()..blendMode = BlendMode.clear,
        );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CurtainPainter old) =>
      old.t != t || old.covering != covering || old.look != look;
}
