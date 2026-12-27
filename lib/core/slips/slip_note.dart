import 'package:material_ui/material_ui.dart';

import '../design/hues.dart';
import '../design/type.dart';
import 'slip.dart';

/// A small slip with one thing on it, for piles and lists where a whole form
/// would be too much: `Token 14`, `Hold for you until 5 pm`.
class SlipNote extends StatelessWidget {
  const SlipNote({
    super.key,
    required this.paper,
    required this.title,
    required this.line,
    this.icon,
    this.figure,
    this.urgent = false,
    this.lift = 1,
  });
  final Paper paper;
  final String title;
  final String line;
  final IconData? icon;

  /// A number in large type on the right, such as that of a token.
  final String? figure;

  /// Writes the line in red.
  final bool urgent;
  final double lift;

  @override
  Widget build(BuildContext context) => Slip(
    paper: paper,
    lift: lift,
    padding: Slip.small,
    child: Row(
      children: [
        if (icon != null) ...[Icon(icon, size: 24, color: Hues.slipInk), const SizedBox(width: 13)],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.lead.weight(700)),
              const SizedBox(height: 1),
              Text(
                line,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: T.small.weight(560).tint(urgent ? Hues.stampRed : Hues.slipInkSoft),
              ),
            ],
          ),
        ),
        if (figure != null) ...[const SizedBox(width: 12), Text(figure!, style: T.figure.size(28))],
      ],
    ),
  );
}
