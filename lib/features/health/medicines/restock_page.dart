import 'dart:async';
import 'dart:math' as math;

import '../../../core/core.dart';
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

class _RestockPageState extends State<RestockPage> with SingleTickerProviderStateMixin {
  /// More does not fit into one glass.
  static const _most = 120;

  late final int _had = context.campus.health.shelf[widget.name] ?? 0;
  late final _medicine = Medicine.of(widget.name);
  Heap? _heap;
  int _more = 0;

  /// The box: where it is held, and whether it pours.
  final _box = ValueNotifier<({double x, bool pours})>((x: .5, pours: false));
  Timer? _pour;
  int _poured = 0;

  int get _room => math.max(0, _most - _had - _more);

  @override
  void dispose() {
    _pour?.cancel();
    _box.dispose();
    _heap?.dispose();
    super.dispose();
  }

  void _start(double x) {
    if (_room == 0) return;
    _poured = 0;
    _box.value = (x: x, pours: true);
    _drip();
  }

  /// The longer it pours, the faster it comes.
  void _drip() {
    _pour?.cancel();
    if (!mounted || !_box.value.pours) return;
    if (_room == 0) return _stop();
    final heap = _heap!, at = _box.value.x;
    heap.drop(heap.box.left + heap.box.width * (.2 + .6 * at));
    setState(() => _more++);
    _pour = Timer(Duration(milliseconds: math.max(34, 130 - ++_poured * 6)), _drip);
  }

  void _stop() {
    _pour?.cancel();
    _box.value = (x: _box.value.x, pours: false);
  }

  Future<void> _ten() async {
    final n = math.min(10, _room);
    if (context.calm) {
      _heap!.lay(n);
      setState(() => _more += n);
      return;
    }
    for (var i = 0; i < n && mounted; i++) {
      final heap = _heap!;
      heap.drop(heap.box.left + heap.box.width * (.3 + .04 * i));
      setState(() => _more++);
      await Future<void>.delayed(const Duration(milliseconds: 45));
    }
  }

  void _save() {
    Buzz.thud(context);
    context.campus.health.restock(widget.name, _more);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final light = IndoorLight.of(context), unit = _medicine.unit;
    final asked = _had == 0 ? 'None on the shelf yet' : '${Fmt.plural(_had, unit, _many(unit))} on the shelf';
    return ScenePage(
      title: widget.name,
      height: 470,
      share: .58,
      picture: 236,
      ink: light.ink,
      edge: SceneEdge.flat,
      headline: IgnorePointer(child: SceneTitle(widget.name, below: asked, ink: light.ink)),
      scene: (context, clear) => LayoutBuilder(builder: (context, box) {
        final size = box.biggest;
        final wide = math.min(size.width * .56, (size.height - clear - 78) * .92);
        final glass = Rect.fromLTRB(size.width / 2 - wide / 2, clear + 62, size.width / 2 + wide / 2, size.height - 26);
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
          onMove: (d) => _box.value = (x: (d.localPosition.dx / size.width).clamp(0, 1), pours: _box.value.pours),
          onEnd: (_) => _stop(),
          child: Semantics(
            label: 'The glass, ${Fmt.plural(_had + _more, unit, _many(unit))}',
            onTapHint: 'Add ten',
            onTap: _room == 0 ? null : _ten,
            child: RepaintBoundary(child: CustomPaint(size: size, painter: _PourPainter(heap, _box, _medicine, glass, light))),
          ),
        );
      }),
      footer: CampusButton(_more == 0 ? 'Nothing added yet' : 'Put ${Fmt.plural(_more, unit, _many(unit))} on the shelf', icon: _more == 0 ? null : Icons.check_rounded, onTap: _more == 0 ? null : _save),
      children: [
        const SizedBox(height: 18),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          RollingNumber(_had + _more, style: T.figureLarge, duration: const Duration(milliseconds: 240)),
          const SizedBox(width: 9),
          Expanded(child: Padding(padding: const EdgeInsets.only(bottom: 7), child: Text(_room == 0 ? 'No more fits' : (_more == 0 ? 'in the glass' : 'with the new ones'), style: T.body.tint(context.hues.inkSoft)))),
        ]),
        const SizedBox(height: 4),
        Text('${_medicine.use.isEmpty ? '' : '${_medicine.use}. '}Hold your finger over the glass and it pours.', style: T.body.tint(context.hues.inkSoft)),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: CampusButton('Add ten', icon: Icons.add_rounded, small: true, tone: Tone.quiet, onTap: _room == 0 ? null : _ten)),
          const SizedBox(width: 10),
          Expanded(
            child: CampusButton('Take them out', small: true, tone: Tone.quiet, onTap: _more == 0
                ? null
                : () {
                    _heap!.keep(math.min(_had, _most));
                    setState(() => _more = 0);
                  }),
          ),
        ]),
      ],
    );
  }

  static String _many(String unit) => unit == 'box' ? 'boxes' : '${unit}s';
}

