import '../../../core/core.dart';

/// Colours of the lecture hall, with the lights of the day or of the evening.
class HallPalette {
  const HallPalette._({
    required this.wall,
    required this.panel,
    required this.board,
    required this.frame,
    required this.frameLight,
    required this.benchTop,
    required this.bench,
    required this.seam,
    required this.riser,
    required this.seat,
    required this.desk,
    required this.deskEdge,
    required this.plate,
    required this.shade,
  });

  factory HallPalette.of(BuildContext context) => context.hues.dark ? _night : _day;

  final Color wall;

  /// Wooden panelling under the board.
  final Color panel;
  final Color board;
  final Color frame;
  final Color frameLight;
  final Color benchTop;
  final Color bench;
  final Color seam;

  /// The step below a bench.
  final Color riser;

  /// Back of an empty seat.
  final Color seat;
  final Color desk;
  final Color deskEdge;

  /// Names written on the benches.
  final Color plate;

  /// What the room fades into when the lights are low.
  final Color shade;

  static const chalk = Color(0xFFFFF4E2);
  static const yellowChalk = Color(0xFFFFDC7A);

  static const _day = HallPalette._(
    wall: Color(0xFF7C4A38),
    panel: Color(0xFF915A3F),
    board: Color(0xFF2C5A4A),
    frame: Color(0xFF5C3327),
    frameLight: Color(0xFFD9975B),
    benchTop: Color(0xFFF6C88F),
    bench: Color(0xFFD9975B),
    seam: Color(0xFFC07F48),
    riser: Color(0xFFA9693F),
    seat: Color(0xFFB87446),
    desk: Color(0xFF6B3E30),
    deskEdge: Color(0xFF8A5440),
    plate: Color(0xFF3A1D14),
    shade: Color(0xFF2B1730),
  );

  static const _night = HallPalette._(
    wall: Color(0xFF3B2434),
    panel: Color(0xFF4A2D3B),
    board: Color(0xFF1D4038),
    frame: Color(0xFF2B1828),
    frameLight: Color(0xFF8F5D4C),
    benchTop: Color(0xFFBC8968),
    bench: Color(0xFF92614D),
    seam: Color(0xFF7E5144),
    riser: Color(0xFF65403D),
    seat: Color(0xFF74493F),
    desk: Color(0xFF372030),
    deskEdge: Color(0xFF543342),
    plate: Color(0xFFFFEBD6),
    shade: Color(0xFF150C1E),
  );
}
