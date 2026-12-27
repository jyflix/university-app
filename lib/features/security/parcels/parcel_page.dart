import 'dart:math' as math;

import '../../../core/core.dart';
import '../keypad.dart';
import 'box.dart';

/// Handing one parcel over: the owner reads out four digits, and the box opens
/// if they are right.
class ParcelPage extends StatefulWidget {
  const ParcelPage(this.id, {super.key});
  final String id;

  @override
  State<ParcelPage> createState() => _ParcelPageState();
}

class _ParcelPageState extends State<ParcelPage> {
  final _digits = GlobalKey<DigitBoxesState>();
  String _typed = '';
  bool _wrong = false;

  void _key(Parcel p, String d) {
    if (_typed.length == 4) return;
    setState(() {
      _typed += d;
      _wrong = false;
    });
    if (_typed.length < 4) return;
    if (context.campus.gate.handOver(p.id, _typed)) {
      Buzz.thud(context);
      PetalBurst.fire(
        context,
        RoleLook.of(Role.security).flower,
        at: Offset(MediaQuery.sizeOf(context).width / 2, 210),
        count: 18,
      );
      return;
    }
    Buzz.thud(context);
    _digits.currentState?.shake();
    setState(() {
      _wrong = true;
      _typed = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    final gate = context.watch<GateStore>();
    final now = context.watchNow();
    final p = gate.parcels.where((p) => p.id == widget.id).firstOrNull;
    if (p == null) {
      return const GonePage(
        title: 'Parcel',
        line: 'This parcel is not on the shelf any more.',
        action: 'See the shelf',
        link: AppLink(LinkKind.parcel),
      );
    }
    final who = context.campus.people.byId(p.personId);
    // Another parcel for the same person, who stands at the counter already.
    final more = gate.waitingParcels.where((o) => o.personId == who.id).firstOrNull;
    final light = IndoorLight.of(context);
    final h = context.hues;
    // On a short screen the digits come first: they must not lie under the keys.
    final low = p.waiting && MediaQuery.sizeOf(context).height < 700;
    final box = _BoxOnCounter(
      key: ValueKey(p.id),
      look: BoxLook.of(p.note),
      carrier: p.carrier,
      name: who.first,
      seed: stableHash(p.id),
      light: light,
      open: !p.waiting,
      wrong: _wrong,
    );
    return CampusPage(
      title: 'For ${who.first}',
      lead:
          '${p.note.isEmpty ? 'Parcel' : p.note} from ${p.carrier}. It came ${Fmt.ago(p.at, now)}.',
      // The keys stay under the thumb, on every phone.
      footer: p.waiting
          ? Appear(
              from: const Offset(0, 60),
              child: Keypad(
                onDigit: (d) => _key(p, d),
                onDelete: _typed.isEmpty
                    ? null
                    : () => setState(() => _typed = _typed.substring(0, _typed.length - 1)),
              ),
            )
          : null,
      children: [
        if (!low) ...[box, const SizedBox(height: 14)],
        if (p.waiting) ...[
          DigitBoxes(_typed, key: _digits),
          const SizedBox(height: 10),
          Row(
            children: [
              if (_wrong) ...[
                Icon(Icons.error_rounded, size: 19, color: h.bad),
                const SizedBox(width: 7),
              ],
              Expanded(
                child: Text(
                  _wrong
                      ? 'That is not the code. The box stays shut.'
                      : 'Ask for the four digits on their phone.',
                  style: T.body.tint(_wrong ? h.bad : h.inkSoft),
                ),
              ),
            ],
          ),
          if (low) ...[const SizedBox(height: 14), box],
        ] else ...[
          Text('Handed over ${Fmt.dayTimeIn(p.collectedAt!, now)}', style: T.heading),
          const SizedBox(height: 4),
          Text(
            'The code was right, so it went home with ${who.first}.',
            style: T.body.tint(h.inkSoft),
          ),
          if (more != null) ...[
            const SizedBox(height: 18),
            CampusButton(
              'One more for ${who.first}',
              icon: Icons.inventory_2_rounded,
              onTap: () => context.goOn(AppLink(LinkKind.parcel, more.id), ParcelPage(more.id)),
            ),
          ],
        ],
        const SizedBox(height: 10),
        CampusRow(
          leading: FaceAvatar.of(who, size: 52),
          title: who.styled,
          sub: who.room == null ? who.title : '${who.title}, room ${who.room}',
          trailing: RoundButton(
            Icons.call_rounded,
            label: 'Call ${who.name}',
            onTap: () => context.call(who),
          ),
          onTap: () => context.showPerson(who),
          rule: false,
        ),
        if (Cast.roleOf(who.id) case final role? when p.waiting) ...[
          const SizedBox(height: 10),
          Handoff(to: role, doing: 'to read out the code', link: AppLink(LinkKind.parcel, p.id)),
        ],
      ],
    );
  }
}

class _BoxOnCounter extends StatelessWidget {
  const _BoxOnCounter({
    super.key,
    required this.look,
    required this.carrier,
    required this.name,
    required this.seed,
    required this.light,
    required this.open,
    required this.wrong,
  });
  final BoxLook look;
  final String carrier;
  final String name;
  final int seed;
  final IndoorLight light;
  final bool open;
  final bool wrong;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: TweenAnimationBuilder<double>(
      tween: Tween(end: wrong ? 1 : 0),
      duration: context.motion(Duration(milliseconds: wrong ? 520 : 1)),
      builder: (context, shake, child) => Transform.translate(
        offset: Offset(math.sin(shake * math.pi * 6) * 8 * (1 - shake), 0),
        child: child,
      ),
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: open ? 1 : 0),
        duration: context.motion(const Duration(milliseconds: 720)),
        curve: Curves.easeOutBack,
        builder: (context, t, _) => CustomPaint(
          size: Size(double.infinity, (MediaQuery.sizeOf(context).height * .15).clamp(110, 170)),
          painter: _CounterPainter(look, carrier, name, seed, light, math.max(0, t)),
        ),
      ),
    ),
  );
}

class _CounterPainter extends CustomPainter {
  _CounterPainter(this.look, this.carrier, this.name, this.seed, this.light, this.open);
  final BoxLook look;
  final String carrier;
  final String name;
  final int seed;
  final IndoorLight light;
  final double open;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint();
    canvas
      ..save()
      ..clipRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(24)))
      ..drawRect(Offset.zero & size, p..color = light.wall(const Color(0xFFCFDDF2)))
      ..drawRect(
        Rect.fromLTRB(0, size.height - 30, size.width, size.height),
        p..color = light.on(const Color(0xFFA86C3E)),
      )
      ..drawRect(
        Rect.fromLTRB(0, size.height - 30, size.width, size.height - 24),
        p..color = light.on(const Color(0xFFC98A55)),
      );
    final u = (size.height - 62) / 104 * (look == BoxLook.large ? 1.12 : 1.5);
    final base = Offset(size.width / 2 - 6 * u, size.height - 20);
    canvas.drawOval(
      Rect.fromCenter(
        center: base + Offset(6 * u, 0),
        width: look.size.width * u * 1.24,
        height: 11,
      ),
      p..color = const Color(0xFF1C1030).withValues(alpha: .2),
    );
    paintBox(
      canvas,
      base,
      u,
      look,
      carrier: carrier,
      name: name,
      seed: seed,
      light: light,
      open: open,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CounterPainter old) =>
      old.open != open || old.light != light || old.look != look || old.name != name;
}
