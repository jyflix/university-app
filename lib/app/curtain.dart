import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/scheduler.dart';

import '../core/core.dart';

/// Carries you from one role to the next. A flower grows until it fills the
/// screen, the app changes behind it, and a flower-shaped opening lets the new
/// home through. On the way back to the garden the flower shrinks into its
/// place there instead.
class Curtain extends StatefulWidget {
  const Curtain({super.key, required this.child});
  final Widget child;

  @override
  State<Curtain> createState() => CurtainState();
}

class CurtainState extends State<Curtain> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this);

  Role _flower = Role.student;
  bool _named = false;
  bool _covering = false;
  bool _on = false;

  /// Somebody is between two homes.
  bool get travelling => _on;
  (Offset, double) _from = (Offset.zero, 0);
  (Offset, double)? _into;

  /// Milliseconds until the flower fills the screen, and until its name has
  /// been read.
  static const _cover = 640, _read = 1040;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  /// Covers the screen with the flower of [flower], runs [change], then opens
  /// again. [from] is the flower already on screen that does the covering;
  /// [into] is the flower it should become afterwards.
  Future<void> travel({required Role flower, required VoidCallback change, bool named = true, (Offset, double)? from, (Offset, double)? into}) async {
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
      _from = from ?? (MediaQuery.sizeOf(context).center(Offset.zero), 0);
      _into = into;
    });
    if (!await _run(Duration(milliseconds: named ? _read : _cover))) return;
    change();
    // The new home lays itself out while it cannot be seen.
    await SchedulerBinding.instance.endOfFrame;
    await SchedulerBinding.instance.endOfFrame;
    if (!mounted) return;
    setState(() => _covering = false);
    if (await _run(const Duration(milliseconds: 780))) setState(() => _on = false);
  }

  Future<bool> _run(Duration d) async {
    _c
      ..duration = d
      ..value = 0;
    await _c.forward().orCancel.catchError((_) {});
    return mounted;
  }

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        widget.child,
        if (_on)
          AbsorbPointer(
            child: AnimatedBuilder(
              animation: _c,
              builder: (context, _) => Stack(fit: StackFit.expand, children: [
                CustomPaint(painter: _CurtainPainter(look: RoleLook.of(_flower), t: _covering && _named ? math.min(1, _c.value * _read / _cover) : _c.value, covering: _covering, from: _from, into: _into)),
                if (_named) _name(context),
              ]),
            ),
          ),
      ]);

  Widget _name(BuildContext context) {
    final look = RoleLook.of(_flower);
    final person = context.campus.people.persona(_flower);
    final ink = look.darkOnBloom ? Hues.slipInk : Colors.white;
    // Comes once nothing of the flower is left to see behind it, and leaves
    // before the opening cuts into it.
    final t = _covering ? Curves.easeOutCubic.transform(((_c.value - .5) / .3).clamp(0, 1)) : (1 - _c.value * 5).clamp(0.0, 1.0);
    if (t == 0) return const SizedBox.shrink();
    return Opacity(
      opacity: t,
      child: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Transform.scale(scale: .6 + .4 * t, child: FaceAvatar.of(person, size: 96)),
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: FittedBox(child: Text(_flower.label, style: T.style(50, 420 + 340 * t, width: 76 + 40 * t, height: 1, track: -1).tint(ink))),
          ),
          const SizedBox(height: 10),
          Text(person.styled, style: T.lead.size(18).tint(ink.withValues(alpha: .92))),
        ]),
      ),
    );
  }
}

class _CurtainPainter extends CustomPainter {
  _CurtainPainter({required this.look, required this.t, required this.covering, required this.from, required this.into});
  final RoleLook look;
  final double t;
  final bool covering;
  final (Offset, double) from;
  final (Offset, double)? into;

  /// Radius at which the solid heart of the flower reaches every corner.
  double _full(Rect whole, Offset c) => [whole.topLeft, whole.topRight, whole.bottomLeft, whole.bottomRight].map((k) => (k - c).distance).reduce(math.max) / .36;

  void _flower(Canvas canvas, Offset at, double r, double spin) {
    canvas
      ..save()
      ..translate(at.dx, at.dy);
    paintBlossom(canvas, math.max(.1, r), look.flower, spin: spin);
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final whole = Offset.zero & size;
    if (covering) {
      final (c, start) = from;
      _flower(canvas, c, lerpDouble(start, _full(whole, c), math.pow(t, 2.7).toDouble())!, Curves.easeInOut.transform(t) * .16);
      final wash = ((t - .3) / .5).clamp(0.0, 1.0);
      if (wash > 0) canvas.drawRect(whole, Paint()..color = look.bloom.withValues(alpha: Curves.easeIn.transform(wash)));
      return;
    }
    if (into case (final to, final radius)) {
      final k = Curves.easeInOutCubicEmphasized.transform(t);
      final at = Offset.lerp(whole.center, to, k)!;
      _flower(canvas, at, _full(whole, whole.center) * math.pow(radius / _full(whole, whole.center), k), (1 - k) * -.16);
      final wash = 1 - (t / .3).clamp(0.0, 1.0);
      if (wash > 0) canvas.drawRect(whole, Paint()..color = look.bloom.withValues(alpha: wash));
      return;
    }
    final r = size.longestSide * 1.6 * math.pow(((t - .16) / .84).clamp(0, 1), 2);
    canvas
      ..saveLayer(whole, Paint())
      ..drawRect(whole, Paint()..color = look.bloom);
    if (r > 0) {
      canvas
        ..translate(whole.center.dx, whole.center.dy)
        ..drawPath(blossomOutline(look.flower, r.toDouble(), spin: -t * .12, heart: .66), Paint()..blendMode = BlendMode.clear);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CurtainPainter old) => old.t != t || old.covering != covering || old.look != look;
}
