import 'package:material_ui/material_ui.dart';

import '../blossom/blossom.dart';
import '../campus/outpass.dart';
import '../campus/people.dart';
import '../campus/store.dart';
import '../design/role_look.dart';
import '../design/theme.dart';
import '../design/type.dart';
import '../face/face_avatar.dart';
import '../fmt.dart';
import '../motion/motion.dart';

/// One person a slip passes through.
class Hand {
  const Hand(this.who, this.verb, this.at, {bool? done, this.stopped = false})
    : done = done ?? at != null;
  final Person who;

  /// What they do to it: `Signs`, `Stamps`, `Opens the gate`.
  final String verb;

  /// When they did it, if anyone wrote it down.
  final DateTime? at;

  /// Whether they did it. Unless it is given, this is true when there is a time.
  final bool done;

  /// Whether the slip ended with this person, because they declined it.
  final bool stopped;
}

/// The people a slip passes through, left to right, joined by a thread. A
/// flower waits at whoever has it now.
class Hands extends StatelessWidget {
  const Hands(this.hands, {super.key});
  final List<Hand> hands;

  /// The people an outpass passes through: student, guardian, warden and guard.
  /// The guardian is left out when there is none on file, or when the warden has
  /// decided without them.
  factory Hands.outpass(BuildContext context, Outpass p) {
    final people = context.campus.people;
    final who = people.byId(p.studentId);
    final guardian = people.find(who.guardianId);
    final declinedBy = p.status == PassStatus.declined ? p.declinedBy : null;
    return Hands([
      Hand(who, 'Asked', p.requestedAt),
      // An urgent slip may have gone to the warden without a signature.
      if (guardian != null &&
          (p.consentAt != null || p.approvedAt == null && declinedBy != Role.warden))
        Hand(
          guardian,
          declinedBy == Role.guardian ? 'Declined' : (p.consentAt == null ? 'Signs' : 'Signed'),
          p.consentAt,
          stopped: declinedBy == Role.guardian,
        ),
      Hand(
        people.persona(Role.warden),
        declinedBy == Role.warden ? 'Declined' : (p.approvedAt == null ? 'Stamps' : 'Stamped'),
        p.approvedAt,
        stopped: declinedBy == Role.warden,
      ),
      Hand(
        people.persona(Role.security),
        p.outAt == null ? 'Opens the gate' : 'Opened the gate',
        p.outAt,
      ),
    ]);
  }

  int get _done {
    var n = 0;
    while (n < hands.length && hands[n].done) {
      n++;
    }
    return n;
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues, now = context.watchNow();
    final done = _done;
    final stopped = hands.any((x) => x.stopped);
    const face = 46.0;
    return LayoutBuilder(
      builder: (context, box) {
        final slot = box.maxWidth / hands.length;
        // The thread runs to whoever holds the slip now.
        final reach = (done.clamp(1, hands.length) - (done >= hands.length ? 1 : 0)).toDouble();
        return TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: reach),
          duration: context.motion(const Duration(milliseconds: 900)),
          curve: Moves.inOut,
          builder: (context, at, _) => Stack(
            children: [
              Positioned(
                left: slot / 2,
                right: slot / 2,
                top: 13 + face / 2 - 1.5,
                child: SizedBox(
                  height: 3,
                  child: CustomPaint(
                    painter: _ThreadPainter(
                      hands.length < 2 ? 0 : at / (hands.length - 1),
                      stopped ? h.bad : h.bloom,
                      h.line,
                    ),
                  ),
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (i, x) in hands.indexed)
                    Expanded(
                      child: Semantics(
                        label:
                            '${x.who.first}: ${x.verb}${x.at == null ? '' : '${sameDay(x.at!, now) ? '' : ' ${Fmt.onDay(x.at!, now)}'} at ${Fmt.time(x.at!)}'}',
                        child: ExcludeSemantics(
                          child: Column(
                            children: [
                              const SizedBox(height: 9),
                              Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  AnimatedContainer(
                                    duration: context.motion(Moves.brisk),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: h.ground,
                                      border: Border.all(width: 4, color: h.ground),
                                    ),
                                    child: AnimatedOpacity(
                                      duration: context.motion(Moves.brisk),
                                      opacity: at >= i - .05 ? 1 : .42,
                                      child: FaceAvatar.of(x.who, size: face),
                                    ),
                                  ),
                                  if (x.stopped)
                                    Positioned(
                                      right: -2,
                                      bottom: -2,
                                      child: _Mark(
                                        Icons.close_rounded,
                                        h.bad,
                                        h.dark ? h.ground : Colors.white,
                                      ),
                                    )
                                  else if (x.done && at >= i - .05)
                                    Positioned(
                                      right: -2,
                                      bottom: -2,
                                      child: _Mark(
                                        Icons.check_rounded,
                                        h.good,
                                        h.dark ? h.ground : Colors.white,
                                      ),
                                    )
                                  else if (i == done && !stopped)
                                    Positioned(
                                      right: -7,
                                      bottom: -7,
                                      child: Blossom(
                                        RoleLook.of(x.who.role).flower,
                                        size: 28,
                                        bloomIn: true,
                                        sway: true,
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 7),
                              Text(
                                x.who.first,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: T.small.weight(620).tint(h.ink),
                              ),
                              Text(
                                x.at == null
                                    ? x.verb
                                    : [
                                        if (!sameDay(x.at!, now))
                                          Fmt.day(x.at!, now) == 'Yesterday'
                                              ? 'Yesterday'
                                              : Fmt.dayMonth(x.at!),
                                        Fmt.time(x.at!),
                                      ].join('\n'),
                                maxLines: 2,
                                textAlign: TextAlign.center,
                                overflow: TextOverflow.ellipsis,
                                style: T.tiny.tint(x.stopped ? h.bad : h.inkSoft),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Mark extends StatelessWidget {
  const _Mark(this.icon, this.fill, this.ink);
  final IconData icon;
  final Color fill;
  final Color ink;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: context.motion(const Duration(milliseconds: 420)),
    curve: Moves.bouncy,
    builder: (_, t, child) => Transform.scale(scale: t, child: child),
    child: Container(
      width: 21,
      height: 21,
      decoration: BoxDecoration(
        color: fill,
        shape: BoxShape.circle,
        border: Border.all(color: context.hues.ground, width: 2),
      ),
      child: Icon(icon, size: 13, color: ink),
    ),
  );
}

class _ThreadPainter extends CustomPainter {
  _ThreadPainter(this.t, this.color, this.rest);
  final double t;
  final Color color;
  final Color rest;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..color = rest;
    final y = size.height / 2;
    for (var x = 0.0; x < size.width; x += 8) {
      canvas.drawLine(Offset(x, y), Offset(x + 3, y), p);
    }
    if (t > 0) {
      canvas.drawLine(Offset(0, y), Offset(size.width * t.clamp(0, 1), y), p..color = color);
    }
  }

  @override
  bool shouldRepaint(_ThreadPainter old) => old.t != t || old.color != color || old.rest != rest;
}
