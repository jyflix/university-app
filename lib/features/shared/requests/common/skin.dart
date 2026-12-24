import '../../../../core/core.dart';

/// The skin tones `paintFace` uses, for hands and arms that belong to a face.
Color skinOf(Face face) => _tones[face.skin % _tones.length];

const _tones = [Color(0xFFF6CFA8), Color(0xFFE6B384), Color(0xFFCB9163), Color(0xFFA96E45), Color(0xFF7F4D2F)];
