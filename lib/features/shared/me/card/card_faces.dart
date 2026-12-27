import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../../../core/core.dart';

/// The size both faces of the card are drawn at. The page scales them.
const cardSize = Size(280, 440);

/// Distance from the top of the card to the slot the clip goes through.
const cardSlot = 19.0;

const _stock = Color(0xFFFFFAF0);
const _split = 304.0;

/// The side with the portrait: the person in front of the flower of their
/// role, which is so large that the edges of the card cut it off.
class CardFront extends StatelessWidget {
  const CardFront(this.person, {super.key});
  final Person person;

  @override
  Widget build(BuildContext context) {
    final look = RoleLook.of(person.role);
    final ink = Hues.on(look.field);
    return _Stock(
      child: Stack(
        children: [
          Positioned.fill(child: CustomPaint(painter: _PortraitPainter(person.face, look))),
          Positioned(
            left: 20,
            top: 38,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  University.short,
                  style: T.style(25, 780, width: 114, height: 1, track: -.6).tint(ink),
                ),
                const SizedBox(height: 3),
                Text(
                  'University, ${University.town}',
                  style: T.style(12.5, 600, height: 1.1).tint(ink),
                ),
              ],
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            top: _split + 15,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    person.styled,
                    maxLines: 1,
                    style: T
                        .style(28, 760, width: 106, height: 1.05, track: -.5)
                        .tint(Hues.slipInk),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  person.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: T.style(14.5, 520, height: 1.2).tint(Hues.slipInkSoft),
                ),
              ],
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            bottom: 17,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(child: Text(person.cardNo, style: T.figure.size(24).tint(Hues.slipInk))),
                Text(person.role.label, style: T.label.weight(700).tint(look.bloomText)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PortraitPainter extends CustomPainter {
  _PortraitPainter(this.face, this.look);
  final Face face;
  final RoleLook look;

  @override
  void paint(Canvas canvas, Size size) {
    final top = Rect.fromLTWH(0, 0, size.width, _split);
    canvas
      ..save()
      ..clipRect(top)
      ..drawRect(top, Paint()..color = look.field)
      ..save()
      // As large as it can be below the name of the university.
      ..translate(size.width * .69, _split * .685);
    paintBlossom(canvas, size.width * .47, look.flower, spin: -.03);
    canvas
      ..restore()
      ..translate(size.width * .5 - 112, _split - 217)
      ..scale(2.24);
    paintFace(canvas, face);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PortraitPainter old) => old.face != face || old.look != look;
}

/// The side with the code for the gate and what a stranger who finds the card
/// or its owner would need to know.
class CardBack extends StatelessWidget {
  const CardBack(this.person, {super.key, required this.people});
  final Person person;
  final PeopleStore people;

  /// Who to call when something happens to [p]: the guardian of a student, the
  /// clinic for everyone else, and the gate for the doctor.
  static (String, String) emergencyContact(Person p, PeopleStore people) {
    if (people.find(p.guardianId) case final g?) return (g.name, g.phone);
    final place = p.role == Role.health ? University.mainGate : University.clinic;
    return (place, people.persona(p.role == Role.health ? Role.security : Role.health).phone);
  }

  @override
  Widget build(BuildContext context) {
    final look = RoleLook.of(person.role);
    final (who, phone) = emergencyContact(person, people);
    final facts = [
      if (person.blood != null) ('Blood group', person.blood!),
      if (person.room != null) (University.hostel, 'Room ${person.room}'),
      if (person.allergies.isNotEmpty) ('Allergic to', person.allergies.join(', ')),
    ];
    return _Stock(
      child: Stack(
        children: [
          Positioned(left: 0, right: 0, top: 0, height: 56, child: ColoredBox(color: look.field)),
          Positioned(
            left: 20,
            right: 20,
            top: 72,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CodeSquare(person.cardNo, size: 132),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(person.cardNo, style: T.figure.size(20).tint(Hues.slipInk)),
                      const SizedBox(height: 7),
                      Text(
                        'Found this card? Hand it in at ${University.mainGate}.',
                        style: T.style(12.5, 500, height: 1.3).tint(Hues.slipInkSoft),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            top: 224,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('In an emergency, call', style: T.tiny.tint(Hues.slipInkSoft)),
                const SizedBox(height: 1),
                Text(who, style: T.lead.weight(700).tint(Hues.slipInk)),
                Text(phone, style: T.figure.size(21).tint(Hues.slipInk)),
                const SizedBox(height: 9),
                const DottedRule(),
                for (final (label, value) in facts)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Expanded(
                          child: Text(label, style: T.style(13.5, 500).tint(Hues.slipInkSoft)),
                        ),
                        Text(value, style: T.style(15.5, 700).tint(Hues.slipInk)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Positioned(
            left: 20,
            bottom: 16,
            child: Text(
              '${University.motto}. Since ${University.founded}',
              style: T.style(12.5, 620).tint(look.bloomText),
            ),
          ),
        ],
      ),
    );
  }
}

/// The blank plastic both faces are printed on.
class _Stock extends StatelessWidget {
  const _Stock({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => MediaQuery.withNoTextScaling(
    child: SizedBox.fromSize(
      size: cardSize,
      child: ClipRSuperellipse(
        borderRadius: BorderRadius.circular(24),
        child: ColoredBox(color: _stock, child: child),
      ),
    ),
  );
}

/// Light sliding over the plastic, and a small foil flower that changes
/// colour, both as far as the card is turned. Also the slot for the clip.
class CardSheen extends CustomPainter {
  CardSheen(this.tilt, this.flower, this.wall);

  /// Radians away from facing you.
  final double tilt;
  final BlossomSpec flower;

  /// Colour seen through the slot.
  final Color wall;

  @override
  void paint(Canvas canvas, Size size) {
    final shape = RSuperellipse.fromRectAndRadius(Offset.zero & size, const Radius.circular(24));
    final foil = blossomOutline(flower, 17).shift(Offset(size.width - 36, 38));
    final hue = (205 + tilt * 420) % 360;
    canvas
      ..drawPath(
        foil,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(size.width - 56, 20),
            Offset(size.width - 16, 58),
            [
              HSLColor.fromAHSL(1, hue, .62, .74).toColor(),
              HSLColor.fromAHSL(1, (hue + 70) % 360, .7, .84).toColor(),
              HSLColor.fromAHSL(1, (hue + 150) % 360, .6, .7).toColor(),
            ],
            const [0, .5, 1],
          ),
      )
      ..save()
      ..clipRSuperellipse(shape);
    final x = size.width * (.08 + tilt * 2.1);
    final glint = .1 + math.min(.3, tilt.abs() * .9);
    final band = Paint()
      ..shader = ui.Gradient.linear(
        Offset(x, 0),
        Offset(x + 120, 46),
        [const Color(0x00FFFFFF), Color.fromRGBO(255, 255, 255, glint), const Color(0x00FFFFFF)],
        const [0, .5, 1],
      );
    canvas
      ..drawRect(Offset.zero & size, band)
      ..restore()
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(size.width / 2, cardSlot), width: 50, height: 11),
          const Radius.circular(6),
        ),
        Paint()..color = wall,
      );
  }

  @override
  bool shouldRepaint(CardSheen old) => old.tilt != tilt || old.flower != flower || old.wall != wall;
}
