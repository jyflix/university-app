import '../../../core/core.dart';

/// A full-width button in any two colours, for pages that are painted in one
/// strong colour and where the role's own colour would not show.
class SolidButton extends StatelessWidget {
  const SolidButton(
    this.label, {
    super.key,
    required this.onTap,
    required this.fill,
    required this.ink,
    this.icon,
  });
  final String label;
  final VoidCallback onTap;
  final Color fill;
  final Color ink;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Press.builder(
    onTap: onTap,
    give: .975,
    builder: (context, t) => DecoratedBox(
      decoration: ShapeDecoration(color: fill, shape: Corners.soft(18)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 54, minWidth: double.infinity),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[Icon(icon, size: 21, color: ink), const SizedBox(width: 9)],
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: T.style(16.5, 660, width: 102 + 9 * t, height: 1.12).tint(ink),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
