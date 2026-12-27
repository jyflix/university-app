import 'dart:async';
import 'dart:math' as math;

import '../../../core/core.dart';
import 'kite_flight.dart';
import 'kite_paint.dart';
import 'roof_paint.dart';
import 'ward_day.dart';

/// Lets the page below send a message up the string.
class KiteString {
  _KiteSceneState? _scene;

  /// Runs a paper message up to the kite and calls [onDelivered] when it gets
  /// there. At night, or without motion, [onDelivered] is called at once; at
  /// night the lamp in the student's window blinks as well.
  void send(VoidCallback onDelivered) =>
      _scene == null ? onDelivered() : _scene!._send(onDelivered);
}

/// The guardian on the roof of their house, flying a kite, at the present hour.
/// The kite stands for the student: where it flies says where they are, the
/// bows on its tail are their day, and pulling it down sends them a greeting.
class KiteScene extends StatefulWidget {
  const KiteScene({
    super.key,
    required this.height,
    required this.day,
    required this.hour,
    required this.string,
    required this.headline,
    required this.onTug,
    required this.hint,
  });

  /// Its height at rest. It is taller while the page is pulled down, and the
  /// headline sinks by the difference.
  final double height;
  final WardDay day;
  final double hour;
  final KiteString string;

  /// The words over the picture. The kite stays below them.
  final SceneTitle headline;

  /// Called when the kite was pulled far enough and let go, or when the
  /// student's window was tapped at night.
  final VoidCallback onTug;

  /// Shows that the kite can be pulled.
  final bool hint;

  @override
  State<KiteScene> createState() => _KiteSceneState();
}

