import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../core/core.dart';

/// One image with everyone who lives in the house, each drawn once from head to
/// shoes. The windows copy the figures from it, so that eighty people can move
/// without being drawn again.
class FigureSheet {
  FigureSheet(this.people, double dpr) : _scale = (dpr * .62).clamp(.9, 2.0) {
    final r = ui.PictureRecorder();
    final canvas = Canvas(r);
    for (final (i, p) in people.indexed) {
      final at = _cell(i);
      canvas
        ..save()
        ..clipRect(at)
        ..translate(at.left, at.top)
        ..scale(_scale);
      paintFigure(canvas, const Offset(_wide / 2, _tall - 3), _tall - 14, p.face);
      canvas.restore();
      _at[p.id] = i;
    }
    final picture = r.endRecording();
    image = picture.toImageSync(
      (_across * _wide * _scale).ceil(),
      ((people.length / _across).ceil() * _tall * _scale).ceil(),
    );
    picture.dispose();
  }

  final List<Person> people;
  final double _scale;
  final _at = <String, int>{};
  late final ui.Image image;

  static const _wide = 90.0, _tall = 122.0;
  static const _across = 10;

  Rect _cell(int i) => Rect.fromLTWH(
    i % _across * _wide * _scale,
    i ~/ _across * _tall * _scale,
    _wide * _scale,
    _tall * _scale,
  );

  /// Copies [p] from the sheet, [height] tall and with the top of the hair at
  /// [top]. Draws nothing for somebody who is not on the sheet.
  void paint(Canvas canvas, Person p, Offset top, double height, Paint paint) {
    final i = _at[p.id];
    if (i == null) return;
    final k = height / (_tall - 14);
    canvas.drawImageRect(
      image,
      _cell(i),
      Rect.fromLTWH(top.dx - _wide * k / 2, top.dy - 11 * k, _wide * k, _tall * k),
      paint,
    );
  }

  void dispose() => image.dispose();

  /// The pixel ratio to draw the sheet for: that of the screen, but at most 3.
  static double sharp(BuildContext context) => math.min(3, MediaQuery.devicePixelRatioOf(context));
}
