import 'package:flutter/widgets.dart';
import 'package:qr/qr.dart';

import '../campus/store.dart' show Dice, stableHash;
import '../design/hues.dart';

/// A QR code of [data] that can be scanned. Its little squares have round
/// corners, so it looks like ink on paper.
class CodeSquare extends StatelessWidget {
  const CodeSquare(this.data, {super.key, this.size = 148, this.color = Hues.slipInk});
  final String data;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Code $data',
    child: RepaintBoundary(
      child: CustomPaint(size: Size.square(size), painter: _CodePainter(data, color)),
    ),
  );
}

class _CodePainter extends CustomPainter {
  _CodePainter(this.data, this.color);
  final String data;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final code = QrCode(payload: QrPayload.fromString(data));
    final image = QrImage(code);
    final n = image.moduleCount;
    final u = size.width / n;
    final ink = Paint()..color = color;
    // One path: drawn one by one, neighbours would show hairlines between them.
    final all = Path();
    bool corner(int r, int c) => (r < 7 && c < 7) || (r < 7 && c >= n - 7) || (r >= n - 7 && c < 7);
    bool on(int r, int c) =>
        r >= 0 && c >= 0 && r < n && c < n && !corner(r, c) && image.isDark(r, c);
    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        if (!on(r, c)) continue;
        final cell = Rect.fromLTWH(c * u, r * u, u, u);
        // Squares that touch melt together. Only free corners are round.
        final round = Radius.circular(u * .5);
        all.addRRect(
          RRect.fromRectAndCorners(
            cell.inflate(.12),
            topLeft: on(r - 1, c) || on(r, c - 1) ? Radius.zero : round,
            topRight: on(r - 1, c) || on(r, c + 1) ? Radius.zero : round,
            bottomLeft: on(r + 1, c) || on(r, c - 1) ? Radius.zero : round,
            bottomRight: on(r + 1, c) || on(r, c + 1) ? Radius.zero : round,
          ),
        );
      }
    }
    canvas.drawPath(all, ink);
    for (final (r, c) in [(0, 0), (0, n - 7), (n - 7, 0)]) {
      final o = Rect.fromLTWH(c * u, r * u, u * 7, u * 7);
      canvas
        ..drawDRRect(
          RRect.fromRectAndRadius(o, Radius.circular(u * 2.2)),
          RRect.fromRectAndRadius(o.deflate(u), Radius.circular(u * 1.3)),
          ink,
        )
        ..drawRRect(RRect.fromRectAndRadius(o.deflate(u * 2), Radius.circular(u * .95)), ink);
    }
  }

  @override
  bool shouldRepaint(_CodePainter old) => old.data != data || old.color != color;
}

/// Bars like the ones on a till receipt. They are only decoration: the same
/// [data] always gives the same bars, but no scanner can read them.
class BarStrip extends StatelessWidget {
  const BarStrip(this.data, {super.key, this.height = 34, this.color = Hues.slipInk});
  final String data;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(size: Size(double.infinity, height), painter: _BarsPainter(data, color)),
  );
}

class _BarsPainter extends CustomPainter {
  _BarsPainter(this.data, this.color);
  final String data;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final d = Dice(stableHash(data));
    final ink = Paint()..color = color;
    var x = 0.0;
    while (x < size.width) {
      final w = 1.0 + d.next(3) * 1.1;
      if (x + w > size.width) break;
      canvas.drawRect(Rect.fromLTWH(x, 0, w, size.height), ink);
      x += w + 1.3 + d.next(3) * 1.1;
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) => old.data != data || old.color != color;
}
