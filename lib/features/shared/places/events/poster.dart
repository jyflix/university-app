import 'dart:math' as math;

import '../../../../core/core.dart';
import 'poster_art.dart';

/// An event as a printed poster: one picture, one very large title, and the
/// small print. It fills the width it is given and is a third taller than wide.
class Poster extends StatelessWidget {
  const Poster(this.event, {super.key, this.shift = 0, this.lift = 1});
  final CampusEvent event;

  /// Slides the layers of the picture while the poster is tilted, -1 to 1.
  final double shift;

  /// How far the poster stands off the page, which sets its shadow. 1 is the
  /// usual height.
  final double lift;

  @override
  Widget build(BuildContext context) {
    final motif = Motif.of(event);
    final now = context.watchNow();
    return Semantics(
      label: '${event.title}, ${Fmt.dayTime(event.start, now)}, ${event.place}',
      child: ExcludeSemantics(
        child: AspectRatio(
          aspectRatio: posterSize.aspectRatio,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF160E22).withValues(alpha: .13 + .08 * lift),
                  blurRadius: 8 + 16 * lift,
                  offset: Offset(0, 3 + 8 * lift),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: FittedBox(
                child: MediaQuery.withNoTextScaling(
                  child: SizedBox.fromSize(
                    size: posterSize,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: RepaintBoundary(
                            child: CustomPaint(
                              painter: PosterArt(motif, Ambient.of(context), shift: shift),
                            ),
                          ),
                        ),
                        Positioned.fromRect(rect: motif.title, child: _Title(event, motif)),
                        Positioned(
                          left: 20,
                          right: 20,
                          bottom: 14,
                          child: _SmallPrint(event, motif),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The part of a title after its colon, beginning with a capital, or the whole
/// title when it has no colon.
String mainTitle(String title) {
  final main = title.contains(': ') ? title.substring(title.indexOf(': ') + 2) : title;
  return main[0].toUpperCase() + main.substring(1);
}

/// The title in the largest letters that fit, with anything before a colon set
/// small above it.
class _Title extends StatelessWidget {
  const _Title(this.event, this.motif);
  final CampusEvent event;
  final Motif motif;

  @override
  Widget build(BuildContext context) {
    final cut = event.title.indexOf(': ');
    final lead = cut < 0 ? event.host : event.title.substring(0, cut);
    final main = mainTitle(event.title);
    final low = motif.title.top > 150;
    return Column(
      mainAxisAlignment: low ? MainAxisAlignment.end : MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          lead,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: T.label.size(16).weight(640).tint(motif.ink),
        ),
        const SizedBox(height: 5),
        Text(
          main,
          style: _fit(main, Size(motif.title.width, motif.title.height - 26)).tint(motif.ink),
        ),
      ],
    );
  }

  static final Map<String, TextStyle> _found = {};

  static TextStyle _fit(String text, Size box) => _found.putIfAbsent('$text ${box.width}', () {
    for (var size = 86.0; size > 24; size -= 2) {
      final style = T.style(size, 780, width: 104, height: .92, track: -size * .02);
      final p = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
      );
      p.layout();
      // No word may be broken.
      final word = p.minIntrinsicWidth;
      p.layout(maxWidth: box.width);
      final fits = word <= box.width && p.height <= box.height;
      p.dispose();
      if (fits) return style;
    }
    return T.style(24, 760, height: .96);
  });
}

class _SmallPrint extends StatelessWidget {
  const _SmallPrint(this.event, this.motif);
  final CampusEvent event;
  final Motif motif;

  @override
  Widget build(BuildContext context) {
    final ink = motif == Motif.cricket ? const Color(0xFFFFF1DC) : motif.ink;
    final style = T.printed.size(14.5).tint(ink);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text('${Fmt.date(event.start)}, ${Fmt.time(event.start)}', style: style),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            event.place,
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
      ],
    );
  }
}

/// Lets a small poster grow into the large one.
class PosterHero extends StatelessWidget {
  const PosterHero({super.key, required this.id, required this.child});
  final String id;
  final Widget child;

  @override
  Widget build(BuildContext context) => Hero(
    tag: 'poster-$id',
    transitionOnUserGestures: context.heroesFollow,
    child: Material(type: MaterialType.transparency, child: child),
  );
}

/// Tilts a poster as it is swiped past, like a card turned in the hand. [away]
/// is its distance from the middle, in posters.
class Tilted extends StatelessWidget {
  const Tilted({super.key, required this.away, required this.child});
  final double away;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final a = away.clamp(-1.4, 1.4);
    return Transform(
      alignment: Alignment(a.sign * -.6, 0),
      transform: Matrix4.identity()
        ..setEntry(3, 2, .0013)
        ..rotateY(a * .5)
        ..rotateZ(a * .035)
        ..scaleByDouble(1 - a.abs() * .08, 1 - a.abs() * .08, 1, 1),
      child: Opacity(opacity: math.max(.35, 1 - a.abs() * .4), child: child),
    );
  }
}
