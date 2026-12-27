import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../design/theme.dart';
import '../design/type.dart';
import '../motion/motion.dart';
import 'buttons.dart';

/// Slides a sheet up from the bottom. Close it with `Navigator.pop(context, result)`.
Future<R?> showCampusSheet<R>(
  BuildContext context, {
  required String title,
  String? lead,
  required WidgetBuilder builder,
}) {
  Buzz.tap(context);
  return showModalBottomSheet<R>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    sheetAnimationStyle: context.calm
        ? AnimationStyle.noAnimation
        : const AnimationStyle(
            curve: Moves.calm,
            duration: Duration(milliseconds: 460),
            reverseDuration: Duration(milliseconds: 240),
          ),
    builder: (context) => _Sheet(
      title: title,
      lead: lead,
      child: Builder(builder: builder),
    ),
  );
}

/// Asks before something that cannot be undone. Returns true when confirmed.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String line,
  required String yes,
  String no = 'Keep it',
  bool danger = true,
}) async =>
    await showCampusSheet<bool>(
      context,
      title: title,
      lead: line,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CampusButton(
            yes,
            tone: danger ? Tone.bad : Tone.bloom,
            onTap: () => Navigator.pop(context, true),
          ),
          const SizedBox(height: 8),
          CampusButton(no, tone: Tone.ghost, onTap: () => Navigator.pop(context, false)),
        ],
      ),
    ) ??
    false;

class _Sheet extends StatelessWidget {
  const _Sheet({required this.title, required this.lead, required this.child});
  final String title;
  final String? lead;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final media = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          Gap.page,
          10,
          Gap.page,
          math.max(20, media.padding.bottom + 8),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4.5,
                decoration: BoxDecoration(color: h.line, borderRadius: BorderRadius.circular(3)),
              ),
            ),
            const SizedBox(height: 16),
            Semantics(header: true, child: Text(title, style: T.title.size(24))),
            if (lead != null) ...[
              const SizedBox(height: 6),
              Text(lead!, style: T.body.tint(h.inkSoft)),
            ],
            const SizedBox(height: 18),
            child,
          ],
        ),
      ),
    );
  }
}
