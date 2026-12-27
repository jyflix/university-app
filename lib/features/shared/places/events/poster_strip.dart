import '../../../../core/core.dart';
import 'poster.dart';

/// What is on, as a row of posters on the Campus tab.
class PosterStrip extends StatelessWidget {
  const PosterStrip({super.key});

  static const _width = 164.0;

  @override
  Widget build(BuildContext context) {
    final events = context.watch<BoardStore>().upcoming;
    final now = context.watchNow();
    final me = context.me;
    final h = context.hues;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHead(
          'What is on',
          action: events.isEmpty ? null : 'See all',
          onAction: () => context.openLink(const AppLink(LinkKind.event)),
        ),
        const SizedBox(height: 4),
        if (events.isEmpty)
          Text(
            'Nothing is planned. Posters go up here when something is.',
            style: T.body.tint(h.inkSoft),
          )
        else
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (i, e) in events.indexed)
                  Padding(
                    padding: EdgeInsets.only(left: i == 0 ? 0 : 16),
                    child: Appear(
                      index: i.clamp(0, 3),
                      from: const Offset(34, 0),
                      child: Press(
                        onTap: () => context.openLink(AppLink(LinkKind.event, e.id)),
                        tilt: true,
                        child: SizedBox(
                          width: _width,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              PosterHero(id: e.id, child: Poster(e, lift: .4)),
                              const SizedBox(height: 11),
                              ExcludeSemantics(
                                child: Text(Fmt.dayTime(e.start, now), style: T.label),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                e.going.contains(me.id)
                                    ? 'You are going'
                                    : (e.full
                                          ? 'Full'
                                          : '${Fmt.plural(e.seats - e.count, 'seat')} left'),
                                style: T.small.tint(
                                  e.going.contains(me.id) ? h.bloomText : h.inkSoft,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
