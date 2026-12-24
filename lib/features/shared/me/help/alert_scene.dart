import 'dart:math' as math;

import '../../../../core/core.dart';

/// The way from the gate to somebody who needs help, and whoever is walking
/// it. After dark they carry a torch.
class AlertScene extends StatefulWidget {
  const AlertScene({super.key, required this.alert, required this.status, required this.hour});
  final SosAlert alert;
  final AlertStatus status;
  final double hour;

  @override
  State<AlertScene> createState() => _AlertSceneState();
}

class _AlertSceneState extends State<AlertScene> with SingleTickerProviderStateMixin {
  late final _walk = AnimationController(vsync: this);

  /// Longest the walk takes, in seconds.
  static const _way = 44;

  @override
  void initState() {
    super.initState();
    if (widget.status == AlertStatus.resolved) _walk.value = 1;
    if (widget.status == AlertStatus.responding) {
      _walk.value = (context.campus.clock.now.difference(widget.alert.at).inSeconds / _way).clamp(.06, .84);
      WidgetsBinding.instance.addPostFrameCallback((_) => _setOut());
    }
  }

  @override
  void didUpdateWidget(AlertScene old) {
    super.didUpdateWidget(old);
    if (old.status == widget.status) return;
    if (widget.status == AlertStatus.responding) _setOut();
    if (widget.status == AlertStatus.resolved) {
      context.calm || old.status == AlertStatus.open ? _walk.value = 1 : _walk.animateTo(1, duration: const Duration(milliseconds: 1400), curve: Curves.easeOut);
    }
  }

  void _setOut() {
    if (!mounted) return;
    if (context.calm) {
      _walk.value = .5;
    } else {
      _walk.animateTo(.86, duration: Duration(milliseconds: ((.86 - _walk.value) * _way * 1000).round()));
    }
  }

  @override
  void dispose() {
    _walk.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final people = context.campus.people;
    final who = people.byId(widget.alert.personId);
    final helper = switch (widget.alert.responderId) { final id? => people.byId(id), _ => people.persona(Role.security) };
    final place = University.places.where((p) => p.name == widget.alert.place).firstOrNull;
    return LayoutBuilder(builder: (context, box) {
      final size = box.biggest;
      final ground = size.height - 44;
      const small = 46.0;
      Widget pin(Person p, double x, double y, {bool calling = false}) => Positioned(
            left: x - 30,
            top: y - 74,
            width: 60,
            height: 74,
            child: CustomPaint(
              painter: _PinPainter(calling, Ambient.of(context)),
              child: Align(alignment: const Alignment(0, -.52), child: FaceAvatar.of(p, size: small)),
            ),
          );
      return ExcludeSemantics(
        child: AnimatedBuilder(
          animation: _walk,
          builder: (context, _) {
            final at = size.width * .16 + (size.width * .56 - size.width * .16) * _walk.value;
            final there = size.width * .71;
            return Stack(clipBehavior: Clip.none, children: [
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _WayPainter(
                      hour: widget.hour,
                      dim: context.hues.dark ? .22 : 0,
                      kind: place?.kind ?? PlaceKind.academic,
                      status: widget.status,
                      at: at,
                      there: there,
                      ground: ground,
                      wear: RoleLook.of(helper.role).bloom,
                      caller: RoleLook.of(who.role).bloom,
                      time: Ambient.of(context),
                    ),
                  ),
                ),
              ),
              pin(who, there, ground - 50, calling: widget.status != AlertStatus.resolved),
              pin(helper, at, ground - 50),
            ]);
          },
        ),
      );
    });
  }
}

class _WayPainter extends CustomPainter {
  _WayPainter({required this.hour, required this.dim, required this.kind, required this.status, required this.at, required this.there, required this.ground, required this.wear, required this.caller, required this.time}) : super(repaint: time);
  final double hour;
  final double dim;
  final PlaceKind kind;
  final AlertStatus status;
  final double at;
  final double there;
  final double ground;
  final Color wear;
  final Color caller;
  final ValueNotifier<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    final tone = SkyTone.at(hour, dim: dim);
    final t = time.value;
    final w = size.width;
    paintHills(canvas, size, tone, y: ground - 34, seed: 4, layers: 2);
    canvas.drawRect(Rect.fromLTRB(0, ground - 6, w, size.height), Paint()..color = tone.on(const Color(0xFF5E9C57)));
    canvas.drawRect(Rect.fromLTRB(0, ground - 3, w, ground + 9), Paint()..color = tone.on(const Color(0xFFD9BE98)));

