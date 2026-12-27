import '../../../core/core.dart';
import '../library_words.dart';

/// Reservations, the ones that can be handed over first.
class KeptBooks extends StatelessWidget {
  const KeptBooks({super.key, required this.onCall});

  /// Called with the reservation that was touched.
  final ValueChanged<Hold> onCall;

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    final holds = [...library.holds]
      ..sort((a, b) => (library.kept(b) ? 1 : 0) - (library.kept(a) ? 1 : 0));
    if (holds.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHead('Kept for people'),
        for (final h in holds)
          Padding(
            key: ValueKey('${h.bookId}-${h.personId}'),
            padding: const EdgeInsets.only(bottom: 12),
            child: Press(
              onTap: () => onCall(h),
              give: .98,
              hint: library.kept(h) ? 'Calls them to the desk' : 'Opens the book',
              child: _HoldSlip(h, ready: library.kept(h)),
            ),
          ),
      ],
    );
  }
}

class _HoldSlip extends StatelessWidget {
  const _HoldSlip(this.hold, {required this.ready});
  final Hold hold;
  final bool ready;

  @override
  Widget build(BuildContext context) {
    final campus = context.campus;
    final who = campus.people.byId(hold.personId);
    return Slip(
      paper: Paper.mint,
      lift: ready ? 1 : .4,
      padding: const EdgeInsets.fromLTRB(14, 13, 16, 14),
      child: Row(
        children: [
          FaceAvatar.of(who, size: 44),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  campus.library.book(hold.bookId).title,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: T.lead.weight(700),
                ),
                const SizedBox(height: 2),
                Text(
                  'For ${who.name}. ${holdLine(campus, hold)}.',
                  style: T.small.weight(560).tint(Hues.slipInkSoft),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Icon(
            ready ? Icons.approval_rounded : Icons.hourglass_empty_rounded,
            size: 22,
            color: ready ? Hues.stampInk : Hues.slipInkSoft,
          ),
        ],
      ),
    );
  }
}
