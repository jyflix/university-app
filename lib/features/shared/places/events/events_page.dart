import 'dart:math' as math;

import '../../../../core/core.dart';
import '../notices/notice_sheet.dart';
import 'event_form.dart';
import 'poster.dart';

/// Opens the form for a poster, and the poster once it hangs.
Future<void> putUpPoster(BuildContext sheet) async {
  final page = Navigator.of(sheet).context;
  final id = await sheet.pushPaper<String>(const EventForm(), paper: Paper.lilac);
  if (id != null && page.mounted) page.openLink(AppLink(LinkKind.event, id));
}

/// Everything that is on, as posters to flick through.
class EventsPage extends StatefulWidget {
  const EventsPage({super.key});

  @override
  State<EventsPage> createState() => _EventsPageState();
}

class _EventsPageState extends State<EventsPage> {
  PageController? _pages;
  double _share = 0;
  int _at = 0;

  @override
  void dispose() {
    _pages?.dispose();
    super.dispose();
  }

  /// The poster takes what the screen can spare, with its neighbours showing.
  PageController _controller(double share) {
    if (_pages != null && share == _share) return _pages!;
    _pages?.dispose();
    _share = share;
    return _pages = PageController(viewportFraction: share, initialPage: _at);
  }

  double get _place =>
      _pages!.hasClients && _pages!.position.haveDimensions ? _pages!.page! : _at.toDouble();

  @override
  Widget build(BuildContext context) {
    final events = context.watch<BoardStore>().upcoming;
    final now = context.watchNow();
    final h = context.hues;
    final footer = mayPin.contains(context.me.role)
        ? Builder(
            builder: (button) => CampusButton(
              'Put up a poster',
              icon: Icons.local_activity_rounded,
              onTap: () => putUpPoster(button),
            ),
          )
        : null;
    if (events.isEmpty) {
      return CampusPage(
        title: 'What is on',
        footer: footer,
        children: const [
          EmptyState(
            title: 'No posters up',
            line: 'Clubs and departments put theirs here. Check again tomorrow.',
          ),
        ],
      );
    }
    final size = MediaQuery.sizeOf(context);
    final wide = math.min(size.width * .74, (size.height * .56) * .75);
    final pages = _controller((wide + 18) / size.width);
    final e = events[_at.clamp(0, events.length - 1)];
    return CampusPage(
      title: 'What is on',
      footer: footer,
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: SizedBox(
              height: wide / .75 + 34,
              child: PageView.builder(
                controller: pages,
                clipBehavior: Clip.none,
                physics: const BouncingScrollPhysics(),
                onPageChanged: (i) {
                  Buzz.tick(context);
                  setState(() => _at = i);
                },
                itemCount: events.length,
                itemBuilder: (context, i) => AnimatedBuilder(
                  animation: pages,
                  builder: (context, _) {
                    final away = i - _place;
                    return Center(
                      child: Tilted(
                        away: away,
                        child: Press(
                          onTap: () => i == _at
                              ? context.openLink(AppLink(LinkKind.event, events[i].id))
                              : pages.animateToPage(
                                  i,
                                  duration: context.motion(Moves.brisk),
                                  curve: Moves.ease,
                                ),
                          child: SizedBox(
                            width: wide,
                            child: PosterHero(
                              id: events[i].id,
                              child: Poster(
                                events[i],
                                shift: away.clamp(-1, 1),
                                lift: 1 - away.abs().clamp(0, 1) * .6,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.page),
          sliver: GlideList(
            children: [
              Swap(
                child: Column(
                  key: ValueKey(e.id),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 4),
                    Text('${Fmt.dayTime(e.start, now)}, ${e.place}', style: T.lead),
                    const SizedBox(height: 4),
                    Text(e.about, style: T.body.tint(h.inkSoft)),
                  ],
                ),
              ),
              const SectionHead('By day'),
              for (final (i, e) in events.indexed)
                CampusRow(
                  key: ValueKey(e.id),
                  leading: SizedBox(
                    width: 44,
                    child: Column(
                      children: [
                        Text(Fmt.weekdayShort(e.start), style: T.tiny.tint(h.inkSoft)),
                        Text('${e.start.day}', style: T.figure.size(24)),
                      ],
                    ),
                  ),
                  title: e.title,
                  sub: '${Fmt.time(e.start)}, ${e.place}',
                  trailing: e.going.contains(context.me.id)
                      ? const Pill('Going', tone: PillTone.good, icon: Icons.check_rounded)
                      : (e.full ? const Pill('Full') : null),
                  onTap: () => context.openLink(AppLink(LinkKind.event, e.id)),
                  rule: i < events.length - 1,
                ),
            ],
          ),
        ),
      ],
    );
  }
}
