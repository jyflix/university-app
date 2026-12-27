import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

/// The shape of one flower. Every flower in the app is drawn from these
/// numbers, so any flower can grow into any other.
@immutable
class BlossomSpec {
  const BlossomSpec({
    required this.petals,
    this.rings = 1,
    this.ringScale = .74,
    this.width = .42,
    this.belly = .62,
    this.tip = 0,
    this.notch = 0,
    this.curl = 0,
    this.ruffle = 0,
    this.claw = 0,
    this.crown = 1,
    this.crownWidth = 1,
    this.turn = 0,
    this.core = .1,
    this.stamens = 0,
    this.stamen = .4,
    required this.edge,
    required this.base,
    Color? crownEdge,
    Color? crownBase,
    required this.vein,
    required this.coreColor,
    Color? stamenColor,
    this.speckle = 0,
  }) : crownEdge = crownEdge ?? edge,
       crownBase = crownBase ?? base,
       stamenColor = stamenColor ?? coreColor;

  /// Petals in the outer ring.
  final int petals;

  /// Layers of petals, each [ringScale] times the size of the one outside it.
  final int rings;
  final double ringScale;

  /// Half-width of a petal compared with its length.
  final double width;

  /// Where along the petal it is widest, 0 at the centre, 1 at the tip.
  final double belly;

  /// 0 is a round tip, 1 a pointed one.
  final double tip;

  /// Depth of a heart-shaped dent in the tip.
  final double notch;

  /// How far the petals bend to one side, for pinwheel flowers.
  final double curl;

  /// Waviness of the outer edge.
  final double ruffle;

  /// How thin the petal is where it meets the centre.
  final double claw;

  /// Size of the first petal compared with the rest. The gulmohar has one
  /// petal unlike the other four.
  final double crown;
  final double crownWidth;

  /// Rotation of the whole flower in turns.
  final double turn;

  final double core;
  final int stamens;
  final double stamen;

  final Color edge;
  final Color base;
  final Color crownEdge;
  final Color crownBase;
  final Color vein;
  final Color coreColor;
  final Color stamenColor;

  /// Amount of freckles on the crown petal.
  final double speckle;

  /// The flower [t] of the way from [a] to [b].
  static BlossomSpec lerp(BlossomSpec a, BlossomSpec b, double t) {
    if (t <= 0) return a;
    if (t >= 1) return b;
    double d(double x, double y) => lerpDouble(x, y, t)!;
    Color c(Color x, Color y) => Color.lerp(x, y, t)!;
    return BlossomSpec(
      petals: math.max(a.petals, b.petals),
      rings: math.max(a.rings, b.rings),
      ringScale: d(a.ringScale, b.ringScale),
      width: d(a.width, b.width),
      belly: d(a.belly, b.belly),
      tip: d(a.tip, b.tip),
      notch: d(a.notch, b.notch),
      curl: d(a.curl, b.curl),
      ruffle: d(a.ruffle, b.ruffle),
      claw: d(a.claw, b.claw),
      crown: d(a.crown, b.crown),
      crownWidth: d(a.crownWidth, b.crownWidth),
      turn: d(a.turn, b.turn),
      core: d(a.core, b.core),
      stamens: t < .5 ? a.stamens : b.stamens,
      stamen: d(a.stamen, b.stamen) * (2 * (t - .5)).abs(),
      edge: c(a.edge, b.edge),
      base: c(a.base, b.base),
      crownEdge: c(a.crownEdge, b.crownEdge),
      crownBase: c(a.crownBase, b.crownBase),
      vein: c(a.vein, b.vein),
      coreColor: c(a.coreColor, b.coreColor),
      stamenColor: c(a.stamenColor, b.stamenColor),
      speckle: d(a.speckle, b.speckle),
    );
  }
}

/// The thirteen flowers of the campus, one for each role.
abstract final class Flowers {
  static const gulmohar = BlossomSpec(
    petals: 5,
    width: .46,
    belly: .7,
    claw: .8,
    ruffle: .055,
    crown: 1.06,
    crownWidth: .86,
    core: .07,
    stamens: 8,
    stamen: .62,
    speckle: 1, //
    edge: Color(0xFFE8381A),
    base: Color(0xFFFF7A3C),
    crownEdge: Color(0xFFFFF3D6),
    crownBase: Color(0xFFFFCB3D),
    vein: Color(0x55A81A06),
    coreColor: Color(0xFF8E1B08),
    stamenColor: Color(0xFFB3200C),
  );

  static const jacaranda = BlossomSpec(
    petals: 5,
    width: .52,
    belly: .68,
    ruffle: .06,
    claw: .15,
    core: .17,
    notch: .05,
    turn: .1,
    stamens: 0, //
    edge: Color(0xFF7B68E0),
    base: Color(0xFFA08FF5),
    vein: Color(0x443A2D94),
    coreColor: Color(0xFFF7F2FF),
  );

