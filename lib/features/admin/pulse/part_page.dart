import 'dart:math' as math;

import '../../../core/core.dart';
import '../classes/classes_page.dart';
import 'clock/room_light.dart';
import 'clock/room_paint.dart';
import 'clock/train.dart';
import 'clock/wheel_paint.dart';
import 'parts.dart';

/// One part of the university: its wheel, large, and the slips behind the
/// number, such as late books or open repairs.
class PartPage extends StatelessWidget {
  const PartPage(this.part, {super.key});
  final Part part;

  /// Opens the page behind a wheel. For the classes that is [ClassesPage].
  static void open(BuildContext context, Part part) =>
      context.push(part == Part.classes ? const ClassesPage() : PartPage(part));

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final reading = readParts(context)[part]!;
    final c = context.campus;
    final (role, title, kind, slips, empty) = switch (part) {
      Part.hostel => (
        Role.warden,
        'Out on a pass',
        LinkKind.outpass,
        _passes(c),
        'Everyone is on campus.',
      ),
      Part.library => (
        Role.librarian,
        'Late books',
        LinkKind.loan,
        [for (final l in c.library.overdue) (l.id, LoanSlip(l, showName: true))],
        'No book is late.',
      ),
      Part.kitchen => (
        Role.cafeteria,
        'On the rail',
        LinkKind.order,
        [for (final o in c.canteen.rail) (o.id, TokenSlip(o, showName: true, compact: true))],
        'No order waits.',
      ),
      Part.fees => (
        Role.accounts,
        'Bills past their day',
        LinkKind.invoice,
        [for (final i in c.finance.overdue) (i.id, InvoiceSlip(i, compact: true, showName: true))],
        'No bill is late.',
      ),
      _ => (
        Role.facilities,
        'Open repairs',
        LinkKind.job,
        [
          for (final j in [...c.jobs.openJobs]..sort((a, b) => a.raisedAt.compareTo(b.raisedAt)))
            (j.id, JobSlip(j, compact: true)),
        ],
        'Nothing is broken.',
      ),
    };
    const ink = Color(0xFFFFF4E2);
    return ScenePage(
      title: part.label,
      ink: ink,
      edge: SceneEdge.flat,
      height: 360,
      share: .46,
      headline: SceneTitle(
        paired(reading.line),
        above: part.label,
        below: paired(reading.below),
        ink: ink,
        size: 29,
      ),
      scene: (context, clear) =>
          _WheelPicture(part, reading, clear: clear, hour: now.hour + now.minute / 60),
      children: [
        if (slips.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: Gap.section),
            child: EmptyState(title: empty, line: 'The wheel turns by itself.', compact: true),
          )
        else
          _Slips(kind, slips, title: '$title, ${slips.length}'),
        const SectionHead('Who runs it'),
        _Runner(c.people.persona(role)),
      ],
    );
  }

  /// Everybody who is out on a pass, in the order they are due back. So those who
  /// are late come first.
  static List<(String, Widget)> _passes(Campus c) => [
    for (final p in c.outpass.withStatus(
      PassStatus.out,
    )..sort((a, b) => a.backBy.compareTo(b.backBy)))
      (p.id, OutpassSlip(p, compact: true)),
  ];
}

/// The person who runs this part, for questions about it.
class _Runner extends StatelessWidget {
  const _Runner(this.who);
  final Person who;

  @override
  Widget build(BuildContext context) => CampusRow(
    leading: FaceAvatar.of(who),
    title: who.styled,
    sub: who.title,
    rule: false,
    onTap: () => context.showPerson(who),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        RoundButton(
          Icons.chat_bubble_rounded,
          label: 'Write to ${who.first}',
          onTap: () => context.writeTo(who),
        ),
        const SizedBox(width: 8),
        RoundButton(Icons.call_rounded, label: 'Call ${who.first}', onTap: () => context.call(who)),
      ],
    ),
  );
}

/// The first few slips, and the rest when asked for.
class _Slips extends StatefulWidget {
  const _Slips(this.kind, this.items, {required this.title});
  final String kind;
  final List<(String, Widget)> items;
  final String title;

  @override
  State<_Slips> createState() => _SlipsState();
}

class _SlipsState extends State<_Slips> {
  static const _few = 5;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final more = widget.items.length - _few;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SlipList(
          widget.kind,
          _all ? widget.items : widget.items.take(_few).toList(),
          title: widget.title,
        ),
        if (more > 0 && !_all) ...[
          const SizedBox(height: 14),
          CampusButton(
            'Show $more more',
            tone: Tone.quiet,
            onTap: () => setState(() => _all = true),
          ),
        ],
      ],
    );
  }
}

/// The picture at the top: a single large wheel, half out of view, with its
/// polished share, and a small wheel that turns with it.
class _WheelPicture extends StatefulWidget {
  const _WheelPicture(this.part, this.reading, {required this.clear, required this.hour});
  final Part part;
  final Reading reading;
  final double clear;
  final double hour;

  @override
  State<_WheelPicture> createState() => _WheelPictureState();
}

class _WheelPictureState extends State<_WheelPicture> {
  final _ink = PlateInk();
  Wheel? _wheel;
  Wheel? _mate;
  double _built = 0;

  @override
  void dispose() {
    _ink.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final light = RoomLight(widget.hour, dark: context.hues.dark);
      final size = box.biggest, room = size.height - widget.clear;
      final r = room * .62;
      if ((r - _built).abs() > .5) {
        _built = r;
        const teeth = 26, less = 16;
        final m = r * 2 / teeth;
        _wheel = Wheel(widget.part, teeth, Offset.zero, r, m, -math.pi / 2, 1);
        _mate = Wheel(Part.repairs, less, Offset.zero, m * less / 2, m, 0, -1);
      }
      final plan = TrainPlan(size, widget.clear, widget.clear);
      final at = Offset(size.width * .56, size.height - room * .3);
      return Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(child: CustomPaint(painter: RoomPainter(plan, light, bare: true))),
          LivePaint((canvas, size, time) {
            final wheel = _wheel!, mate = _mate!;
            final beat =
                time.floorToDouble() + Curves.easeOutBack.transform((time % 1 / .24).clamp(0, 1));
            const lean = 2.62;
            final far = wheel.radius + mate.radius;
            final toward = Offset.fromDirection(lean) * far;
            // The small wheel stands in a gap of the large one.
            final rest =
                lean +
                math.pi -
                math.pi / mate.teeth +
                (lean - wheel.rest) * wheel.teeth / mate.teeth;
            paintWheel(
              canvas,
              mate,
              at + toward,
              rest + mate.turned(beat),
              0,
              light,
              metal: widget.part == Part.fees ? metalOf(Part.hostel) : metalOf(Part.fees),
            );
            paintWheel(
              canvas,
              wheel,
              at,
              wheel.turned(beat),
              widget.reading.polished(wheel.teeth),
              light,
            );
            paintPlate(
              canvas,
              at,
              _ink,
              widget.reading.figure,
              widget.reading.of ?? widget.part.label,
              light,
              k: 1.35,
            );
          }, of: (widget.reading, light, at, _built)),
        ],
      );
    },
  );
}
