import 'dart:math' as math;

import '../../../core/core.dart';
import 'spine_view.dart';

/// The look of a spine: the number of its cloth colour, and its height and
/// thickness, both up to 1.
@immutable
class SpineLook {
  const SpineLook({required this.tone, required this.height, required this.thick});
  final int tone;
  final double height;
  final double thick;

  static const _cloths = ['Blue', 'Orange', 'Teal', 'Mustard', 'Pink', 'Green', 'Violet', 'Red'];

  /// The name of a cloth colour.
  static String cloth(int tone) => _cloths[tone % _cloths.length];

  /// The look in words: `Pink, tall and thin`
  String get words {
    final size = [
      if (height > .87) 'tall' else if (height < .73) 'small',
      if (thick > .66) 'thick' else if (thick < .34) 'thin',
    ];
    return '${cloth(tone)}, ${size.isEmpty ? 'the usual size' : size.join(' and ')}';
  }

  SpineLook copyWith({int? tone, double? height, double? thick}) => SpineLook(
    tone: tone ?? this.tone,
    height: (height ?? this.height).clamp(.62, 1),
    thick: (thick ?? this.thick).clamp(.12, 1),
  );
}

/// Makes the spine of a new book. It stands between the books that will be its
/// neighbours, and the knob at its corner pulls it taller or thicker.
class SpineMaker extends StatelessWidget {
  const SpineMaker({
    super.key,
    required this.title,
    required this.author,
    required this.shelf,
    required this.look,
    required this.onChanged,
  });
  final String title;
  final String author;
  final String shelf;
  final SpineLook look;
  final ValueChanged<SpineLook> onChanged;

  static const _tall = 176.0, _top = 24.0, _board = 14.0;

  void _pull(BuildContext context, Offset by) {
    final next = look.copyWith(
      height: look.height - by.dy / (_tall * .94),
      thick: look.thick + by.dx / 25,
    );
    if ((next.height * 20).floor() != (look.height * 20).floor() ||
        (next.thick * 10).floor() != (look.thick * 10).floor()) {
      Buzz.tick(context);
    }
    onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final library = context.watch<LibraryStore>();
    final light = LibraryLight(12, dark: h.dark);
    final book = Book(
      'new',
      title,
      author,
      shelf,
      1,
      tone: look.tone,
      height: look.height,
      thick: look.thick,
    );
    final size = spineSize(book, _tall);
    final mates = [
      for (final b in library.books)
        if (b.section == book.section) b,
    ]..sort((a, b) => a.shelf.compareTo(b.shelf));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(Corners.control),
          child: SizedBox(
            height: _top + _tall + _board,
            child: LayoutBuilder(
              builder: (context, box) {
                final x = (box.maxWidth * .56).roundToDouble();
                final knob = Offset(x + size.width, _top + _tall - size.height);
                final left = <Widget>[];
                var at = x - 1;
                for (final b in mates.reversed) {
                  final s = spineSize(b, _tall);
                  at -= s.width;
                  if (at < -s.width) break;
                  left.add(
                    Positioned(
                      left: at,
                      top: _top + _tall - s.height,
                      child: SpineView(b, Size(s.width - 1, s.height), light: light),
                    ),
                  );
                }
                return EagerDrag(
                  catches: (p) =>
                      Rect.fromLTRB(x - 10, knob.dy - 30, knob.dx + 40, _top + _tall).contains(p),
                  onStart: (_) => Buzz.tick(context),
                  onMove: (d) => _pull(context, d.delta),
                  child: Stack(
                    children: [
                      Positioned.fill(child: ColoredBox(color: light.hollow)),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        height: _board,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: light.wood,
                            border: Border(top: BorderSide(color: light.woodLight, width: 4)),
                          ),
                        ),
                      ),
                      ...left,
                      Positioned(
                        left: x,
                        top: knob.dy,
                        child: Semantics(
                          label: 'The new spine, ${look.words}',
                          image: true,
                          child: SpineView(book, size, light: light),
                        ),
                      ),
                      Positioned(
                        left: knob.dx - 13,
                        top: knob.dy - 13,
                        child: IgnorePointer(
                          child: Container(
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: light.brass,
                              border: Border.all(color: const Color(0xFFFFF4E2), width: 2.5),
                            ),
                            child: Transform.rotate(
                              angle: -math.pi / 4,
                              child: const Icon(
                                Icons.unfold_more_rounded,
                                size: 17,
                                color: Hues.slipInk,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 16),
        ChoiceBar<double>(
          options: {.66: 'Small', .8: 'Medium', .95: 'Tall'},
          value: look.height > .87 ? .95 : (look.height < .73 ? .66 : .8),
          onChanged: (v) => onChanged(look.copyWith(height: v)),
        ),
        const SizedBox(height: 10),
        ChoiceBar<double>(
          options: {.2: 'Thin', .5: 'Regular', .85: 'Thick'},
          value: look.thick > .66 ? .85 : (look.thick < .34 ? .2 : .5),
          onChanged: (v) => onChanged(look.copyWith(thick: v)),
        ),
        const SizedBox(height: 14),
        // Samples of cloth, four to a row.
        for (final row in const [0, 4])
          Row(
            children: [
              for (var i = row; i < row + 4; i++)
                Expanded(
                  child: Press(
                    onTap: () => onChanged(look.copyWith(tone: i)),
                    give: .94,
                    label: '${SpineLook.cloth(i)} cloth',
                    selected: i == look.tone,
                    child: Container(
                      height: 48,
                      margin: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: Hues.toneSolid(i),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: AnimatedScale(
                        scale: i == look.tone ? 1 : 0,
                        duration: context.motion(Moves.brisk),
                        curve: Moves.bouncy,
                        child: Icon(Icons.check_rounded, color: Hues.on(Hues.toneSolid(i))),
                      ),
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