/// The shelf, the glass and the box that pours into it.
class _PourPainter extends CustomPainter {
  _PourPainter(this.heap, this.box, this.medicine, this.glass, this.light) : super(repaint: Listenable.merge([heap, box]));
  final Heap heap;
  final ValueNotifier<({double x, bool pours})> box;
  final Medicine medicine;
  final Rect glass;
  final IndoorLight light;

  @override
  void paint(Canvas canvas, Size size) {
    paintTiles(canvas, Offset.zero & size, light);
    final p = Paint(), shelf = glass.bottom;
    canvas
      ..drawRect(Rect.fromLTRB(0, shelf, size.width, size.height), p..color = light.on(const Color(0xFFB98547)))
      ..drawRect(Rect.fromLTRB(0, shelf, size.width, shelf + 8), p..color = light.on(const Color(0xFFE8BE84)))
      ..drawOval(Rect.fromCenter(center: glass.bottomCenter + const Offset(10, 3), width: glass.width * 1.1, height: 10), p..color = const Color(0x33102A20));
    // An open glass, whatever its shape on the shelf: the lid is off.
    canvas.drawPath(glassPath(Glass.jar, glass), p..color = light.on(const Color(0xFFE6F6F1)).withValues(alpha: light.night ? .2 : .6));
    final inside = glassPath(Glass.jar, glass.deflate(2));
    for (final pill in heap.pills) {
      canvas
        ..save()
        ..clipPath(pill.at.dy > glass.top + 30 ? inside : (Path()..addRect(Offset.zero & size)))
        ..translate(pill.at.dx, pill.at.dy)
        ..rotate(pill.angle);
      paintPiece(canvas, medicine, heap.radius, light, seed: pill.seed * 3);
      canvas.restore();
    }
    paintGlassFront(canvas, Glass.jar, glass, light);
    canvas.drawRRect(RRect.fromLTRBR(glass.left - 5, glass.top - 5, glass.right + 5, glass.top + 6, const Radius.circular(6)), p..color = const Color(0xFFFFFFFF).withValues(alpha: light.night ? .4 : .85));
    _carton(canvas, p);
  }

  void _carton(Canvas canvas, Paint p) {
    final (:x, :pours) = box.value;
    final mouth = Offset(glass.left + glass.width * (.2 + .6 * x), glass.top - 26);
    canvas
      ..save()
      ..translate(mouth.dx, mouth.dy)
      ..rotate(pours ? -.98 : -.12)
      ..translate(pours ? 0 : 6, pours ? 0 : 4);
    const w = 74.0, h = 46.0;
    // It hangs from its open end, which stays over the glass.
    canvas
      ..translate(0, -h * .5)
      ..drawRRect(RRect.fromLTRBR(0, 0, w, h, const Radius.circular(4)), p..color = light.on(const Color(0xFFFFFBF2)))
      ..drawRect(const Rect.fromLTRB(0, h * .62, w, h), p..color = light.on(medicine.color == const Color(0xFFFDFCF6) ? const Color(0xFF4E9BD6) : medicine.color))
      ..drawPath(Path()..addPolygon(const [Offset(0, 0), Offset(-12, -7), Offset(-9, 3), Offset(0, 9)], true), p..color = light.on(const Color(0xFFE4DCC8)))
      ..drawRect(const Rect.fromLTRB(w * .62, 9, w * .8, 14), p..color = light.on(const Color(0xFF35A06F)))
      ..drawRect(const Rect.fromLTRB(w * .685, 4, w * .735, 19), p)
      ..restore();
  }

  @override
  bool shouldRepaint(_PourPainter old) => old.heap != heap || old.glass != glass || old.light != light;
}

/// The washable tiles behind every shelf here.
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
