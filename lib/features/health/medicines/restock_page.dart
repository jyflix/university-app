import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/physics.dart';

import '../../../core/core.dart' hide Pill;
import 'glass_art.dart';
import 'heap.dart';
import 'medicine.dart';

/// Fills one glass on the shelf. Hold the box over it and pieces pour in, one
/// for each strip or bottle.
class RestockPage extends StatefulWidget {
  const RestockPage(this.name, {super.key});
  final String name;

  @override
  State<RestockPage> createState() => _RestockPageState();
}

class _RestockPageState extends State<RestockPage> with TickerProviderStateMixin {
  /// The most that fits into one glass.
  static const _most = 120;

  late final int _had = context.campus.health.shelf[widget.name] ?? 0;
  late final _medicine = Medicine.of(widget.name);
  Heap? _heap;
  int _more = 0;

  /// Where the box is held across the glass, from 0 at the left to 1 at the right.
  /// [_tip] is how far it is tipped over: 0 is upright, 1 is pouring.
  late final _hold = AnimationController.unbounded(vsync: this, value: .5);
  late final _tip = AnimationController.unbounded(vsync: this);

  /// Whether a finger holds the box.
  bool _held = false;

  /// How many pieces of 'Add ten' have still to fall.
  int _due = 0;
  int _poured = 0;
  Timer? _next;

  int get _room => math.max(0, _most - _had - _more);

  @override
  void dispose() {
    _next?.cancel();
    _hold.dispose();
    _tip.dispose();
    _heap?.dispose();
    super.dispose();
  }

  /// Moves one [part] of the box, its place or its tilt, to a new value on a
  /// spring.
  void _move(AnimationController part, double to, {double stiffness = 300, double damping = 20}) {
    if (context.calm) {
      part.value = to;
    } else {
      part.animateWith(
        SpringSimulation(
          SpringDescription(mass: 1, stiffness: stiffness, damping: damping),
          part.value,
          to,
          part.velocity,
        ),
      );
    }
  }

  void _over(double x) => _move(_hold, x.clamp(0.0, 1.0), stiffness: 520, damping: 40);

  void _start(double x) {
    if (_room == 0) return;
    _held = true;
    _over(x);
    _pour();
  }

  void _ten() {
    final n = math.min(10, _room - _due);
    if (context.calm) {
      _heap!.lay(n);
      setState(() => _more += n);
      return;
    }
    _due += n;
    if (_due == n && !_held) _pour();
  }

  /// Tips the box. The first piece falls a moment later, when it has turned.
  void _pour() {
    _poured = 0;
    _move(_tip, 1);
    _next?.cancel();
    _next = Timer(context.motion(const Duration(milliseconds: 110)), _drip);
  }

  void _drip() {
    if (_room == 0 || !_held && _due == 0) return _back();
    if (!_held) {
      // For 'Add ten' the box moves by itself, from side to side.
      _due--;
      _over(.5 - .32 * math.cos(_poured * .34));
    }
    _one();
    // The longer you hold it, the faster it comes.
    _next = Timer(Duration(milliseconds: _held ? math.max(34, 130 - _poured * 6) : 52), _drip);
  }

  void _one() {
    final heap = _heap!;
    context.calm ? heap.lay(1) : heap.drop(heap.box.left + heap.box.width * _across(_hold.value));
    _poured++;
    setState(() => _more++);
  }

  void _letGo() {
    if (!_held) return;
    _held = false;
    // A short tap ends before the first piece falls. It still adds one.
    if (_poured == 0) _one();
    if (_due == 0) _back();
  }

  void _back() {
    _next?.cancel();
    _held = false;
    _due = 0;
    _move(_tip, 0, damping: 17);
  }

  void _out() {
    _back();
    _heap!.keep(math.min(_had, _most));
    setState(() => _more = 0);
  }

