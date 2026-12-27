import 'dart:math' as math;

import '../../../../core/core.dart';

/// The kinds of lost things that have a drawing. What somebody writes down is
/// matched to one of them by its words.
enum Thing {
  bottle('Water bottle', ['bottle', 'flask', 'thermos']),
  calculator('Calculator', ['calculator']),
  umbrella('Umbrella', ['umbrella']),
  keys('Keys', ['key', 'keyring', 'keychain']),
  earbud('Earphones', ['earbud', 'earphone', 'headphone', 'headset']),
  phone('Phone', ['phone', 'smartphone', 'mobile', 'tablet']),
  wallet('Wallet', ['wallet', 'purse']),
  book('Notebook', ['book', 'notebook', 'textbook', 'sketchbook', 'notes', 'file']),
  glasses('Glasses', ['glass', 'sunglass', 'spectacle']),
  card('ID card', ['card', 'licence']),
  jacket('Jacket', ['jacket', 'hoodie', 'sweater', 'cardigan', 'shawl', 'scarf']),
  bag('Bag', ['bag', 'handbag', 'schoolbag', 'rucksack', 'backpack']),
  watch('Watch', ['watch', 'wristwatch', 'smartwatch']),
  ball('Ball', ['ball', 'football', 'basketball', 'volleyball']),
  other('Something else', []);

  const Thing(this.label, this.words);
  final String label;
  final List<String> words;

  static Thing of(String what) =>
      values.firstWhere((t) => mentions(what, t.words), orElse: () => other);
}

/// Draws a found thing standing on the bottom edge of its box.
class ThingPicture extends StatelessWidget {
  const ThingPicture(this.what, {super.key, required this.tone, this.size = 104});

  /// Its name, as somebody wrote it down. It decides on the drawing, and on the
  /// colour when it mentions one.
  final String what;

  /// The number of the colour to use when the name does not mention one.
  final int tone;
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _ThingPainter(Thing.of(what), _tint));

  Color get _tint {
    for (final (name, color) in const [
      ('blue', Color(0xFF2F6FE0)),
      ('red', Color(0xFFDB3515)),
      ('green', Color(0xFF1E9E60)),
      ('black', Color(0xFF3A3448)),
      ('yellow', Color(0xFFF2B21E)),
      ('orange', Color(0xFFF27A1A)),
      ('pink', Color(0xFFE8659B)),
      ('purple', Color(0xFF7A5FB8)),
      ('violet', Color(0xFF7A5FB8)),
      ('brown', Color(0xFF9A5B34)),
      ('leather', Color(0xFF9A5B34)),
      ('steel', Color(0xFFAEB9C6)),
      ('silver', Color(0xFFAEB9C6)),
      ('grey', Color(0xFF8D93A3)),
      ('gray', Color(0xFF8D93A3)),
      ('gold', Color(0xFFE0A93E)),
      ('golden', Color(0xFFE0A93E)),
      ('white', Color(0xFFF1ECE4)),
      ('cricket', Color(0xFFB8261C)),
      ('tennis', Color(0xFFC6D83A)),
    ]) {
      if (mentions(what, [name])) return color;
    }
    return Hues.toneSolid(tone);
  }
}

class _ThingPainter extends CustomPainter {
  _ThingPainter(this.thing, this.tint);
  final Thing thing;
  final Color tint;

  static const _ink = Color(0xFF2A2030);
  static const _cream = Color(0xFFFFF4E2);
  static const _brass = Color(0xFFE0A63A);

  Color get _dark => Color.lerp(tint, const Color(0xFF241A34), .3)!;
  Color get _light => Color.lerp(tint, _cream, .5)!;

