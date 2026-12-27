import 'dart:math' as math;

import '../../../../core/core.dart';
import 'guests.dart';
import 'paper_plane.dart';

/// Banyan Gate from across the road. The closer a guest is to their time, the
/// closer they stand to the gate. Whoever is inside has gone through it, and
/// whoever was here a moment ago is seen going home.
class GateScene extends StatelessWidget {
  const GateScene({
    super.key,
    required this.clear,
    required this.guests,
    this.onSend,
    this.planeKey,
  });

  /// Where the headline ends, in pixels from the top.
  final double clear;

  /// In the order they are expected.
  final List<Visitor> guests;

  /// Called when the paper plane made of the pass has landed. Null when there is
  /// no pass to send, and so no plane.
  final VoidCallback? onSend;
  final GlobalKey<PaperPlaneState>? planeKey;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final hour = now.hour + now.minute / 60;
    final tone = SkyTone.at(hour, dim: context.hues.dark ? .22 : 0);
    final guard = context.campus.people.persona(Role.security);
    final coming = [
      for (final v in guests)
        if (v.status == VisitorStatus.expected) v,
    ].take(2).toList();
    final inside = [
      for (final v in guests)
        if (v.status == VisitorStatus.inside) v,
    ].take(2).toList();
    final leaving = [
      for (final v in guests)
        if (v.outAt != null && now.difference(v.outAt!).inMinutes < 20) v,
    ].take(1);
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        final gate = _Gate(size, clear);
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: Sky(hour: hour, dim: context.hues.dark ? .22 : 0, sun: false, clouds: 3),
            ),
            Positioned.fill(
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: inside.isEmpty ? 0 : 1),
                duration: context.motion(const Duration(milliseconds: 900)),
                curve: Moves.ease,
                builder: (context, open, _) => LivePaint(
                  of: (tone, gate.floor, gate.clear, open, guard.face),
                  (canvas, size, time) =>
                      _GateBrush(canvas, gate, tone, time).paint(open, guard.face),
                ),
              ),
            ),
            for (final v in [...inside, ...coming])
              _Walker(
                key: ValueKey(v.id),
                visitor: v,
                tone: tone,
                x: v.status == VisitorStatus.inside
                    ? gate.inside(inside.indexOf(v), inside.length)
                    : gate.road(coming, v, now),
                floor: v.status == VisitorStatus.inside ? gate.floor - 6 : gate.floor + 14,
                height: gate.tall * (v.status == VisitorStatus.inside ? .54 : .68),
                tag: v.status == VisitorStatus.inside ? null : _due(v, now),
                holds: v.sent,
                // Two tags in the gateway hang one above the other.
                raised: inside.length > 1 && v == inside.last,
              ),
            for (final v in leaving)
              _Walker(
                key: ValueKey(v.id),
                visitor: v,
                tone: tone,
                x: size.width * .87,
                floor: gate.floor + 14,
                height: gate.tall * .68,
                tag: 'Going home',
                away: true,
              ),
            if (onSend != null && coming.isNotEmpty)
              Positioned.fill(
                child: PaperPlane(
                  key: planeKey,
                  from: Offset(size.width * .13, gate.floor + 10),
                  to: Offset(
                    gate.road(coming, coming.first, now) - 14,
                    gate.floor + 14 - gate.tall * .46,
                  ),
                  peak: clear + 6,
                  onLanded: onSend!,
                ),
              ),
          ],
        );
      },
    );
  }

  String _due(Visitor v, DateTime now) {
    final mins = v.expectedAt.difference(now).inMinutes;
    if (mins <= 0) return 'Due now';
    if (mins < 60) return 'In $mins min';
    return sameDay(v.expectedAt, now) ? Fmt.time(v.expectedAt) : Fmt.day(v.expectedAt, now);
  }
}

@immutable
class _Gate {
  const _Gate(this.size, this.clear);
  final Size size;
  final double clear;

  double get floor => size.height - 58;

  /// Height of the pillars.
  double get tall => math.min(floor - clear - 30, 128);
  double get left => size.width * .16;
  double get right => size.width * .47;

  double inside(int i, int of) =>
      of == 1 ? (left + right) / 2 : left + (right - left) * (i == 0 ? .32 : .7);

  /// Where [v] stands on the road, from the left. Two hours or more before their
  /// time they are at the far end. Two guests never stand on the same spot.
  double road(List<Visitor> coming, Visitor v, DateTime now) {
    double free(Visitor v) =>
        size.width * (.66 + .2 * (v.expectedAt.difference(now).inMinutes / 120).clamp(0, 1));
    final i = coming.indexOf(v);
    if (coming.length < 2) return free(v);
    final first = math.min(free(coming[0]), size.width * .665);
    return i == 0
        ? first
        : math.max(free(coming[1]), first + size.width * .225).clamp(0, size.width * .89);
  }
}

