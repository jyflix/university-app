import 'dart:math' as math;

import '../../../core/core.dart';
import 'box.dart';

/// The boxes that wait for their owners, on wooden boards.
class ParcelShelf extends StatelessWidget {
  const ParcelShelf(this.parcels, {super.key});
  final List<Parcel> parcels;

  static const _row = 134.0;

  @override
  Widget build(BuildContext context) {
    final light = IndoorLight.of(context);
    if (parcels.isEmpty) {
      return const EmptyState(
        title: 'The shelf is empty',
        line: 'Everything that came has been picked up. The courier will see to that.',
        compact: true,
      );
    }
    return LayoutBuilder(
      builder: (context, box) {
        final across = math.max(2, box.maxWidth ~/ 116);
        final rows = (parcels.length / across).ceil();
        final cell = box.maxWidth / across;
        return SizedBox(
          height: rows * _row + 6,
          child: Stack(
            children: [
              Positioned.fill(
                child: RepaintBoundary(child: CustomPaint(painter: _BoardsPainter(rows, light))),
              ),
              for (final (i, p) in parcels.indexed)
                AnimatedPositioned(
                  key: ValueKey(p.id),
                  duration: context.motion(const Duration(milliseconds: 480)),
                  curve: Moves.ease,
                  left: 6 + (i % across) * (cell - 4),
                  top: (i ~/ across) * _row,
                  width: cell - 8,
                  height: _row,
                  child: _OnShelf(p, light),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _OnShelf extends StatelessWidget {
  const _OnShelf(this.parcel, this.light);
  final Parcel parcel;
  final IndoorLight light;

  @override
  Widget build(BuildContext context) {
    final who = context.campus.people.byId(parcel.personId);
    return Press(
      onTap: () => context.openLink(AppLink(LinkKind.parcel, parcel.id)),
      label:
          'Parcel for ${who.name}, ${parcel.carrier}, ${Fmt.ago(parcel.at, context.campus.clock.now)}',
      child: CustomPaint(
        painter: _BoxPainter(
          BoxLook.of(parcel.note),
          parcel.carrier,
          who.first,
          stableHash(parcel.id),
          light,
        ),
      ),
    );
  }
}

class _BoxPainter extends CustomPainter {
  _BoxPainter(this.look, this.carrier, this.name, this.seed, this.light);
  final BoxLook look;
  final String carrier;
  final String name;
  final int seed;
  final IndoorLight light;

  @override
  void paint(Canvas canvas, Size size) => paintBox(
    canvas,
    Offset(size.width / 2 - 5, size.height - 20),
    math.min(1.0, (size.width - 12) / 118),
    look,
    carrier: carrier,
    name: name,
    seed: seed,
    light: light,
  );

  @override
  bool shouldRepaint(_BoxPainter old) =>
      old.look != look || old.light != light || old.name != name || old.seed != seed;
}

class _BoardsPainter extends CustomPainter {
  _BoardsPainter(this.rows, this.light);
  final int rows;
  final IndoorLight light;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint();
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(18)),
      p..color = light.wall(const Color(0xFFDCE6F6)),
    );
    for (var i = 1; i <= rows; i++) {
      final y = i * ParcelShelf._row - 20;
      canvas
        ..drawRect(
          Rect.fromLTRB(0, y, size.width, y + 9),
          p..color = light.on(const Color(0xFFA86C3E)),
        )
        ..drawRect(
          Rect.fromLTRB(0, y + 9, size.width, y + 14),
          p..color = light.on(const Color(0xFF7D4C29)),
        );
    }
  }

  @override
  bool shouldRepaint(_BoardsPainter old) => old.rows != rows || old.light != light;
}