  static Paint _fill(Color c) => Paint()..color = c;
  static Paint _line(Color c, double w) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  static RRect _r(double l, double t, double r, double b, double c) =>
      RRect.fromLTRBR(l, t, r, b, Radius.circular(c));

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / 100)
      ..drawOval(const Rect.fromLTRB(12, 95, 92, 103), _fill(const Color(0x40160E22)));
    switch (thing) {
      case Thing.bottle:
        _bottle(canvas);
      case Thing.calculator:
        _calculator(canvas);
      case Thing.umbrella:
        _umbrella(canvas);
      case Thing.keys:
        _keys(canvas);
      case Thing.earbud:
        _earbud(canvas);
      case Thing.phone:
        _phone(canvas);
      case Thing.wallet:
        _wallet(canvas);
      case Thing.book:
        _book(canvas);
      case Thing.glasses:
        _glasses(canvas);
      case Thing.card:
        _card(canvas);
      case Thing.jacket:
        _jacket(canvas);
      case Thing.bag:
        _bag(canvas);
      case Thing.watch:
        _watch(canvas);
      case Thing.ball:
        _ball(canvas);
      case Thing.other:
        _parcel(canvas);
    }
    canvas.restore();
  }

  void _bottle(Canvas c) {
    c
      ..drawRRect(_r(32, 26, 70, 100, 9), _fill(tint))
      ..drawPath(
        Path()
          ..moveTo(32, 38)
          ..quadraticBezierTo(33, 20, 41, 18)
          ..lineTo(61, 18)
          ..quadraticBezierTo(69, 20, 70, 38)
          ..close(),
        _fill(tint),
      )
      ..drawRRect(_r(56, 24, 70, 99, 8), _fill(_dark))
      ..drawRRect(_r(37, 32, 42, 88, 2.5), _fill(_light))
      ..drawRRect(_r(39, 3, 63, 19, 4), _fill(_ink))
      ..drawRRect(_r(43, 6, 47, 16, 2), _fill(const Color(0xFF6B6382)))
      ..drawRect(const Rect.fromLTRB(32, 84, 70, 86.5), _fill(_dark));
    // The cat sticker.
    c
      ..drawCircle(const Offset(51, 56), 12, _fill(const Color(0xFFFFC42E)))
      ..drawPath(
        Path()..addPolygon(const [Offset(44, 53), Offset(44.5, 45), Offset(50, 49.5)], true),
        _fill(_ink),
      )
      ..drawPath(
        Path()..addPolygon(const [Offset(58, 53), Offset(57.5, 45), Offset(52, 49.5)], true),
        _fill(_ink),
      )
      ..drawOval(const Rect.fromLTRB(43.5, 48.5, 58.5, 62), _fill(_ink))
      ..drawCircle(const Offset(48, 55), 1.4, _fill(_cream))
      ..drawCircle(const Offset(54, 55), 1.4, _fill(_cream));
  }

  void _calculator(Canvas c) {
    c
      ..save()
      ..translate(50, 100)
      ..rotate(-.07)
      ..drawRRect(_r(-27, -88, 29, 0, 7), _fill(const Color(0xFF241C30)))
      ..drawRRect(_r(-29, -88, 26, 0, 7), _fill(const Color(0xFF4A4358)))
      ..drawRRect(_r(-23, -81, 20, -60, 3), _fill(const Color(0xFFC9DBB4)))
      ..drawRRect(_r(-23, -56, 20, -53, 1.5), _fill(tint));
    final digits = _line(const Color(0xFF33402A), 2);
    c
      ..drawPath(
        Path()..addPolygon(const [Offset(4, -75), Offset(10, -75), Offset(4, -65)], false),
        digits,
      )
      ..drawLine(const Offset(14, -75), const Offset(14, -65), digits);
    for (var y = 0; y < 5; y++) {
      for (var x = 0; x < 4; x++) {
        final color = x == 3 ? tint : (y == 0 ? const Color(0xFF7A7190) : _cream);
        c.drawRRect(
          _r(-23 + x * 11.2, -48 + y * 9, -23 + x * 11.2 + 8.6, -48 + y * 9 + 6.2, 2),
          _fill(color),
        );
      }
    }
    c.restore();
  }

  void _umbrella(Canvas c) {
    // Folded, leaning on the back of the shelf.
    c
      ..save()
      ..translate(40, 101)
      ..rotate(.3)
      ..drawLine(const Offset(0, 0), const Offset(0, -9), _line(const Color(0xFFB9B2C6), 3))
      ..drawPath(
        Path()
          ..moveTo(0, -8)
          ..lineTo(13, -74)
          ..quadraticBezierTo(0, -82, -13, -74)
          ..close(),
        _fill(tint),
      )
      ..drawPath(
        Path()
          ..moveTo(0, -8)
          ..lineTo(13, -74)
          ..quadraticBezierTo(8, -79, 2, -79)
          ..close(),
        _fill(_dark),
      )
      ..drawPath(
        Path()
          ..moveTo(0, -8)
          ..lineTo(-13, -74)
          ..quadraticBezierTo(-10, -78, -7, -78.4)
          ..close(),
        _fill(_light),
      )
      ..drawRRect(_r(-10.5, -52, 11, -46, 3), _fill(_cream))
      ..drawLine(const Offset(0, -77), const Offset(0, -92), _line(const Color(0xFFB9B2C6), 3.4))
      ..drawPath(
        Path()
          ..moveTo(0, -90)
          ..lineTo(0, -96)
          ..arcToPoint(const Offset(16, -96), radius: const Radius.circular(8))
          ..lineTo(16, -91),
        _line(const Color(0xFF8A4A2E), 5.6),
      )
      ..restore();
  }

  void _keys(Canvas c) {
    void key(double turn, Color metal, double long, {bool old = false}) {
      final shade = Color.lerp(metal, _ink, .28)!;
      c
        ..save()
        ..translate(50, 30)
        ..rotate(turn);
      final bow = old
          ? Path.combine(
              PathOperation.difference,
              Path()..addOval(const Rect.fromLTRB(-13, 6, 13, 32)),
              Path()..addOval(const Rect.fromLTRB(-7, 12, 7, 26)),
            )
          : Path.combine(
              PathOperation.difference,
              Path()..addRRect(_r(-11, 8, 11, 30, 7)),
              Path()..addOval(const Rect.fromLTRB(-4, 11, 4, 19)),
            );
      c
        ..drawRect(Rect.fromLTRB(-3.4, 28, 3.4, 30 + long), _fill(metal))
        ..drawRect(Rect.fromLTRB(.6, 28, 3.4, 30 + long), _fill(shade))
        ..drawPath(bow, _fill(metal));
      for (var i = 0; i < (old ? 2 : 3); i++) {
        c.drawRect(
          Rect.fromLTWH(3, 24 + long - i * (old ? 9 : 6), old ? 8 : 4.6, old ? 5.4 : 3.6),
          _fill(metal),
        );
      }
      c.restore();
    }

    key(.62, const Color(0xFFB9C2CE), 26);
    key(-.6, _brass, 24);
    key(-.24, const Color(0xFF9AA5B4), 32);
    key(.17, const Color(0xFF8A6238), 38, old: true);
    c
      ..drawCircle(const Offset(50, 30), 15, _line(const Color(0xFF7D8796), 4))
      ..drawCircle(const Offset(50, 30), 15, _line(const Color(0xFFD9DEE6), 1.4))
      // The nail it hangs from.
      ..drawCircle(const Offset(50, 13), 3.6, _fill(_ink))
      ..drawCircle(const Offset(49, 12), 1.2, _fill(_cream));
  }

  void _earbud(Canvas c) {
    // Set on a folded cloth, so it does not roll away.
    c
      ..drawPath(
        Path()
          ..moveTo(10, 100)
          ..quadraticBezierTo(16, 84, 34, 86)
          ..quadraticBezierTo(52, 80, 68, 86)
          ..quadraticBezierTo(86, 84, 92, 100)
          ..close(),
        _fill(tint),
      )
      ..drawPath(
        Path()
          ..moveTo(30, 100)
          ..quadraticBezierTo(48, 88, 92, 100)
          ..close(),
        _fill(_dark),
      )
      ..save()
      ..translate(52, 58)
      ..rotate(.42);
    const white = Color(0xFFF6F2EA), grey = Color(0xFFCFC8D6);
    c
      ..drawRRect(_r(-6, 0, 7, 40, 6.5), _fill(white))
      ..drawRRect(_r(2, 0, 7, 39, 3), _fill(grey))
      ..drawOval(const Rect.fromLTRB(-17, -25, 17, 11), _fill(white))
      ..drawOval(const Rect.fromLTRB(1, -23, 17, 9), _fill(grey))
      ..drawOval(const Rect.fromLTRB(-27, -21, -8, 4), _fill(const Color(0xFF6B6382)))
      ..drawOval(const Rect.fromLTRB(-25, -17, -15, 0), _fill(_ink))
      ..drawRRect(_r(-3.6, 31, 3.6, 34, 1.5), _fill(_ink))
      ..drawCircle(const Offset(4, -8), 2, _fill(_ink))
      ..restore();
  }

  void _phone(Canvas c) => c
    ..save()
    ..translate(50, 100)
    ..rotate(.06)
    ..drawRRect(_r(-22, -86, 25, 0, 8), _fill(_dark))
    ..drawRRect(_r(-25, -86, 22, 0, 8), _fill(_ink))
    ..drawRRect(_r(-21.5, -82, 18.5, -4, 5), _fill(tint))
    ..drawPath(
      Path()..addPolygon(const [
        Offset(-21.5, -50),
        Offset(18.5, -74),
        Offset(18.5, -56),
        Offset(-21.5, -32),
      ], true),
      _fill(_light),
    )
    ..drawRRect(_r(-7, -79, 4, -76, 1.5), _fill(_ink))
    ..restore();

  void _wallet(Canvas c) => c
    ..drawRRect(_r(18, 44, 78, 60, 4), _fill(const Color(0xFF2E9E6B)))
    ..drawRRect(_r(24, 38, 72, 60, 4), _fill(_cream))
    ..drawRRect(_r(10, 50, 90, 100, 8), _fill(tint))
    ..drawRRect(_r(10, 82, 90, 100, 8), _fill(_dark))
    ..drawRRect(_r(15, 55, 85, 95, 5), _line(_light, 1.4))
    ..drawRRect(_r(62, 66, 94, 84, 6), _fill(_dark))
    ..drawCircle(const Offset(72, 75), 4, _fill(_brass));

  void _book(Canvas c) {
    c
      ..save()
      ..translate(50, 100)
      ..rotate(-.1)
      ..drawRRect(_r(-28, -84, 34, 0, 4), _fill(_cream))
      ..drawRRect(_r(-32, -86, 29, 0, 5), _fill(tint))
      ..drawRect(const Rect.fromLTRB(-32, -84, -20, -2), _fill(_dark))
      ..drawRRect(_r(-11, -70, 20, -50, 3), _fill(_cream))
      ..drawLine(const Offset(-6, -63), const Offset(14, -63), _line(_ink, 1.8))
      ..drawLine(const Offset(-6, -57), const Offset(6, -57), _line(_ink, 1.8));
    for (var i = 0; i < 7; i++) {
      c.drawLine(
        Offset(-36, -78 + i * 12),
        Offset(-27, -78 + i * 12),
        _line(const Color(0xFFB9C2CE), 3),
      );
    }
    c.restore();
  }

  void _glasses(Canvas c) {
    c
      ..drawPath(
        Path()
          ..moveTo(12, 66)
          ..lineTo(26, 44)
          ..lineTo(34, 46),
        _line(_dark, 4),
      )
      ..drawPath(
        Path()
          ..moveTo(88, 66)
          ..lineTo(76, 44)
          ..lineTo(68, 46),
        _line(_dark, 4),
      );
    for (final x in const [29.0, 71.0]) {
      c
        ..drawCircle(Offset(x, 81), 17, _fill(const Color(0x66CDEBF5)))
        ..drawLine(Offset(x - 8, 84), Offset(x + 2, 72), _line(const Color(0xCCFFFFFF), 3))
        ..drawCircle(Offset(x, 81), 17, _line(tint, 5));
    }
    c.drawPath(
      Path()
        ..moveTo(45, 78)
        ..quadraticBezierTo(50, 72, 55, 78),
      _line(tint, 5),
    );
  }

  void _card(Canvas c) => c
    ..drawPath(
      Path()
        ..moveTo(36, 46)
        ..quadraticBezierTo(20, 2, 52, 6)
        ..quadraticBezierTo(82, 4, 62, 46),
      _line(tint, 6),
    )
    ..drawRRect(_r(42, 38, 58, 50, 3), _fill(const Color(0xFFB9C2CE)))
    ..drawRRect(_r(20, 46, 80, 100, 6), _fill(_cream))
    ..drawRRect(_r(20, 46, 80, 60, 6), _fill(tint))
    ..drawRRect(_r(26, 65, 46, 91, 3), _fill(_light))
    ..drawCircle(const Offset(36, 74), 5, _fill(const Color(0xFF8D5A3B)))
    ..drawArc(const Rect.fromLTRB(27, 80, 45, 102), math.pi, math.pi, true, _fill(_dark))
    ..drawLine(const Offset(52, 69), const Offset(73, 69), _line(_ink, 2.4))
    ..drawLine(const Offset(52, 77), const Offset(68, 77), _line(const Color(0xFF9A90AA), 2.4))
    ..drawLine(const Offset(52, 85), const Offset(72, 85), _line(const Color(0xFF9A90AA), 2.4));

  void _jacket(Canvas c) {
    // Folded in a neat pile.
    for (var i = 0; i < 3; i++) {
      c.drawRRect(_r(10, 82.0 - i * 15, 90, 100.0 - i * 15, 9), _fill(i.isEven ? tint : _dark));
    }
    c
      ..drawPath(
        Path()..addPolygon(const [
          Offset(34, 52),
          Offset(50, 70),
          Offset(66, 52),
          Offset(58, 48),
          Offset(42, 48),
        ], true),
        _fill(_dark),
      )
      ..drawPath(
        Path()..addPolygon(const [Offset(40, 50), Offset(50, 62), Offset(60, 50)], true),
        _fill(_cream),
      )
      ..drawCircle(const Offset(50, 76), 1.8, _fill(_brass));
  }

  void _bag(Canvas c) => c
    ..drawArc(const Rect.fromLTRB(38, 12, 60, 40), math.pi, math.pi, false, _line(_dark, 5))
    ..drawRRect(_r(12, 58, 24, 94, 5), _fill(_dark))
    ..drawRRect(_r(19, 24, 81, 100, 19), _fill(tint))
    ..drawPath(
      Path.combine(
        PathOperation.intersect,
        Path()..addRRect(_r(19, 24, 81, 100, 19)),
        Path()..addRect(const Rect.fromLTRB(65, 20, 90, 100)),
      ),
      _fill(_dark),
    )
    ..drawPath(
      Path()
        ..moveTo(27, 54)
        ..quadraticBezierTo(48, 34, 72, 54),
      _line(_light, 2.6),
    )
    ..drawRRect(_r(27, 62, 71, 94, 8), _fill(_dark))
    ..drawRRect(_r(27, 62, 71, 77, 7), _fill(_light))
    ..drawRRect(_r(45, 72, 54, 83, 2), _fill(_brass));

  void _watch(Canvas c) {
    c
      ..save()
      ..translate(50, 100)
      ..rotate(.08)
      ..drawRRect(_r(-12, -96, 12, 0, 6), _fill(tint))
      ..drawRRect(_r(3, -96, 12, 0, 5), _fill(_dark))
      ..drawRRect(_r(-14, -97, 14, -89, 3), _line(_brass, 3));
    for (var i = 0; i < 3; i++) {
      c.drawCircle(Offset(0, -7.0 - i * 6), 1.7, _fill(_ink));
    }
    c
      ..drawRRect(_r(20, -53, 27, -45, 2), _fill(_brass))
      ..drawCircle(const Offset(0, -49), 23, _fill(_brass))
      ..drawCircle(const Offset(0, -49), 18, _fill(_cream));
    for (var i = 0; i < 12; i++) {
      final d = Offset(math.cos(i * math.pi / 6), math.sin(i * math.pi / 6));
      c.drawLine(const Offset(0, -49) + d * 14, const Offset(0, -49) + d * 16, _line(_ink, 1.3));
    }
    c
      ..drawLine(const Offset(0, -49), const Offset(0, -60), _line(_ink, 2.4))
      ..drawLine(const Offset(0, -49), const Offset(7, -44), _line(_ink, 2.4))
      ..restore();
  }

  void _ball(Canvas c) {
    const at = Offset(51, 70);
    c
      ..save()
      ..clipPath(Path()..addOval(Rect.fromCircle(center: at, radius: 30)))
      ..drawRect(const Rect.fromLTRB(0, 20, 100, 104), _fill(_dark))
      ..drawCircle(at + const Offset(-7, -7), 30, _fill(tint))
      ..drawOval(const Rect.fromLTRB(31, 48, 44, 57), _fill(_light));
    // The seam goes round it, with a stitch on either side.
    const seam = Offset(84, 44);
    final thread = tint.computeLuminance() > .5 ? _dark : _cream;
    for (final r in const [44.0, 51.0]) {
      c.drawCircle(seam, r, _line(thread, 1.2));
    }
    for (var i = 0; i < 22; i++) {
      final d = Offset(math.cos(1.7 + i * .085), math.sin(1.7 + i * .085));
      c
        ..drawLine(seam + d * 39, seam + d * 43, _line(thread, 1.5))
        ..drawLine(seam + d * 52, seam + d * 56, _line(thread, 1.5));
    }
    c.restore();
  }

  void _parcel(Canvas c) => c
    ..drawRRect(_r(16, 40, 86, 100, 3), _fill(const Color(0xFFD9A56A)))
    ..drawRect(const Rect.fromLTRB(70, 40, 86, 100), _fill(const Color(0xFFB98349)))
    ..drawPath(
      Path()
        ..addPolygon(const [Offset(16, 40), Offset(4, 28), Offset(44, 26), Offset(51, 40)], true),
      _fill(const Color(0xFFEBC08A)),
    )
    ..drawPath(
      Path()
        ..addPolygon(const [Offset(86, 40), Offset(97, 26), Offset(60, 27), Offset(51, 40)], true),
      _fill(const Color(0xFFCB955A)),
    )
    ..drawRRect(_r(26, 62, 52, 82, 2), _fill(_cream))
    ..drawLine(const Offset(31, 69), const Offset(47, 69), _line(_ink, 2.2))
    ..drawLine(const Offset(31, 75), const Offset(41, 75), _line(_ink, 2.2));

  @override
  bool shouldRepaint(_ThingPainter old) => old.thing != thing || old.tint != tint;
}
