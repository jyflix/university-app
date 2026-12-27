import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import '../../../core/core.dart';
import 'face_sheet.dart';
import 'hall_layout.dart';
import 'hall_motion.dart';
import 'hall_palette.dart';
import 'hall_room.dart';
import 'hall_rows.dart';

/// The lecture hall as you see it from the desk: a green board at the top,
/// the tree outside the window, and the class on its benches.
///
/// It only shows and reports. What a touch means is up to the page.
class Hall extends StatefulWidget {
  const Hall({
    super.key,
    required this.people,
    required this.seat,
    required this.boardBottom,
    required this.hour,
    this.rows = 4,
    this.low = false,
    this.named = false,
    this.hint = false,
    this.anyWay = false,
    this.open = false,
    this.spot,
    this.dots = const {},
    this.tag,
    this.onSweep,
    this.onTap,
    this.onHold,
    this.label = 'The lecture hall',
  });

  final List<Person> people;

  /// What the seat of the person at index [i] of [people] should look like.
  final Seat Function(int i) seat;

  /// Where the green board ends, from the top.
  final double boardBottom;

  /// The hour of the day, with fractions. It lights the sky in the window.
  final double hour;
  final int rows;

  /// Lights down, between classes.
  final bool low;

  /// Writes first names on the benches.
  final bool named;

  /// Shows a finger sweeping along the front bench.
  final bool hint;

  /// Sweeps may start in any direction. Leave off inside a scrolling page.
  final bool anyWay;

  /// The register lies open on the desk.
  final bool open;

  /// Where the spotlight is that picks somebody at random. Null without one.
  final ValueNotifier<HallSpot?>? spot;

  /// Seats with a chalk dot: they had their turn.
  final Set<int> dots;

  /// What the label above a touched face says.
  final String Function(int i)? tag;
  final ValueChanged<int>? onSweep;
  final ValueChanged<int>? onTap;
  final ValueChanged<int>? onHold;
  final String label;

  /// The [boardBottom] that leaves room for the top bar and for [lines] pixels of
  /// writing. The default is enough for three lines.
  static double boardBottomFor(BuildContext context, {double lines = 99}) =>
      MediaQuery.paddingOf(context).top +
      66 +
      lines * MediaQuery.textScalerOf(context).scale(10).clamp(10, 11.5) / 10;

  /// The board covers this share of the width. The window has the rest.
  static const boardWide = .775;

  /// Whether names fit on the benches of a hall of this [height], under a board
  /// with room for all three lines.
  static bool fitsNames(BuildContext context, double height, int rows) =>
      (height - boardBottomFor(context) - 35) / rows > _nameRow;

  /// The height a row needs, in pixels, for names on its bench.
  static const _nameRow = 58.0;

  @override
  State<Hall> createState() => _HallState();
}

/// Where a spotlight is: [t] of the way between two seats. It narrows as
/// [tight] goes from 0 to 1.
typedef HallSpot = ({int from, int to, double t, double tight});

class _HallState extends State<Hall> with TickerProviderStateMixin {
  late final _motion = HallMotion(this);
  late final _dimmer = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  final _dim = ValueNotifier<double>(0);
  final _light = ValueNotifier<(Offset, double)?>(null);
  final _tag = ValueNotifier<int?>(null);
  late final AppLifecycleListener _life;
  Timer? _hideTag;
  FaceSheet? _sheet;
  List<TextPainter>? _names;
  HallLayout? _layout;
  Offset? _finger;
  bool _begun = false;

  @override
  void initState() {
    super.initState();
    _dimmer.addListener(() => _dim.value = Curves.easeInOut.transform(_dimmer.value));
    widget.spot?.addListener(_aimLight);
    // Pictures kept on the graphics card may be gone after a pause.
    _life = AppLifecycleListener(onResume: () => setState(_paintFaces));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _paintFaces();
    _paintNames();
    _motion.aim(widget.people, widget.seat, calm: context.calm || !_begun, across: _across);
    if (!_begun) _dimmer.value = widget.low ? 1 : 0;
    _dim.value = Curves.easeInOut.transform(_dimmer.value);
    _begun = true;
  }

