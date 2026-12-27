import '../core.dart';

/// The white letter that offers somebody a place. The admissions desk signs it,
/// the registrar seals it.
class OfferLetter extends StatelessWidget {
  const OfferLetter(
    this.a, {
    super.key,
    required this.signed,
    required this.sealed,
    this.onSigned,
    this.seal,
    this.falls = true,
  });
  final Applicant a;
  final bool signed;
  final bool sealed;
  final VoidCallback? onSigned;

  /// The key of the place for the seal, so that a page where the seal is pressed
  /// can find it.
  final Key? seal;

  /// Whether the seal comes down on the paper by itself. False where a press
  /// does that: then the seal is simply there.
  final bool falls;

  @override
  Widget build(BuildContext context) {
    final desk = context.campus.people.persona(Role.admissions);
    final programme = context.campus.admissions.programme(a.programmeId);
    final body = T.body.size(16).tint(Hues.slipInk);
    return Slip(
      paper: Paper.white,
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(University.name, style: T.heading.size(20).width(112).tint(Hues.slipInk)),
          Text(
            'Admissions, Clock Tower, ${University.town}',
            style: T.small.tint(Hues.slipInkSoft),
          ),
          const SizedBox(height: 26),
          Text('Dear ${a.name.split(' ').first},', style: body),
          const SizedBox(height: 12),
          Text('You have a place.', style: T.title.tint(Hues.slipInk)),
          const SizedBox(height: 10),
          Text(
            'It is in ${programme.name}. Your papers are in order, your entrance score is ${a.score}, and we would like to have you here.',
            style: body,
          ),
          const SizedBox(height: 12),
          Text(
            'The seat is kept for you until you answer. Say yes, and you get your admission number the same day.',
            style: body,
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: 124,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: 0,
                  bottom: 0,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Signature(desk.name, signed: signed, onDone: onSigned),
                      const SizedBox(width: 150, child: DottedRule()),
                      const SizedBox(height: 6),
                      Text(desk.name, style: T.label.tint(Hues.slipInk)),
                      Text('Admissions', style: T.small.tint(Hues.slipInkSoft)),
                    ],
                  ),
                ),
                Positioned(
                  right: 0,
                  bottom: 6,
                  child: KeyedSubtree(
                    key: seal,
                    child: _Seal(on: sealed, falls: falls),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The gold seal, pressed onto the paper from above.
class _Seal extends StatelessWidget {
  const _Seal({required this.on, required this.falls});
  final bool on, falls;

  @override
  Widget build(BuildContext context) => !falls
      ? (on ? const GoldSeal(size: 92) : const StampSpot('Seal', size: 92))
      : TweenAnimationBuilder<double>(
          tween: Tween(end: on ? 1 : 0),
          duration: context.motion(const Duration(milliseconds: 420)),
          curve: Curves.easeInCubic,
          onEnd: () => on && !context.calm ? Buzz.thud(context) : null,
          builder: (context, t, child) => t == 0
              ? StampSpot('Seal', size: 92, used: on)
              : Opacity(
                  opacity: (t * 3).clamp(0, 1),
                  child: Transform.scale(scale: 1 + (1 - t) * 1.1, child: child),
                ),
          child: const GoldSeal(size: 92),
        );
}
