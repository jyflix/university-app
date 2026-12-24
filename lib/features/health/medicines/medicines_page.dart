import '../../../core/core.dart';
import 'glass_art.dart';
import 'medicine.dart';
import 'restock_page.dart';

/// The medicine shelf: every glass filled as far as it really is.
class MedicinesPage extends StatelessWidget {
  const MedicinesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final health = context.watch<HealthStore>();
    final names = health.shelf.keys.toList();
    final low = health.runningLow.length;
    const across = 3;
    // The last spot is free, for something new.
    final spots = [...names, null];
    final rows = [for (var i = 0; i < spots.length; i += across) spots.sublist(i, (i + across).clamp(0, spots.length))];
    return CampusPage(
      title: 'Medicines',
      lead: lowLine(health),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 14),
            child: CustomPaint(
              painter: _WallPainter(IndoorLight.of(context)),
              child: Column(children: [const SizedBox(height: 14), for (final r in rows) _Shelf(r, across)]),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(Gap.page, 18, Gap.page, 0),
          sliver: SliverToBoxAdapter(child: Text(low == 0 ? 'Touch a glass to fill it up.' : 'A glass glows when fewer than ${HealthStore.lowStock} are left. Touch it to fill it up.', style: T.body.tint(context.hues.inkSoft))),
        ),
      ],
    );
  }
}

class _WallPainter extends CustomPainter {
  _WallPainter(this.light);
  final IndoorLight light;

  @override
  void paint(Canvas canvas, Size size) => paintTiles(canvas, Offset.zero & size, light);

  @override
  bool shouldRepaint(_WallPainter old) => old.light != light;
}

/// One plank with what stands on it, and paper labels on its edge.
class _Shelf extends StatelessWidget {
  const _Shelf(this.names, this.across);
  final List<String?> names;
  final int across;

  @override
  Widget build(BuildContext context) {
    final light = IndoorLight.of(context);
    final health = context.watch<HealthStore>();
    final tall = MediaQuery.sizeOf(context).width / across * .98;
    List<Widget> cells(Widget Function(String? name) cell) => [for (var i = 0; i < across; i++) Expanded(child: i < names.length ? cell(names[i]) : const SizedBox.shrink())];
    void open(String? name) => name == null ? addMedicine(context) : context.push(RestockPage(name));
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Stack(children: [
        Positioned(
          left: 0,
          right: 0,
          top: tall,
          bottom: 0,
          child: DecoratedBox(
            decoration: BoxDecoration(color: light.on(const Color(0xFFD9A35F)), border: Border(top: BorderSide(color: light.on(const Color(0xFFF7DDB2)), width: 4), bottom: BorderSide(color: light.on(const Color(0xFFA87137)), width: 4))),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Column(children: [
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: cells((name) => _Glass(name, health.shelf[name] ?? 0, tall, onTap: () => open(name)))),
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 11, 0, 13),
              child: IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: cells((name) => _Label(name, health.shelf[name] ?? 0, onTap: () => open(name))))),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _Glass extends StatelessWidget {
  const _Glass(this.name, this.count, this.tall, {required this.onTap});
  final String? name;
  final int count;
  final double tall;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final light = IndoorLight.of(context), low = count < HealthStore.lowStock;
    return Press(
      onTap: onTap,
      give: .95,
      label: name == null ? 'Put something new on the shelf' : '$name, $count left${low ? ', running low' : ''}. Fill it up',
      child: SizedBox(
        height: tall,
        child: name == null
            ? Center(child: Icon(Icons.add_rounded, size: 34, color: light.ink.withValues(alpha: .6)))
            : RepaintBoundary(child: CustomPaint(size: Size.infinite, painter: GlassPainter(name!, count, light, time: low ? Ambient.of(context) : null))),
      ),
    );
  }
}

/// The paper label under a glass.
class _Label extends StatelessWidget {
  const _Label(this.name, this.count, {required this.onTap});
  final String? name;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final light = IndoorLight.of(context), low = name != null && count < HealthStore.lowStock;
    return ExcludeSemantics(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 5),
          padding: const EdgeInsets.fromLTRB(8, 6, 6, 7),
          decoration: BoxDecoration(color: light.on(low ? const Color(0xFFFFD27A) : const Color(0xFFFFFBF2)), borderRadius: BorderRadius.circular(5)),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.15,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text(name ?? 'Something new', maxLines: 2, overflow: TextOverflow.ellipsis, style: T.small.weight(620).copyWith(height: 1.15).tint(Hues.slipInk)),
              const SizedBox(height: 3),
              Text(name == null ? 'Add it' : '$count left', style: T.figureSmall.size(15).weight(low ? 780 : 620).tint(Hues.slipInk)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Asks for a name, then fills the new glass.
Future<void> addMedicine(BuildContext context) async {
  final name = await showCampusSheet<String>(context, title: 'Something new', builder: (_) => const _NewMedicine());
  if (name != null && context.mounted) await context.push<void>(RestockPage(name));
}

class _NewMedicine extends StatefulWidget {
  const _NewMedicine();

  @override
  State<_NewMedicine> createState() => _NewMedicineState();
}

class _NewMedicineState extends State<_NewMedicine> {
  static const _usual = ['Amoxicillin 250', 'Vitamin C', 'Eye drops', 'Plasters'];
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _go(String name) {
    // Typing a name that is there already opens its glass.
    final known = context.campus.health.shelf.keys.where((k) => k.toLowerCase() == name.toLowerCase()).firstOrNull;
    Navigator.of(context).pop(known ?? name);
  }

  @override
  Widget build(BuildContext context) {
    final shelf = context.campus.health.shelf;
    final name = _name.text.trim();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ChoiceWrap<String>(options: {for (final n in _usual) if (!shelf.containsKey(n)) n: n}, isOn: (_) => false, onTap: _go),
      const SizedBox(height: 16),
      CampusField(label: 'Name and strength', hint: 'Salbutamol inhaler', controller: _name, maxLength: 28, onChanged: (_) => setState(() {}), onSubmitted: (_) => name.isEmpty ? null : _go(name)),
      const SizedBox(height: 16),
      CampusButton('Find it a glass', onTap: name.isEmpty ? null : () => _go(name)),
    ]);
  }
}