  @override
  void didUpdateWidget(Hall old) {
    super.didUpdateWidget(old);
    if (old.spot != widget.spot) {
      old.spot?.removeListener(_aimLight);
      widget.spot?.addListener(_aimLight);
    }
    if (old.people.length != widget.people.length ||
        (widget.people.isNotEmpty && old.people.firstOrNull?.id != widget.people.first.id)) {
      _paintFaces();
      _paintNames();
    }
    _motion.aim(widget.people, widget.seat, calm: context.calm, across: _across);
    if (old.low != widget.low) {
      if (context.calm) {
        _dimmer.value = widget.low ? 1 : 0;
      } else {
        widget.low ? _dimmer.forward() : _dimmer.reverse();
      }
    }
  }

  @override
  void dispose() {
    widget.spot?.removeListener(_aimLight);
    _life.dispose();
    _hideTag?.cancel();
    _motion.dispose();
    _dimmer.dispose();
    _sheet?.dispose();
    _forgetNames();
    for (final n in [_dim, _light, _tag]) {
      n.dispose();
    }
    super.dispose();
  }

  void _paintFaces() {
    _sheet?.dispose();
    final cell = (68 * MediaQuery.devicePixelRatioOf(context)).clamp(96, 220).round();
    _sheet = widget.people.isEmpty
        ? null
        : FaceSheet(
            widget.people,
            cell,
            grey: context.hues.dark ? const Color(0xFF5B4350) : const Color(0xFF9A7362),
          );
  }

  void _forgetNames() {
    for (final t in _names ?? const <TextPainter>[]) {
      t.dispose();
    }
    _names = null;
  }

  void _paintNames() {
    _forgetNames();
    if (!widget.named) return;
    final ink = HallPalette.of(context).plate;
    _names = [
      for (final p in widget.people)
        TextPainter(
          text: TextSpan(
            text: p.first,
            style: T.style(12.5, 640, width: 80, height: 1.1).tint(ink),
          ),
          textDirection: TextDirection.ltr,
          maxLines: 1,
          ellipsis: '…',
        ),
    ];
    if (_layout case final l? when l.people == widget.people.length) _fitNames(l);
  }

  /// A name is never wider than its seat.
  void _fitNames(HallLayout l) {
    for (final (i, t) in (_names ?? const <TextPainter>[]).indexed) {
      t.layout(maxWidth: l.rowOf(i).pitch - 4);
    }
  }

  /// How far a seat is from the left wall, from 0 to 1.
  double _across(int i) => switch (_layout) {
    final l? when i < l.people => l.deskAt(i).dx / l.size.width,
    _ => 0,
  };

  void _aimLight() {
    final at = widget.spot?.value, l = _layout;
    if (at == null || l == null || widget.people.isEmpty) {
      _light.value = null;
      return;
    }
    final face = lerpDouble(l.rowOf(at.from).face, l.rowOf(at.to).face, at.t)!;
    _light.value = (
      Offset.lerp(l.faceAt(at.from), l.faceAt(at.to), at.t)!,
      face * (1.35 - .6 * at.tight),
    );
  }

  void _show(int seat) {
    if (widget.tag == null) return;
    _tag.value = seat;
    _hideTag?.cancel();
    _hideTag = Timer(const Duration(milliseconds: 1500), () => _tag.value = null);
  }

  void _pass(int? seat) {
    if (seat == null || seat >= widget.people.length || seat == _tag.value) return;
    widget.onSweep!(seat);
    _show(seat);
  }

  void _start(Offset at) {
    _finger = at;
    _tag.value = null;
    _pass(_layout?.seatAt(at));
  }

  /// A quick finger skips over faces, so everything between two reports counts.
  void _move(Offset at) {
    final from = _finger ?? at;
    final steps = math.max(1, ((at - from).distance / 9).ceil());
    for (var i = 1; i <= steps; i++) {
      _pass(_layout?.seatAt(Offset.lerp(from, at, i / steps)!));
    }
    _finger = at;
  }