    // The place on the right.
    final wall = switch (kind) {
      PlaceKind.hostel => const Color(0xFFB9A7E0),
      PlaceKind.food => const Color(0xFFF1B25F),
      PlaceKind.clinic => const Color(0xFF9ED3BC),
      PlaceKind.library => const Color(0xFFE9C98A),
      PlaceKind.hall => const Color(0xFFD98BA0),
      _ => const Color(0xFFE79A86),
    };
    if (kind == PlaceKind.sport) {
      paintTree(canvas, Offset(w * .9, ground - 4), 78, tone, seed: 4);
      paintTree(canvas, Offset(w * .8, ground - 4), 56, tone, seed: 6);
    } else if (kind == PlaceKind.office) {
      paintClockTower(canvas, Offset(w * .89, ground - 4), 128, tone, hour: hour);
    } else {
      paintBlock(canvas, Rect.fromLTRB(w * .755, ground - 96, w * 1.06, ground - 3), tone, Block(wall: wall, floors: 3, bays: 4, arches: true, seed: 5, lit: .8), time: t);
    }

    // Banyan Gate on the left: two posts, a beam, and a lamp on each.
    final stone = Paint()..color = tone.on(const Color(0xFFE9B08A));
    final beam = Paint()..color = tone.on(const Color(0xFFB4533A));
    canvas
      ..drawRect(Rect.fromLTWH(8, ground - 74, 13, 72), stone)
      ..drawRect(Rect.fromLTWH(w * .16 + 22, ground - 74, 13, 72), stone)
      ..drawRRect(RRect.fromLTRBR(2, ground - 86, w * .16 + 41, ground - 70, const Radius.circular(4)), beam);
    paintLamp(canvas, Offset(w * .36, ground - 2), 62, tone);
    paintGulmohar(canvas, Offset(w * .5, ground - 4), 74, tone, time: t, seed: 7);

    final walking = status == AlertStatus.responding;
    if (tone.night > .25 && walking) {
      // A torch, pointing where they are going.
      final beamLight = Paint()..color = const Color(0xFFFFF1C2).withValues(alpha: .3 * tone.night);
      canvas.drawPath(
          Path()
            ..moveTo(at + 8, ground - 22)
            ..lineTo(at + 92, ground - 12)
            ..lineTo(at + 92, ground + 9)
            ..lineTo(at + 30, ground + 9)
            ..close(),
          beamLight);
    }
    paintWalker(canvas, Offset(at, ground + 3), 46, tone, wear: wear, phase: walking ? t * 1.9 : 0);
    paintWalker(canvas, Offset(there, ground + 3), 46, tone, wear: caller, phase: 0, right: false);

    if (status == AlertStatus.resolved) {
      final d = Dice(9);
      final p = Paint();
      for (var i = 0; i < 16; i++) {
        final f = (t * (.07 + d.unit() * .05) + d.unit()) % 1;
        p.color = const Color(0xFFE5391C).withValues(alpha: math.sin(f * math.pi));
        final c = Offset(w * (.3 + d.unit() * .5) + math.sin(t + i) * 9, ground - 130 + 134 * f);
        canvas
          ..save()
          ..translate(c.dx, c.dy)
          ..rotate(t + i)
          ..drawOval(const Rect.fromLTWH(-4, -2.4, 8, 4.8), p)
          ..restore();
      }
    }
  }

  @override
  bool shouldRepaint(_WayPainter old) => old.hour != hour || old.dim != dim || old.kind != kind || old.status != status || old.at != at || old.ground != ground;
}

/// A drop-shaped holder for a face, pointing at whoever it belongs to. Rings
/// run out of it while they are calling for help.
class _PinPainter extends CustomPainter {
  _PinPainter(this.calling, this.time) : super(repaint: calling ? time : null);
  final bool calling;
  final ValueNotifier<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, 29);
    if (calling) {
      for (var i = 0; i < 2; i++) {
        final f = (time.value * .7 + i / 2) % 1;
        canvas.drawCircle(
            c,
            27 + 26 * f,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 4 * (1 - f) + .5
              ..color = const Color(0xFFFF4A3A).withValues(alpha: .8 * (1 - f)));
      }
    }
    final tip = Path()
      ..moveTo(c.dx - 11, c.dy + 22)
      ..quadraticBezierTo(c.dx - 2, c.dy + 32, c.dx, c.dy + 41)
      ..quadraticBezierTo(c.dx + 2, c.dy + 32, c.dx + 11, c.dy + 22)
      ..close();
    final fill = Paint()..color = calling ? const Color(0xFFC4231A) : Colors.white;
    canvas
      ..drawCircle(c, 27, fill)
      ..drawPath(tip, fill);
  }

  @override
  bool shouldRepaint(_PinPainter old) => old.calling != calling;
}