  void _save() {
    Buzz.thud(context);
    context.campus.health.restock(widget.name, _more + _due);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final light = IndoorLight.of(context);
    final asked = _had == 0
        ? 'None on the shelf yet'
        : '${howMany(_had, widget.name)} on the shelf';
    final hint = _room == 0
        ? 'No more fits'
        : (_more == 0 ? 'Hold your finger over the glass and it pours.' : 'with the new ones');
    return ScenePage(
      title: widget.name,
      height: 470,
      share: .58,
      picture: 218,
      ink: light.ink,
      edge: SceneEdge.flat,
      headline: SceneTitle(widget.name, below: asked, ink: light.ink),
      scene: (context, clear) => LayoutBuilder(
        builder: (context, box) {
          final size = box.biggest;
          final wide = math.min(size.width * .56, (size.height - clear - 78) * .92);
          final glass = Rect.fromLTRB(
            size.width / 2 - wide / 2,
            clear + 62,
            size.width / 2 + wide / 2,
            size.height - 26,
          );
          final heap = _heap ??= Heap(
            this,
            box: glass.deflate(5),
            radius: math.sqrt(glass.width * glass.height * .76 / _most / math.pi),
            lying: math.min(_had, _most),
            onKnock: () => mounted ? Buzz.tick(context) : null,
          );
          return EagerDrag(
            catches: (at) => at.dy > clear,
            onStart: (at) => _start((at.dx / size.width).clamp(0, 1)),
            onMove: (d) => _over(d.localPosition.dx / size.width),
            onEnd: (_) => _letGo(),
            child: Semantics(
              label: 'The glass, ${howMany(_had + _more, widget.name)}',
              onTapHint: 'Add ten',
              onTap: _room == 0 ? null : _ten,
              child: RepaintBoundary(
                child: CustomPaint(
                  size: size,
                  painter: _PourPainter(heap, _hold, _tip, _medicine, glass, light),
                ),
              ),
            ),
          );
        },
      ),
      footer: CampusButton(
        _more == 0 ? 'Nothing added yet' : 'Put ${howMany(_more, widget.name)} on the shelf',
        icon: _more == 0 ? null : Icons.check_rounded,
        onTap: _more == 0 ? null : _save,
      ),
      children: [
        const SizedBox(height: 14),
        Row(
          children: [
            RollingNumber(
              _had + _more,
              style: T.figureLarge,
              duration: const Duration(milliseconds: 240),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Swap(
                up: 8,
                alignment: Alignment.centerLeft,
                child: Text(hint, key: ValueKey(hint), style: T.body.tint(context.hues.inkSoft)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: CampusButton(
                'Add ten',
                icon: Icons.add_rounded,
                small: true,
                tone: Tone.quiet,
                onTap: _room == 0 ? null : _ten,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: CampusButton(
                'Take them out',
                small: true,
                tone: Tone.quiet,
                onTap: _more == 0 ? null : _out,
              ),
            ),
          ],
        ),
        if (_medicine.use.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text('Good for', style: T.small.tint(context.hues.inkSoft)),
          const SizedBox(height: 2),
          Text(_medicine.use, style: T.lead.tint(context.hues.ink)),
        ],
      ],
    );
  }
}

/// Where the mouth of the box is when it is held at [x], as a share of the width
/// of the glass. It keeps clear of both sides.
double _across(double x) => .2 + .6 * x;

/// The shelf, the glass and the box that pours into it.
class _PourPainter extends CustomPainter {
  _PourPainter(this.heap, this.hold, this.tip, this.medicine, this.glass, this.light)
    : super(repaint: Listenable.merge([heap, hold, tip]));
  final Heap heap;
  final AnimationController hold, tip;
  final Medicine medicine;
  final Rect glass;
  final IndoorLight light;

  @override
  void paint(Canvas canvas, Size size) {
    paintTiles(canvas, Offset.zero & size, light);
    final p = Paint(), shelf = glass.bottom;
    canvas
      ..drawRect(
        Rect.fromLTRB(0, shelf, size.width, size.height),
        p..color = light.on(const Color(0xFFB98547)),
      )
      ..drawRect(
        Rect.fromLTRB(0, shelf, size.width, shelf + 8),
        p..color = light.on(const Color(0xFFE8BE84)),
      )
      ..drawOval(
        Rect.fromCenter(
          center: glass.bottomCenter + const Offset(10, 3),
          width: glass.width * 1.1,
          height: 10,
        ),
        p..color = const Color(0x33102A20),
      );
    // An open glass, whatever its shape on the shelf: the lid is off.
    canvas.drawPath(
      glassPath(Glass.jar, glass),
      p..color = light.on(const Color(0xFFE6F6F1)).withValues(alpha: light.night ? .2 : .6),
    );
    void piece(Pill pill) {
      canvas
        ..save()
        ..translate(pill.at.dx, pill.at.dy)
        ..rotate(pill.angle);
      paintPiece(canvas, medicine, heap.radius, light, seed: pill.seed * 3);
      canvas.restore();
    }

    bool above(Pill pill) => pill.at.dy < glass.top + 30;
    canvas
      ..save()
      ..clipPath(glassPath(Glass.jar, glass.deflate(2)));
    heap.pills.where((pill) => !above(pill)).forEach(piece);
    canvas.restore();
    heap.pills.where(above).forEach(piece);
    paintGlassFront(canvas, Glass.jar, glass, light);
    canvas.drawRRect(
      RRect.fromLTRBR(
        glass.left - 5,
        glass.top - 5,
        glass.right + 5,
        glass.top + 6,
        const Radius.circular(6),
      ),
      p..color = const Color(0xFFFFFFFF).withValues(alpha: light.night ? .4 : .85),
    );
    _carton(canvas, p);
  }

  void _carton(Canvas canvas, Paint p) {
    final t = tip.value;
    final mouth = Offset(glass.left + glass.width * _across(hold.value), glass.top - 17);
    canvas
      ..save()
      // Lifted off the rim, then over.
      ..translate(mouth.dx + 6 * (1 - t), mouth.dy + 5 * (1 - t))
      ..rotate(ui.lerpDouble(-.1, -.74, t)! + hold.velocity.clamp(-4, 4) * .035);
    const w = 64.0, h = 40.0;
    // The box turns around its open end, which stays over the glass.
    canvas
      ..translate(0, -h * .5)
      ..drawRRect(
        RRect.fromLTRBR(0, 0, w, h, const Radius.circular(4)),
        p..color = light.on(const Color(0xFFFFFBF2)),
      )
      ..drawRect(const Rect.fromLTRB(0, h * .62, w, h), p..color = light.on(boxColor(medicine)))
      ..drawPath(
        Path()
          ..addPolygon(const [Offset(0, 0), Offset(-12, -7), Offset(-9, 3), Offset(0, 9)], true),
        p..color = light.on(const Color(0xFFE4DCC8)),
      )
      ..drawRect(
        const Rect.fromLTRB(w * .62, 8, w * .8, 12.5),
        p..color = light.on(const Color(0xFF35A06F)),
      )
      ..drawRect(const Rect.fromLTRB(w * .68, 3.5, w * .74, 17), p)
      ..restore();
  }

  @override
  bool shouldRepaint(_PourPainter old) =>
      old.heap != heap || old.glass != glass || old.light != light;
}

/// Paints the green tiles on the wall behind the medicines.
void paintTiles(Canvas canvas, Rect r, IndoorLight light) {
  canvas.drawRect(r, Paint()..color = light.wall(const Color(0xFFCDEBDD)));
  final line = Paint()
    ..strokeWidth = 1.4
    ..color = light.wall(const Color(0xFFB7DECC));
  for (var y = r.bottom - 26; y > r.top; y -= 38) {
    canvas.drawLine(Offset(r.left, y), Offset(r.right, y), line);
  }
  for (var x = r.left + 19; x < r.right; x += 38) {
    canvas.drawLine(Offset(x, r.top), Offset(x, r.bottom), line);
  }
}
