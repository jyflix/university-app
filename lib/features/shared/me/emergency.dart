import '../../../core/core.dart';

/// Covers the whole app while an emergency is on.
class EmergencyHost extends StatelessWidget {
  const EmergencyHost({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}