class _GateBrush {
  _GateBrush(this.c, this.gate, this.tone, this.t);
  final Canvas c;
  final _Gate gate;
  final SkyTone tone;
  final double t;

  void paint(double open, Face guard) {
    final size = gate.size, floor = gate.floor, tall = gate.tall, l = gate.left, r = gate.right;
    paintHills(c, size, tone, y: floor - 52, seed: 4);
    _banyan(Offset(l * .35, floor), math.min(tall * 1.32, (floor - gate.clear - 6) / 1.14));
    paintTree(c, Offset(size.width * .93, floor - 2), tall * .66, tone, far: .25, seed: 8);
    paintTree(c, Offset(size.width * .78, floor - 2), tall * .46, tone, far: .4, seed: 2);

    // The wall runs on to the right, the lane goes in through the opening.
    final p = Paint();
    c
      ..drawRect(
        Rect.fromLTRB(0, floor - 30, size.width, floor),
        p..color = tone.on(const Color(0xFFD98F66)),
      )
      ..drawRect(
        Rect.fromLTRB(0, floor - 34, size.width, floor - 28),
        p..color = tone.on(const Color(0xFFF3D9B4)),
      )
      ..drawRect(
        Rect.fromLTRB(l, floor - 40, r, floor),
        p..color = tone.on(const Color(0xFF7FB569)),
      )
      ..drawPath(
        Path()
          ..moveTo(l + (r - l) * .38, floor - 40)
          ..lineTo(l + (r - l) * .62, floor - 40)
          ..lineTo(r, floor)
          ..lineTo(l, floor)
          ..close(),
        p..color = tone.on(const Color(0xFFE3C9A2)),
      )
      ..drawRect(
        Rect.fromLTRB(0, floor, size.width, floor + 20),
        p..color = tone.on(const Color(0xFFD9CDBE)),
      )
      ..drawRect(
        Rect.fromLTRB(0, floor + 20, size.width, size.height),
        p..color = tone.on(const Color(0xFF6E6A7C)),
      );
    final slab = Paint()
      ..color = tone.on(const Color(0xFFB8AB9C))
      ..strokeWidth = 1.4;
    for (var x = 18.0; x < size.width; x += 44) {
      c.drawLine(Offset(x, floor), Offset(x - 5, floor + 20), slab);
    }

    for (final x in [l, r]) {
      _pillar(x, floor, tall);
    }
    _arch(l, r, floor - tall);
    _booth(Offset(r + 9, floor), tall, guard);
    _barrier(l, r, floor, open);
    if (tone.night > .2) paintLamp(c, Offset(size.width * .72, floor), tall * .95, tone);
  }

  /// The banyan tree, with roots that came down from the branches and became
  /// trunks.
  void _banyan(Offset base, double h) {
    final leaf = Paint()..color = tone.on(const Color(0xFF2F7549));
    final lit = Paint()..color = tone.on(const Color(0xFF4C9A5C));
    final wood = Paint()
      ..color = tone.on(const Color(0xFF7A5542))
      ..strokeCap = StrokeCap.round;
    c.drawLine(base, base + Offset(6, -h * .6), wood..strokeWidth = h * .11);
    for (final (dx, w) in const [(-.22, .022), (.16, .03), (.27, .016), (.38, .02)]) {
      final sway = w < .025 ? math.sin(t * .8 + dx * 9) * 2.4 : 0.0;
      c.drawLine(
        base + Offset(h * dx + sway, w < .025 ? -h * .22 : 0),
        base + Offset(h * dx, -h * .62),
        wood..strokeWidth = h * w,
      );
    }
    for (final (dx, dy, r) in const [
      (-.3, -.72, .2),
      (.02, -.86, .26),
      (.34, -.74, .2),
      (.12, -.68, .22),
    ]) {
      c.drawCircle(base + Offset(h * dx, h * dy), h * r, leaf);
    }
    for (final (dx, dy, r) in const [(-.06, -.94, .1), (.28, -.82, .08), (-.32, -.78, .07)]) {
      c.drawCircle(base + Offset(h * dx, h * dy), h * r, lit);
    }
  }

