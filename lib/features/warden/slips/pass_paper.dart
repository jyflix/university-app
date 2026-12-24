import '../../../core/core.dart';

/// The canary slip as it lies on the warden's desk: filled in, signed, and with
/// an empty ring for the stamp. [prints] is what has been stamped on it.
class PassPaper extends StatelessWidget {
  const PassPaper(this.pass, {super.key, this.prints = const [], required this.stamped, this.ring});
  final Outpass pass;

  /// Laid over the slip and cut off at its edge.
  final List<Widget> prints;
  final bool stamped;

  /// On the ring, to find it from outside.
  final Key? ring;

  @override
  Widget build(BuildContext context) {
    final who = context.campus.people.byId(pass.studentId);
    final guardian = context.campus.people.find(who.guardianId);
    final now = context.watchNow();
    return Slip(
      paper: Paper.canary,
      padding: EdgeInsets.zero,
      child: ClipRect(
        child: Stack(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SlipHead(title: 'Outpass', number: pass.code, issuer: '${University.hostel}, ${University.town}'),
              const SizedBox(height: 14),
              SlipField('Name and room', '${who.name}, ${who.room ?? 'day scholar'}', strong: true),
              const SizedBox(height: 8),
              SlipField(pass.kind.label, '${pass.destination}. ${pass.reason}'),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: SlipField('Leaves', Fmt.dayTime(pass.leaveAt, now))),
                const SizedBox(width: 18),
                Expanded(child: SlipField('Back by', Fmt.dayTime(pass.backBy, now))),
              ]),
              const SizedBox(height: 10),
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (pass.ink case final ink? when pass.consentAt != null)
                      Semantics(label: 'Signed by ${guardian?.name ?? 'a guardian'}', child: InkMark(ink))
                    else
                      Signature(guardian?.name ?? 'Guardian', signed: pass.consentAt != null),
                    const SizedBox(width: 136, child: DottedRule()),
                    const SizedBox(height: 3),
                    Text(pass.consentAt == null ? 'Guardian, not signed' : 'Guardian, ${Fmt.dayIn(pass.consentAt!, now)}', style: T.tiny.tint(Hues.slipInkSoft)),
                  ]),
                ),
                KeyedSubtree(key: ring, child: StampSpot('Warden’s stamp', size: 104, used: stamped)),
              ]),
            ]),
          ),
          ...prints,
        ]),
      ),
    );
  }
}

/// One impression of the stamp: where its middle hit the slip, and how the
/// stamp was turned.
@immutable
class Print {
  const Print(this.at, this.angle);
  final Offset at;
  final double angle;

  static const size = 104.0;

  /// The prints made since the app started, so that a slip opened again looks
  /// the way it was stamped.
  static final _made = <String, (DateTime, Print)>{};

  static void keep(Outpass pass, Print print) => _made[pass.id] = (pass.approvedAt!, print);

  static Print? of(Outpass pass) => switch (_made[pass.id]) {
        (final at, final print) when at == pass.approvedAt => print,
        _ => null,
      };
}

/// The violet ink of one impression. Rubber never presses evenly: one side is
/// paler, and a few spots stay dry.
class InkPrint extends StatelessWidget {
  const InkPrint(this.print, {super.key, required this.date, required this.seed, this.fresh = false});
  final Print print;
  final DateTime date;
  final int seed;

  /// Just made. Wet ink shines, then dries.
  final bool fresh;

  @override
  Widget build(BuildContext context) {
    final lean = Alignment(print.angle < 0 ? -1 : 1, -.6);
    return Positioned(
      left: print.at.dx - Print.size / 2,
      top: print.at.dy - Print.size / 2,
      child: IgnorePointer(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: fresh ? 0 : 1, end: 1),
          duration: context.motion(const Duration(milliseconds: 1600)),
          builder: (_, dry, _) => ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (r) => LinearGradient(begin: lean, end: -lean, colors: const [Color(0xFFFFFFFF), Color(0xEEFFFFFF), Color(0xB4FFFFFF)], stops: const [0, .55, 1]).createShader(r),
            child: CustomPaint(
              foregroundPainter: _DrySpots(seed, Paper.canary.of(context)),
              child: RubberStamp.round('APPROVED', rim: 'GULMOHAR UNIVERSITY HOSTELS', sub: Fmt.dayMonth(date).toUpperCase(), size: Print.size, angle: print.angle, color: Color.lerp(const Color(0xFF6B45E8), Hues.stampInk, dry)!),
            ),
          ),
        ),
      ),
    );
  }
}

class _DrySpots extends CustomPainter {
  const _DrySpots(this.seed, this.paper);
  final int seed;
  final Color paper;

  @override
  void paint(Canvas canvas, Size size) {
    final d = Dice(seed), p = Paint()..color = paper.withValues(alpha: .8);
    for (var i = 0; i < 26; i++) {
      canvas.drawCircle(Offset(d.unit() * size.width, d.unit() * size.height), .5 + d.unit() * 1.1, p);
    }
  }

  @override
  bool shouldRepaint(_DrySpots old) => old.seed != seed || old.paper != paper;
}
