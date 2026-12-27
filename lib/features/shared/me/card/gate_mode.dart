import 'dart:math' as math;

import '../../../../core/core.dart';

/// The card as the guard wants to see it: white, bright, the code as large as
/// it goes. The time runs and petals fall, so that a photograph of it is easy
/// to tell from the real thing. With motion turned down there are no petals,
/// only the time.
class GateMode extends StatelessWidget {
  const GateMode(this.person, {super.key, required this.onDone});
  final Person person;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final look = RoleLook.of(person.role);
    final now = context.watchNow();
    final media = MediaQuery.of(context);
    return Stack(
      children: [
        // Petals that lie still would only cover the number.
        if (!context.calm)
          Positioned.fill(child: PetalDrift(flower: look.flower, count: 12, size: 14)),
        Padding(
          padding: EdgeInsets.fromLTRB(
            Gap.page,
            media.padding.top + 14,
            Gap.page,
            math.max(16, media.padding.bottom),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  FaceAvatar.of(person, size: 60, back: look.field),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          person.styled,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: T.title.size(23).tint(Hues.slipInk),
                        ),
                        Text(
                          person.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: T.small.tint(Hues.slipInkSoft),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) => Center(
                    // Opaque, so no petal can fall through the code.
                    child: ColoredBox(
                      color: Colors.white,
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: CodeSquare(
                          person.cardNo,
                          size: math.min(box.maxWidth - 24, box.maxHeight) - 16,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              FittedBox(
                child: Text(person.cardNo, style: T.figureLarge.size(50).tint(Hues.slipInk)),
              ),
              const SizedBox(height: 8),
              Text(
                'It is ${Fmt.time(now)} at ${University.mainGate}. ${context.calm ? 'A picture would show another time.' : 'Moving petals mean this is live, not a picture.'}',
                textAlign: TextAlign.center,
                style: T.body.tint(Hues.slipInkSoft),
              ),
              const SizedBox(height: 18),
              CampusButton('Clip it back on', icon: Icons.link_rounded, onTap: onDone),
            ],
          ),
        ),
      ],
    );
  }
}
