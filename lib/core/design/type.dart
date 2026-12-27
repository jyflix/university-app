import 'package:flutter/painting.dart';

/// Text styles. The typeface is Anek Latin, a variable font: weight and width can
/// take any value, so a title can stretch as it arrives and tighten as it
/// scrolls away.
///
/// Styles carry no colour: text inherits it from its surface. Set another one
/// with `T.body.tint(hues.inkSoft)`.
abstract final class T {
  static TextStyle style(
    double size,
    double weight, {
    double width = 100,
    double height = 1.2,
    double track = 0,
    bool tabular = false,
  }) => TextStyle(
    fontFamily: 'Anek',
    fontSize: size,
    height: height,
    letterSpacing: track,
    leadingDistribution: TextLeadingDistribution.even,
    fontVariations: [FontVariation('wght', weight), FontVariation('wdth', width)],
    fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
  );

  /// The largest style, for a few words or an amount that fill a page.
  static final display = style(52, 760, width: 112, height: .96, track: -1.2);

  /// The large line on a home scene.
  static final hero = style(34, 740, width: 108, height: 1.02, track: -.6);

  /// Page titles.
  static final title = style(26, 720, width: 106, height: 1.08, track: -.3);

  /// Section headings and dialog titles.
  static final heading = style(19, 680, width: 103, height: 1.15, track: -.1);

  /// The main line of a row or a card.
  static final lead = style(16.5, 620, height: 1.22);

  static final body = style(15.5, 440, height: 1.38);

  /// Buttons, chips, tabs.
  static final label = style(14.5, 620, width: 102, height: 1.15);

  /// Supporting line under a [lead].
  static final small = style(13.5, 470, height: 1.3);

  /// Smallest size in the app: field names on slips, chart ticks.
  static final tiny = style(12.5, 540, height: 1.2);

  /// Condensed figures for times, tokens and amounts. They keep their width
  /// while they change.
  static final figure = style(22, 700, width: 84, height: 1, tabular: true);
  static final figureLarge = style(44, 740, width: 82, height: .95, track: -.8, tabular: true);
  static final figureSmall = style(15, 640, width: 86, height: 1.1, tabular: true);

  /// Letters on rubber stamps and printed forms.
  static final printed = style(13, 700, width: 80, height: 1.1, track: .4);
}

/// Changes one thing about a text style.
extension TextStyleTweaks on TextStyle {
  TextStyle tint(Color color) => copyWith(color: color);
  TextStyle size(double size) => copyWith(fontSize: size);

  /// Same style with another weight (100 to 800).
  TextStyle weight(double value) => _axis('wght', value);

  /// Same style with another width (75 to 125).
  TextStyle width(double value) => _axis('wdth', value);

  TextStyle _axis(String axis, double value) => copyWith(
    fontVariations: [
      for (final v in fontVariations ?? const <FontVariation>[])
        if (v.axis != axis) v,
      FontVariation(axis, value),
    ],
  );
}
