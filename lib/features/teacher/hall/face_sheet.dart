import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../core/core.dart';

/// Every face of a class painted once, in colour and in pencil grey, so the
/// hall can move a whole section without drawing each portrait again.
class FaceSheet {
  FaceSheet(this.people, this.cell, {required Color grey}) {
    colour = _draw(null);
    pencil = _draw(_wash(grey));
  }

  final List<Person> people;

  /// Pixels per face.
  final int cell;
  late final ui.Image colour;
  late final ui.Image pencil;

  int get _across => math.max(1, math.sqrt(people.length).ceil());

  /// Faces lose their colour and most of their contrast, and lean to [to].
  static ColorFilter _wash(Color to) {
    const k = .34;
    List<double> row(double c) => [.3 * k, .59 * k, .11 * k, 0, c * 255 * .74];
    return ColorFilter.matrix([...row(to.r), ...row(to.g), ...row(to.b), 0, 0, 0, 1, 0]);
  }

  ui.Image _draw(ColorFilter? filter) {
    final side = _across * cell;
    final r = ui.PictureRecorder();
    final canvas = Canvas(r);
    if (filter != null) {
      canvas.saveLayer(Rect.fromLTWH(0, 0, side * 1.0, side * 1.0), Paint()..colorFilter = filter);
    }
    for (final (i, p) in people.indexed) {
      final at = cellOf(i);
      canvas
        ..save()
        ..clipRect(at.deflate(.5))
        ..translate(at.left, at.top)
        ..scale(cell / 100);
      paintFace(canvas, p.face);
      canvas.restore();
    }
    if (filter != null) canvas.restore();
    final picture = r.endRecording();
    final image = picture.toImageSync(side, side);
    picture.dispose();
    return image;
  }

  Rect cellOf(int i) => Rect.fromLTWH(
    (i % _across) * cell * 1.0,
    (i ~/ _across) * cell * 1.0,
    cell * 1.0,
    cell * 1.0,
  );

  void dispose() {
    colour.dispose();
    pencil.dispose();
  }
}
