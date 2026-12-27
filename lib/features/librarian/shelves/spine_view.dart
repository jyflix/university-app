import '../../../core/core.dart';

/// The spine of a book as a widget. Its lettering is laid out once and not on
/// every frame.
class SpineView extends StatefulWidget {
  const SpineView(this.book, this.size, {super.key, required this.light});
  final Book book;
  final Size size;
  final LibraryLight light;

  @override
  State<SpineView> createState() => _SpineViewState();
}

class _SpineViewState extends State<SpineView> {
  late SpineArt _art = _make();

  SpineArt _make() => SpineArt(widget.book, widget.size, light: widget.light.on);

  @override
  void didUpdateWidget(SpineView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.book == widget.book &&
        oldWidget.size == widget.size &&
        oldWidget.light == widget.light) {
      return;
    }
    _art.dispose();
    _art = _make();
  }

  @override
  void dispose() {
    _art.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(size: widget.size, painter: _SpineViewPainter(_art)),
  );
}

class _SpineViewPainter extends CustomPainter {
  _SpineViewPainter(this.art);
  final SpineArt art;

  @override
  void paint(Canvas canvas, Size size) => art.paint(canvas);

  @override
  bool shouldRepaint(_SpineViewPainter old) => old.art != art;
}
