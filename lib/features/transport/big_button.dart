import '../../core/core.dart';

/// Font size of the headlines on the driver's pages, large enough to be read
/// at arm's length.
const wheelSize = 44.0;

/// The one thing to press while driving: as wide as the phone, with letters
/// that can be read from the seat.
class BigButton extends StatelessWidget {
  const BigButton(this.label, {super.key, required this.icon, required this.onTap});
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    return Press.builder(
      onTap: onTap,
      give: .97,
      builder: (context, t) => DecoratedBox(
        decoration: ShapeDecoration(color: h.bloom, shape: Corners.soft(26)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 92),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 14, 20, 14),
            child: Row(
              children: [
                Expanded(
                  child: Swap(
                    alignment: Alignment.centerLeft,
                    child: MediaQuery.withClampedTextScaling(
                      key: ValueKey(label),
                      maxScaleFactor: 1.15,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          label,
                          style: T
                              .style(25, 700, width: 102 + 8 * t, height: 1.06, track: -.3)
                              .tint(h.onBloom),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Icon(icon, size: 38, color: h.onBloom),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
