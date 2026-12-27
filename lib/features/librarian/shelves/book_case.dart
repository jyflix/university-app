import 'dart:async';

import '../../../core/core.dart';
import 'shelf_flow.dart';
import 'spine_view.dart';

/// The catalogue as a bookcase from edge to edge. When the list changes, the
/// books slide along to their new places.
class BookCase extends StatelessWidget {
  const BookCase(this.books, {super.key, required this.onOpen, this.arriving});
  final List<Book> books;
  final ValueChanged<Book> onOpen;

  /// The id of a new book that is just being put on the shelf.
  final String? arriving;

  /// How much larger the lettering is for the text size of the phone, 1 to
  /// 1.15.
  static double scaleOf(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.15);

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    final light = LibraryLight(
      context.select<CampusClock, double>((c) => (c.hour * 2).floor() / 2),
      dark: context.hues.dark,
    );
    final scale = scaleOf(context);
    return LayoutBuilder(
      builder: (context, box) {
        final flow = ShelfFlow(library, books, width: box.maxWidth, scale: scale);
        return AnimatedContainer(
          duration: context.motion(Moves.brisk),
          curve: Moves.ease,
          height: flow.height,
          clipBehavior: Clip.hardEdge,
          decoration: BoxDecoration(color: light.hollow),
          child: Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: CasePainter(flow, light, (b) => library.available(b.id), scale: scale),
                ),
              ),
              for (final s in flow.spots)
                AnimatedPositioned(
                  key: ValueKey(s.book.id),
                  duration: context.motion(const Duration(milliseconds: 460)),
                  curve: Moves.calm,
                  left: s.box.left,
                  top: s.box.top,
                  width: s.box.width,
                  height: s.box.height,
                  child: Press(
                    onTap: () => onOpen(s.book),
                    give: .94,
                    label:
                        '${s.book.title}, ${library.available(s.book.id)} of ${s.book.copies} in',
                    child: s.isCard
                        ? _OutCard(s.loan!, light: light)
                        : arriving == s.book.id
                        ? _Arriving(child: SpineView(s.book, s.box.size, light: light))
                        : SpineView(s.book, s.box.size, light: light),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Stands in for a book while every copy is out, with the face of whoever
/// brings one back first.
class _OutCard extends StatelessWidget {
  const _OutCard(this.loan, {required this.light});
  final Loan loan;
  final LibraryLight light;

  @override
  Widget build(BuildContext context) {
    final late = loan.daysLate(context.watchNow()) > 0;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: light.on(Paper.mint.day),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          FaceAvatar.of(context.campus.people.byId(loan.personId), size: 27),
          const SizedBox(height: 5),
          Container(
            height: 3,
            margin: const EdgeInsets.symmetric(horizontal: 5),
            color: late ? Hues.stampRed : const Color(0xFF6FB892),
          ),
          const SizedBox(height: 5),
        ],
      ),
    );
  }
}

/// Pushes a new book into the gap that has opened for it.
class _Arriving extends StatefulWidget {
  const _Arriving({required this.child});
  final Widget child;

  @override
  State<_Arriving> createState() => _ArrivingState();
}

class _ArrivingState extends State<_Arriving> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 620));
  Timer? _wait;

  @override
  void initState() {
    super.initState();
    // The page with the card for the new book has to be gone first.
    _wait = Timer(const Duration(milliseconds: 480), () async {
      if (!mounted) return;
      if (context.calm) {
        _c.value = 1;
      } else {
        await _c.forward().orCancel.catchError((_) {});
      }
      if (mounted) Buzz.tap(context);
    });
  }

  @override
  void dispose() {
    _wait?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    child: widget.child,
    builder: (_, child) {
      final t = Moves.spring.transform(_c.value);
      return Opacity(
        opacity: (_c.value * 5).clamp(0, 1),
        child: Transform.translate(
          offset: Offset(0, 38 * (1 - t)),
          child: Transform.scale(
            scale: 1 + .5 * (1 - t),
            alignment: Alignment.bottomCenter,
            child: child,
          ),
        ),
      );
    },
  );
}