class _KiteSceneState extends State<KiteScene> with SingleTickerProviderStateMixin {
  KiteFlight? _flight;
  late final _blink = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );
  Timer? _hush;
  DayMark? _picked;
  Offset _tagAt = Offset.zero;
  bool _taut = false;
  bool _pulled = false;

  /// How many pixels the kite has to be pulled down for a greeting to be sent.
  static const _enough = 46.0;

  @override
  void initState() {
    super.initState();
    widget.string._scene = this;
  }

  @override
  void didUpdateWidget(KiteScene old) {
    super.didUpdateWidget(old);
    old.string._scene = null;
    widget.string._scene = this;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final time = Ambient.of(context);
    (_flight ??= KiteFlight(time))
      ..time = time
      ..calm = context.calm;
  }

  @override
  void dispose() {
    _hush?.cancel();
    _flight?.dispose();
    _blink.dispose();
    if (widget.string._scene == this) widget.string._scene = null;
    super.dispose();
  }

  void _send(VoidCallback onDelivered) {
    if (context.calm) return onDelivered();
    if (widget.day.spot == Spot.night) {
      _blink.forward(from: 0);
      Buzz.tap(context);
      return onDelivered();
    }
    Buzz.tick(context);
    _flight!
      ..onDelivered = () {
        if (!mounted) return;
        Buzz.thud(context);
        final box = context.findRenderObject()! as RenderBox;
        PetalBurst.fire(
          context,
          Flowers.amaltas,
          at: box.localToGlobal(_flight!.kite),
          count: 18,
          power: .8,
        );
        onDelivered();
      }
      ..sendNote();
  }

  void _grab(Offset at) {
    _taut = false;
    _read(null);
    Buzz.tick(context);
    _flight!.grab(at);
    if (!_pulled) setState(() => _pulled = true);
  }

  void _move(Offset at) {
    final flight = _flight!..drag(at);
    final taut = flight.pull > _enough;
    if (taut != _taut) {
      _taut = taut;
      Buzz.tap(context);
    }
  }

  void _letGo(Offset speed) {
    final flight = _flight!;
    if (!flight.held) return;
    final tugged = _taut && flight.note == null;
    flight.letGo(speed);
    _taut = false;
    if (tugged) widget.onTug();
  }

  /// Shows a small paper tag beside bow [i] for a while, or takes it away when
  /// [i] is null.
  void _read(int? i) {
    _hush?.cancel();
    if (i == null) {
      if (_picked != null) setState(() => _picked = null);
      return;
    }
    Buzz.tick(context);
    setState(() {
      _picked = widget.day.marks[i];
      _tagAt = _flight!.bow(i).$1;
    });
    _hush = Timer(const Duration(seconds: 6), () {
      if (mounted) setState(() => _picked = null);
    });
  }

  /// The lines of the headline as they will be set, so the kite can fly beside
  /// the short ones and below the rest.
  List<Rect> _words(BuildContext context, double width, double sunk) {
    final t = widget.headline;
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15);
    var y = SceneTitle.topOf(context) + sunk;
    final out = <Rect>[];
    void add(String? s, TextStyle style, int lines, double after) {
      if (s == null) return;
      final p = TextPainter(
        text: TextSpan(text: s, style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: lines,
      )..layout(maxWidth: width - Gap.page * 2);
      for (final l in p.computeLineMetrics()) {
        out.add(Rect.fromLTWH(Gap.page, y, l.width, l.height));
        y += l.height;
      }
      p.dispose();
      y += after;
    }

    add(t.above, T.label.size(16), 1, 3);
    add(t.line, T.hero.size(t.size), 3, 6);
    add(t.below, T.body.size(16).weight(520), 2, 0);
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final day = widget.day;
    final night = day.spot == Spot.night;
    final dim = context.hues.dark ? .22 : 0.0;
    final tone = SkyTone.at(widget.hour, dim: dim);
    final flight = _flight!;
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        final words = _words(context, size.width, math.max(0, size.height - widget.height));
        final plan = RoofPlan(size, night: night, sky: words.last.bottom);
        flight.setUp(
          size: size,
          words: words,
          wall: plan.wall,
          roofs: plan.roofs,
          hand: night ? plan.reel : plan.hand,
          spot: day.spot,
          bows: day.marks.length,
          still: context.calm,
        );
        final picked = _picked == null ? -1 : day.marks.indexWhere((m) => m.id == _picked!.id);
        return Semantics(
          container: true,
          label:
              'A kite over the roofs. ${day.line}. ${day.below}. On its tail: ${day.marks.map((m) => '${m.title}, ${m.told}').join('. ')}',
          onTap: widget.onTug,
          onTapHint: night ? 'say good night' : 'tug the string',
          child: ExcludeSemantics(
            child: EagerDrag(
              catches: flight.catches,
              onStart: _grab,
              onMove: (d) => _move(d.localPosition),
              onEnd: _letGo,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (d) => night && (d.localPosition - plan.window).distance < 34
                    ? widget.onTug()
                    : _read(flight.bowAt(d.localPosition, day.marks.length)),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // With this seed clouds and stars keep clear of the headline.
                    Sky(
                      hour: widget.hour,
                      dim: dim,
                      horizon: .82,
                      peak: .54,
                      clouds: 4,
                      seed: 17371,
                    ),
                    RepaintBoundary(
                      child: CustomPaint(
                        painter: TownPainter(
                          plan: plan,
                          hour: widget.hour,
                          dim: dim,
                          home: night || day.spot == Spot.room,
                          blink: _blink,
                        ),
                      ),
                    ),
                    RepaintBoundary(
                      child: CustomPaint(
                        painter: RoofPainter(
                          plan: plan,
                          hour: widget.hour,
                          dim: dim,
                          time: flight.time,
                        ),
                      ),
                    ),
                    RepaintBoundary(
                      child: CustomPaint(
                        painter: KitePainter(
                          flight: flight,
                          marks: day.marks,
                          face: day.ward.face,
                          tone: tone,
                          picked: picked < 0 ? null : picked,
                          hint: widget.hint && !_pulled && !night && !context.calm,
                          spool: plan.reel - const Offset(0, 3),
                        ),
                      ),
                    ),
                    if (_picked case final m?)
                      _Tag(m, at: _tagAt, size: size, beside: !night, onClose: () => _read(null)),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The paper tag that says what one bow stands for.
class _Tag extends StatelessWidget {
  const _Tag(
    this.mark, {
    required this.at,
    required this.size,
    required this.beside,
    required this.onClose,
  });
  final DayMark mark;
  final Offset at;
  final Size size;

  /// Whether the tag stands to the left of the bow. It does where there is room,
  /// so that it does not cover the rest of the tail.
  final bool beside;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    const width = 206.0;
    final aside = beside && at.dx - width - 22 >= 10;
    final left = aside
        ? at.dx - width - 22
        : (at.dx - width / 2).clamp(12.0, math.max<double>(12, size.width - width - 12));
    final slip = Slip(
      paper: Paper.white,
      lift: .8,
      padding: const EdgeInsets.fromLTRB(13, 10, 13, 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            mark.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: T.lead.size(15.5).tint(Hues.slipInk),
          ),
          const SizedBox(height: 1),
          Text(
            mark.told.replaceFirst('. ', '.\n'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: T.small
                .weight(540)
                .tint(mark.state == MarkState.missed ? Hues.stampRed : Hues.slipInkSoft),
          ),
        ],
      ),
    );
    return Positioned(
      left: left,
      width: width,
      top: aside ? at.dy - 26 : null,
      bottom: aside ? null : size.height - at.dy + 20,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.15,
        child: Appear(
          key: ValueKey(mark.id),
          from: aside ? const Offset(12, 0) : const Offset(0, 10),
          scale: .8,
          curve: Moves.bouncy,
          child: Press(
            onTap: mark.link == null ? onClose : () => context.openLink(mark.link!),
            child: slip,
          ),
        ),
      ),
    );
  }
}
