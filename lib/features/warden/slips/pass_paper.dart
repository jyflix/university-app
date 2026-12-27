import '../../../core/core.dart';

/// The canary slip as it lies on the warden's desk: filled in, signed, and with
/// an empty ring for the stamp.
class PassPaper extends StatelessWidget {
  const PassPaper(this.pass, {super.key, this.wet = false, this.ring});
  final Outpass pass;

  /// Whether the stamp has only just come down, so that the ink still shines.
  final bool wet;

  /// The key of the empty ring. The page finds its place on the screen with it.
  final Key? ring;

  @override
  Widget build(BuildContext context) {
    final who = context.campus.people.byId(pass.studentId);
    final guardian = context.campus.people.find(who.guardianId);
    final now = context.watchNow();
    final stamped = pass.approvedAt != null;
    return Slip(
      paper: Paper.canary,
      padding: EdgeInsets.zero,
      child: ClipRect(
        child: Stack(
          children: [
            Padding(
              padding: Slip.small,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SlipHead(
                    title: 'Outpass',
                    number: pass.code,
                    issuer: '${University.hostel}, ${University.town}',
                  ),
                  const SizedBox(height: 14),
                  SlipField(
                    'Name and room',
                    '${who.name}, ${who.room ?? 'day scholar'}',
                    strong: true,
                  ),
                  const SizedBox(height: 8),
                  SlipField(pass.kind.label, '${pass.destination}. ${pass.reason}'),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: SlipField('Leaves', Fmt.dayTime(pass.leaveAt, now))),
                      const SizedBox(width: 18),
                      Expanded(child: SlipField('Back by', Fmt.dayTime(pass.backBy, now))),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (pass.ink case final ink? when pass.consentAt != null)
                              Semantics(
                                label: 'Signed by ${guardian?.name ?? 'a guardian'}',
                                child: InkMark(ink),
                              )
                            else
                              Signature(
                                guardian?.name ?? 'Guardian',
                                signed: pass.consentAt != null,
                              ),
                            const SizedBox(width: 136, child: DottedRule()),
                            const SizedBox(height: 3),
                            Text(
                              pass.consentAt == null
                                  ? 'Guardian, not signed'
                                  : 'Guardian, ${Fmt.dayIn(pass.consentAt!, now)}',
                              style: T.tiny.tint(Hues.slipInkSoft),
                            ),
                          ],
                        ),
                      ),
                      KeyedSubtree(
                        key: ring,
                        child: StampSpot('Warden’s stamp', size: 104, used: stamped),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            // The print is cut off at the edge of the paper.
            if (stamped)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomSingleChildLayout(
                    delegate: _PrintLayout(pass.stamp),
                    child: InkPrint(pass, wet: wet),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Puts the print where the stamp came down, or on the ring when the pass does
/// not say where that was.
class _PrintLayout extends SingleChildLayoutDelegate {
  const _PrintLayout(this.mark);
  final StampMark? mark;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) => const BoxConstraints();

  @override
  Offset getPositionForChild(Size size, Size child) => switch (mark) {
    final m? => Offset(size.width * m.x, size.height * m.y) - child.center(Offset.zero),
    null => Offset(size.width - child.width - 16, size.height - child.height - 14),
  };

  @override
  bool shouldRelayout(_PrintLayout old) => old.mark != mark;
}

/// The violet ink on a pass. Rubber never presses evenly: one side is paler,
/// and a few spots stay dry.
class InkPrint extends StatelessWidget {
  const InkPrint(this.pass, {super.key, this.wet = false});
  final Outpass pass;

  /// Whether the print has only just been made. Wet ink is brighter, then
  /// dries.
  final bool wet;

  @override
  Widget build(BuildContext context) {
    final turn = pass.stamp?.turn ?? -.2;
    final lean = Alignment(turn < 0 ? -1 : 1, -.6);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: wet ? 0 : 1, end: 1),
      duration: context.motion(const Duration(milliseconds: 1600)),
      builder: (_, dry, _) => ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (r) => LinearGradient(
          begin: lean,
          end: -lean,
          colors: const [Color(0xFFFFFFFF), Color(0xEEFFFFFF), Color(0xB4FFFFFF)],
          stops: const [0, .55, 1],
        ).createShader(r),
        child: CustomPaint(
          foregroundPainter: _DrySpots(stableHash(pass.id), Paper.canary.of(context)),
          child: RubberStamp.round(
            'APPROVED',
            rim: 'GULMOHAR UNIVERSITY HOSTELS',
            sub: Fmt.dayMonth(pass.approvedAt!).toUpperCase(),
            size: 104,
            angle: turn,
            color: Color.lerp(const Color(0xFF6B45E8), Hues.stampInk, dry)!,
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
      canvas.drawCircle(
        Offset(d.unit() * size.width, d.unit() * size.height),
        .5 + d.unit() * 1.1,
        p,
      );
    }
  }

  @override
  bool shouldRepaint(_DrySpots old) => old.seed != seed || old.paper != paper;
}