  static const amaltas = BlossomSpec(
    petals: 5,
    width: .47,
    belly: .58,
    claw: .35,
    core: .07,
    stamens: 10,
    stamen: .5,
    turn: .03, //
    edge: Color(0xFFFFC91F),
    base: Color(0xFFFFE071),
    vein: Color(0x55B97800),
    coreColor: Color(0xFF9A6A00),
    stamenColor: Color(0xFFB77B00),
  );

  static const genda = BlossomSpec(
    petals: 17,
    rings: 5,
    ringScale: .8,
    width: .3,
    belly: .74,
    ruffle: .07,
    notch: .03,
    core: .1, //
    edge: Color(0xFFEC6A04),
    base: Color(0xFFFFB540),
    vein: Color(0x8CB34700),
    coreColor: Color(0xFFE05F00),
  );

  static const aparajita = BlossomSpec(
    petals: 4,
    width: .52,
    belly: .6,
    crown: 1.62,
    crownWidth: 1.45,
    notch: .02,
    core: .09,
    turn: 0,
    ruffle: .015, //
    edge: Color(0xFF3558E0),
    base: Color(0xFF6B8AFF),
    crownEdge: Color(0xFF2847C9),
    crownBase: Color(0xFFFFF6BF),
    vein: Color(0x55142A80),
    coreColor: Color(0xFFF8E58A),
  );

  static const parijat = BlossomSpec(
    petals: 7,
    width: .29,
    belly: .72,
    curl: .3,
    notch: .1,
    claw: .55,
    core: .15, //
    edge: Color(0xFFFFF7EC),
    base: Color(0xFFFFE3CB),
    vein: Color(0x33C27B4A),
    coreColor: Color(0xFFFF7E2E),
  );

  static const kamal = BlossomSpec(
    petals: 9,
    rings: 3,
    ringScale: .74,
    width: .33,
    belly: .52,
    tip: .85,
    core: .17,
    stamens: 12,
    stamen: .27, //
    edge: Color(0xFFE84A8A),
    base: Color(0xFFFFD3E3),
    vein: Color(0x44A81E55),
    coreColor: Color(0xFFFFCF4A),
    stamenColor: Color(0xFFF2B21E),
  );

  static const bougainvillea = BlossomSpec(
    petals: 3,
    width: .62,
    belly: .5,
    tip: .55,
    ruffle: .02,
    core: .08,
    stamens: 3,
    stamen: .34,
    turn: .02, //
    edge: Color(0xFFC61FA6),
    base: Color(0xFFE765CE),
    vein: Color(0x66760A60),
    coreColor: Color(0xFFFFF7D6),
    stamenColor: Color(0xFFFFF2C4),
  );

  static const champa = BlossomSpec(
    petals: 5,
    width: .47,
    belly: .66,
    curl: .24,
    core: .03, //
    edge: Color(0xFFFFFBEF),
    base: Color(0xFFFFC52B),
    vein: Color(0x22C48A00),
    coreColor: Color(0xFFF2A900),
  );

  static const morningGlory = BlossomSpec(
    petals: 5,
    width: .8,
    belly: .66,
    tip: 0,
    core: .1,
    ruffle: .012,
    turn: .02, //
    edge: Color(0xFF1B9ADB),
    base: Color(0xFFE6F8FF),
    vein: Color(0x88FFFFFF),
    coreColor: Color(0xFFFFF0A8),
  );

  static const kadamba = BlossomSpec(
    petals: 34,
    rings: 2,
    ringScale: .87,
    width: .05,
    belly: .84,
    core: .62, //
    edge: Color(0xFFFFF0C9),
    base: Color(0xFFE9A72B),
    vein: Color(0x00000000),
    coreColor: Color(0xFFD98E12),
  );

  static const neem = BlossomSpec(
    petals: 5,
    width: .25,
    belly: .64,
    core: .15,
    stamens: 5,
    stamen: .3,
    turn: .1, //
    edge: Color(0xFFF6FFF0),
    base: Color(0xFFC9EFC2),
    vein: Color(0x5552A86B),
    coreColor: Color(0xFFE8D94A),
    stamenColor: Color(0xFFBFD44A),
  );

  static const nagphani = BlossomSpec(
    petals: 10,
    rings: 2,
    ringScale: .8,
    width: .34,
    belly: .72,
    tip: .3,
    core: .16,
    stamens: 16,
    stamen: .32, //
    edge: Color(0xFFFF7A59),
    base: Color(0xFFFFD75E),
    vein: Color(0x33B8431F),
    coreColor: Color(0xFFDDEB8A),
    stamenColor: Color(0xFFFFEFA0),
  );
}