  void _tap(Offset at, ValueChanged<int>? then) {
    final seat = _layout?.seatAt(at);
    if (seat == null || seat >= widget.people.length || then == null) return;
    then(seat);
    _show(seat);
  }

  @override
  Widget build(BuildContext context) {
    final look = HallPalette.of(context);
    final time = Ambient.of(context);
    final tone = SkyTone.at(widget.hour, dim: context.hues.dark ? .22 : 0);
    final sweep = widget.onSweep != null;
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        final right = size.width * Hall.boardWide;
        final bottom = widget.boardBottom;
        final window = Rect.fromLTRB(
          right + 19,
          MediaQuery.paddingOf(context).top + 64,
          size.width + 16,
          bottom + 2,
        );
        final light = window.height > 50;
        final desk = size.height < 400 ? 40.0 : 50.0;
        final layout = _layout = _layoutFor(
          size,
          top: bottom + (size.height < 400 ? 5 : 10),
          bottom: size.height - desk * .5,
        );
        return Semantics(
          label: widget.label,
          image: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: widget.onTap == null ? null : (d) => _tap(d.localPosition, widget.onTap),
            onLongPressStart: widget.onHold == null
                ? null
                : (d) => _tap(d.localPosition, widget.onHold),
            onPanStart: sweep && widget.anyWay ? (d) => _start(d.localPosition) : null,
            onPanUpdate: sweep && widget.anyWay ? (d) => _move(d.localPosition) : null,
            onHorizontalDragStart: sweep && !widget.anyWay ? (d) => _start(d.localPosition) : null,
            onHorizontalDragUpdate: sweep && !widget.anyWay ? (d) => _move(d.localPosition) : null,
            child: ClipRect(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  RepaintBoundary(
                    child: CustomPaint(
                      painter: HallRoomPainter(
                        palette: look,
                        boardBottom: bottom,
                        boardRight: right,
                      ),
                    ),
                  ),
                  if (light)
                    Positioned.fromRect(
                      rect: window,
                      child: HallWindow(hour: widget.hour, palette: look),
                    ),
                  RepaintBoundary(
                    child: CustomPaint(
                      painter: HallRowsPainter(
                        layout: layout,
                        motion: _motion,
                        sheet: _sheet,
                        palette: look,
                        time: time,
                        dim: _dim,
                        spot: widget.spot == null ? null : _light,
                        names: layout.plates ? _names : null,
                        dots: widget.dots,
                      ),
                    ),
                  ),
                  if (light)
                    IgnorePointer(
                      child: AnimatedBuilder(
                        animation: _dim,
                        builder: (_, _) => RepaintBoundary(
                          child: CustomPaint(
                            painter: WindowLight(
                              from: window,
                              time: time,
                              strength:
                                  (1 - tone.night) *
                                  (1 + _dim.value * (widget.spot == null ? .3 : -.8)),
                              color: Color.lerp(const Color(0xFFFFF4D6), tone.low, .35)!,
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (widget.hint)
                    IgnorePointer(
                      child: RepaintBoundary(
                        child: CustomPaint(painter: _HintPainter(layout, time)),
                      ),
                    ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: desk,
                    child: IgnorePointer(
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(end: widget.open ? 1 : 0),
                        duration: context.motion(Moves.settle),
                        curve: Moves.inOut,
                        builder: (_, open, _) => CustomPaint(
                          painter: TeacherDeskPainter(look, open: open, bare: layout.plates),
                        ),
                      ),
                    ),
                  ),
                  if (widget.tag case final tag?)
                    _Tag(
                      key: ValueKey(widget.people.firstOrNull?.id),
                      _tag,
                      text: tag,
                      at: (i) => layout.deskAt(i) - Offset(0, layout.rowOf(i).face * .86),
                      within: size.width,
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  HallLayout _layoutFor(Size size, {required double top, required double bottom}) {
    final was = _layout;
    if (was != null &&
        was.size == size &&
        was.top == top &&
        was.people == widget.people.length &&
        was.rows.length == widget.rows) {
      return was;
    }
    final plates = widget.named && (bottom - top) / widget.rows > Hall._nameRow;
    final now = HallLayout(
      size: size,
      people: widget.people.length,
      top: top,
      bottom: bottom,
      rows: widget.rows,
      plates: plates,
    );
    _fitNames(now);
    return now;
  }
}

/// The name over a touched face. It pops up, slides along with the finger, and
/// goes when nobody was touched for a while.
class _Tag extends StatefulWidget {
  const _Tag(this.seat, {super.key, required this.text, required this.at, required this.within});
  final ValueNotifier<int?> seat;
  final String Function(int seat) text;
  final Offset Function(int seat) at;
  final double within;

  @override
  State<_Tag> createState() => _TagState();
}

class _TagState extends State<_Tag> {
  /// The seat it is over, or was over last.
  int? _over;
  bool _up = false;

  /// Counts the times it popped up, so it never slides in from an old place.
  int _times = 0;

  @override
  void initState() {
    super.initState();
    widget.seat.addListener(_turn);
  }

  @override
  void dispose() {
    widget.seat.removeListener(_turn);
    super.dispose();
  }

  void _turn() => setState(() {
    final seat = widget.seat.value;
    if (seat != null && !_up) _times++;
    _over = seat ?? _over;
    _up = seat != null;
  });

  @override
  Widget build(BuildContext context) {
    final over = _over;
    if (over == null) return const SizedBox.shrink();
    return TweenAnimationBuilder<Offset>(
      key: ValueKey(_times),
      tween: Tween(end: widget.at(over)),
      duration: context.motion(const Duration(milliseconds: 120)),
      curve: Curves.easeOut,
      builder: (_, at, child) =>
          CustomSingleChildLayout(delegate: _Above(at, widget.within), child: child),
      child: IgnorePointer(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: _up ? 1 : 0),
          duration: context.motion(Moves.quick),
          curve: Moves.ease,
          builder: (_, k, child) => Opacity(
            opacity: k,
            child: Transform.scale(
              scale: .7 + .3 * k,
              alignment: Alignment.bottomCenter,
              child: child,
            ),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xFFFFFDF6),
              borderRadius: BorderRadius.circular(9),
              boxShadow: const [
                BoxShadow(color: Color(0x401C1030), blurRadius: 8, offset: Offset(0, 3)),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 5, 10, 6),
              child: Text(
                widget.text(over),
                maxLines: 1,
                style: T.label.size(14).tint(Hues.slipInk),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Above extends SingleChildLayoutDelegate {
  _Above(this.at, this.within);
  final Offset at;
  final double within;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints box) =>
      BoxConstraints(maxWidth: within - 24);

  @override
  Offset getPositionForChild(Size size, Size child) => Offset(
    (at.dx - child.width / 2).clamp(10, size.width - child.width - 10),
    at.dy - child.height - 2,
  );

  @override
  bool shouldRelayout(_Above old) => old.at != at || old.within != within;
}

/// A painted finger that shows how to sweep: along the front bench, again and
/// again.
class _HintPainter extends CustomPainter {
  _HintPainter(this.layout, this.time) : super(repaint: time);
  final HallLayout layout;
  final ValueNotifier<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    final r = layout.rows.last;
    if (r.count < 2) return;
    final t = time.value * .42 % 1.35;
    final go = Curves.easeInOut.transform((t / .85).clamp(0, 1));
    final fade = (1 - (t - .85) / .3).clamp(0.0, 1.0) * (t / .08).clamp(0.0, 1.0);
    Offset at(double k) {
      final x = size.width * (.12 + .76 * k);
      return Offset(x, r.desk + layout.bend(r, x) - r.face * .3);
    }

    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var k = 0.0; k < go; k += .05) {
      path.lineTo(at(k).dx, at(k).dy);
    }
    path.lineTo(at(go).dx, at(go).dy);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 13
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = HallPalette.chalk.withValues(alpha: .34 * fade),
    );
    canvas
      ..drawCircle(at(go), 15, Paint()..color = HallPalette.chalk.withValues(alpha: .5 * fade))
      ..drawCircle(at(go), 9, Paint()..color = HallPalette.chalk.withValues(alpha: .95 * fade));
  }

  @override
  bool shouldRepaint(_HintPainter old) => old.layout != layout;
}
