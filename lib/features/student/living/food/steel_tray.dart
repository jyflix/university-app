import '../../../../core/core.dart';

/// Paints a pressed-steel tray with sunken [compartments].
class SteelTrayPainter extends CustomPainter {
  const SteelTrayPainter(this.compartments, {required this.dark, this.corner = 20});
  final List<Rect> compartments;
  final bool dark;
  final double corner;

  @override
  void paint(Canvas canvas, Size size) {
    Color tone(int light) => Color.lerp(Color(light), const Color(0xFF2A2440), dark ? .2 : 0)!;
    final body = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(corner));
    canvas
      ..drawRRect(body.shift(const Offset(0, 7)), Paint()
        ..color = const Color(0xFF1C1030).withValues(alpha: dark ? .5 : .2)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9))
      ..drawRRect(body.shift(const Offset(0, 3)), Paint()..color = tone(0xFF7F8B99))
      ..drawRRect(body, Paint()..color = tone(0xFFB4BFCA))
      ..drawRRect(body.deflate(2), Paint()..color = tone(0xFFE4E9EE));
    final low = Paint()..color = tone(0xFF98A4B1);
    final well = Paint()..color = tone(0xFFCBD4DC);
    final shine = Paint()..color = tone(0xFFFAFCFD);
    for (final c in compartments) {
      final r = RRect.fromRectAndRadius(c, Radius.circular((c.shortestSide * .3).clamp(8, 18)));
      canvas
        ..drawRRect(r.shift(const Offset(0, 1.6)), shine)
        ..drawRRect(r, low)
        ..save()
        ..clipRRect(r)
        ..drawRRect(r.shift(const Offset(1.5, 3)), well)
        ..restore();
    }
  }

  @override
  bool shouldRepaint(SteelTrayPainter old) => old.dark != dark || old.corner != corner || !_same(old.compartments, compartments);

  static bool _same(List<Rect> a, List<Rect> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