  void _pillar(double x, double floor, double tall) {
    final body = Rect.fromLTRB(x - 9, floor - tall, x + 9, floor + 3);
    c
      ..drawRect(body, Paint()..color = tone.on(const Color(0xFFC9714C)))
      ..drawRect(
        Rect.fromLTRB(x + 2, body.top, x + 9, body.bottom),
        Paint()..color = tone.on(const Color(0xFFB25D3C)),
      );
    final joint = Paint()
      ..color = tone.on(const Color(0xFFE2A27F))
      ..strokeWidth = 1.2;
    for (var y = body.top + 16; y < body.bottom - 8; y += 13) {
      c.drawLine(Offset(body.left, y), Offset(body.right, y), joint);
    }
    c
      ..drawRRect(
        RRect.fromLTRBR(x - 13, body.top - 7, x + 13, body.top + 2, const Radius.circular(2)),
        Paint()..color = tone.on(const Color(0xFFF3D9B4)),
      )
      ..drawRect(
        Rect.fromLTRB(x - 12, floor - 5, x + 12, floor + 4),
        Paint()..color = tone.on(const Color(0xFFE3C3A0)),
      );
  }

  /// The name, in iron, from pillar to pillar.
  void _arch(double l, double r, double top) {
    final iron = tone.on(const Color(0xFF3A3050));
    final mid = (l + r) / 2, half = (r - l) / 2 - 9;
    final band = Path()
      ..moveTo(l + 9, top + 20)
      ..quadraticBezierTo(mid, top - 22, r - 9, top + 20)
      ..lineTo(r - 9, top + 34)
      ..quadraticBezierTo(mid, top - 3, l + 9, top + 34)
      ..close();
    c.drawPath(band, Paint()..color = iron);
    const name = 'BANYAN GATE';
    // Letters follow the curve of the band.
    for (var i = 0; i < name.length; i++) {
      if (name[i] == ' ') continue;
      final k = (i - (name.length - 1) / 2) / (name.length / 2) * .8;
      final p = TextPainter(
        text: TextSpan(
          text: name[i],
          style: T.label
              .weight(750)
              .size(half / 5.8)
              .copyWith(height: 1, color: const Color(0xFFFFE9C4)),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final o = Offset(mid + k * half, top + 7.6 + 19.5 * k * k);
      c
        ..save()
        ..translate(o.dx, o.dy)
        ..rotate(k * .56);
      p.paint(c, Offset(-p.width / 2, -p.height / 2));
      c.restore();
      p.dispose();
    }
  }

  void _booth(Offset at, double tall, Face guard) {
    final h = tall * .72, w = tall * .4;
    final r = Rect.fromLTWH(at.dx, at.dy - h, w, h);
    final pane = Rect.fromLTRB(r.left + 5, r.top + 9, r.right - 5, r.top + h * .55);
    c
      ..drawRect(r, Paint()..color = tone.on(const Color(0xFFF7E7CB)))
      ..drawRect(
        Rect.fromLTRB(r.left, r.bottom - 11, r.right, r.bottom),
        Paint()..color = tone.on(const Color(0xFF7A62B8)),
      )
      ..drawRRect(
        RRect.fromLTRBR(r.left - 6, r.top - 6, r.right + 6, r.top + 3, const Radius.circular(3)),
        Paint()..color = tone.on(const Color(0xFF7A62B8)),
      )
      ..drawRect(
        pane,
        Paint()
          ..color = tone.night > .3 ? const Color(0xFFFFE0A0) : tone.on(const Color(0xFF9CC9D8)),
      )
      ..save()
      ..clipRect(pane);
    final s = pane.width * 1.05;
    c
      ..translate(pane.center.dx - s / 2, pane.bottom - s + 5 + math.sin(t * .9) * .6)
      ..scale(s / 100);
    paintFace(c, guard, fine: false);
    c
      ..restore()
      ..drawRect(
        Rect.fromLTRB(pane.left - 3, pane.bottom - 1, pane.right + 3, pane.bottom + 3),
        Paint()..color = tone.on(const Color(0xFFC9A577)),
      );
  }

  void _barrier(double l, double r, double floor, double open) {
    final hinge = Offset(r - 14, floor - 21);
    final long = r - l - 26;
    c
      ..drawRect(
        Rect.fromLTRB(hinge.dx - 3, hinge.dy, hinge.dx + 4, floor + 2),
        Paint()..color = tone.on(const Color(0xFF4A4358)),
      )
      ..save()
      ..translate(hinge.dx, hinge.dy)
      ..rotate(open * 1.28);
    final red = Paint()..color = tone.on(const Color(0xFFDB3515));
    final white = Paint()..color = tone.on(const Color(0xFFFFF9EF));
    const n = 7;
    for (var i = 0; i < n; i++) {
      c.drawRect(
        Rect.fromLTRB(-long * (i + 1) / n, -3.4, -long * i / n + .4, 3.4),
        i.isEven ? red : white,
      );
    }
    c
      ..drawRRect(
        RRect.fromLTRBR(1, -6, 13, 6, const Radius.circular(2)),
        Paint()..color = tone.on(const Color(0xFF4A4358)),
      )
      ..restore();
  }
}

/// A guest, who walks when their place changes, with a tag over their head.
class _Walker extends StatelessWidget {
  const _Walker({
    super.key,
    required this.visitor,
    required this.tone,
    required this.x,
    required this.floor,
    required this.height,
    required this.tag,
    this.holds = false,
    this.raised = false,
    this.away = false,
  });
  final Visitor visitor;
  final SkyTone tone;
  final double x;
  final double floor;
  final double height;

  /// When they are due, or that they are going home. Null while they are inside.
  final String? tag;

  /// Whether they have the pass in hand.
  final bool holds;
  final bool raised;

  /// Whether they have turned their back to the gate, on the way home.
  final bool away;

  static const _width = 88.0;

  @override
  Widget build(BuildContext context) {
    final look = GuestLook.of(visitor);
    return TweenAnimationBuilder<(double, double, double)>(
      tween: _PlaceTween((x, floor, height)),
      duration: context.motion(const Duration(milliseconds: 1500)),
      curve: Curves.easeInOut,
      builder: (context, at, card) {
        final (x, floor, height) = at;
        final moving = (x - this.x).abs() > .5;
        return Positioned(
          left: x - _width / 2,
          top: floor - height - 52,
          width: _width,
          height: height + 56,
          child: Press(
            onTap: () => context.openLink(AppLink(LinkKind.visitor, visitor.id)),
            label: '${visitor.name}, ${visitor.purpose}. ${tag ?? 'Inside'}',
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: LivePaint(of: (tone, x, height, holds, away, visitor.id), (
                    canvas,
                    size,
                    time,
                  ) {
                    final feet = Offset(size.width / 2, size.height - 4);
                    canvas.drawOval(
                      Rect.fromCenter(center: feet, width: height * .42, height: 7),
                      Paint()..color = const Color(0x2A120C20),
                    );
                    paintWalker(
                      canvas,
                      feet,
                      height,
                      tone,
                      wear: look.wear,
                      skin: look.skin,
                      hair: look.hair,
                      bag: look.bag,
                      phase: moving ? x / 15 : math.sin(time * 1.1 + visitor.name.length) * .05,
                      right: away,
                    );
                    if (holds) {
                      _paintPass(
                        canvas,
                        feet + Offset(-height * .2, -height * .52 + math.sin(time * 2) * .8),
                        height,
                      );
                    }
                  }),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: height + (raised ? 31 : 9),
                  child: Center(child: card),
                ),
              ],
            ),
          ),
        );
      },
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Paper.lilac.of(context),
          borderRadius: BorderRadius.circular(5),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  visitor.short,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.small.weight(700).copyWith(height: 1.1).tint(Hues.slipInk),
                ),
                if (tag != null)
                  Text(
                    tag!,
                    maxLines: 1,
                    style: T.tiny.copyWith(height: 1.15).tint(Hues.slipInkSoft),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _paintPass(Canvas canvas, Offset at, double h) {
    canvas
      ..drawLine(
        at + Offset(h * .17, -h * .14),
        at + Offset(h * .03, 0),
        Paint()
          ..color = tone.on(GuestLook.of(visitor).skin)
          ..strokeWidth = h * .07
          ..strokeCap = StrokeCap.round,
      )
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(-.16)
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: h * .17, height: h * .22),
          const Radius.circular(2),
        ),
        Paint()..color = Paper.lilac.day,
      )
      ..drawRect(
        Rect.fromCenter(center: Offset(0, -h * .04), width: h * .11, height: 1.6),
        Paint()..color = Hues.slipInk,
      )
      ..drawRect(
        Rect.fromCenter(center: Offset(0, h * .02), width: h * .11, height: 1.2),
        Paint()..color = Hues.slipInkSoft,
      )
      ..restore();
  }
}

class _PlaceTween extends Tween<(double, double, double)> {
  _PlaceTween((double, double, double) end) : super(end: end);

  @override
  (double, double, double) lerp(double t) {
    final (a, b) = (begin!, end!);
    double mix(double x, double y) => x + (y - x) * t;
    return (mix(a.$1, b.$1), mix(a.$2, b.$2), mix(a.$3, b.$3));
  }
}
