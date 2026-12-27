import '../core.dart';

/// A dish from the menu as a picture.
class DishPicture extends StatelessWidget {
  const DishPicture(this.id, {super.key, required this.size, this.faint = false});
  final String id;
  final double size;

  /// Draws the dish pale, because it is sold out.
  final bool faint;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: Opacity(
      opacity: faint ? .38 : 1,
      child: CustomPaint(size: Size.square(size), painter: _DishPainter(id)),
    ),
  );
}

class _DishPainter extends CustomPainter {
  const _DishPainter(this.id);
  final String id;

  @override
  void paint(Canvas canvas, Size size) =>
      paintDish(canvas, id, size.center(Offset.zero), size.width / 2);

  @override
  bool shouldRepaint(_DishPainter old) => old.id != id;
}

/// The square mark printed on every packet of food in India: green for
/// vegetarian, amber for egg, red for meat.
class DietMark extends StatelessWidget {
  const DietMark(this.diet, {super.key});
  final Diet diet;

  @override
  Widget build(BuildContext context) {
    final dark = context.hues.dark;
    final (color, name) = switch (diet) {
      Diet.veg => (dark ? const Color(0xFF52C26B) : const Color(0xFF1B7F3B), 'Vegetarian'),
      Diet.egg => (dark ? const Color(0xFFF0B13C) : const Color(0xFFB87400), 'With egg'),
      Diet.meat => (dark ? const Color(0xFFFF7A66) : const Color(0xFFB3261E), 'With meat'),
    };
    return Semantics(
      label: name,
      child: Container(
        width: 15,
        height: 15,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border.all(color: color, width: 1.6),
          borderRadius: BorderRadius.circular(3),
        ),
        child: diet == Diet.meat
            ? CustomPaint(size: const Size(8, 7), painter: _TrianglePainter(color))
            : DecoratedBox(
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                child: const SizedBox.square(dimension: 7),
              ),
      ),
    );
  }
}

class _TrianglePainter extends CustomPainter {
  const _TrianglePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    Path()
      ..moveTo(size.width / 2, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close(),
    Paint()..color = color,
  );

  @override
  bool shouldRepaint(_TrianglePainter old) => old.color != color;
}
