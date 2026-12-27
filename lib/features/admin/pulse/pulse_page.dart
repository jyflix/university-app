import '../../../core/core.dart';
import '../alarm/alarm_page.dart';
import '../desk/open.dart';
import 'brief.dart';
import 'charts.dart';
import 'clock/clock_room.dart';
import 'part_page.dart';
import 'parts.dart';

/// The whole campus in one look: the works of the great clock, a morning brief
/// in full sentences, and three charts.
class PulsePage extends StatefulWidget {
  const PulsePage({super.key});

  @override
  State<PulsePage> createState() => _PulsePageState();
}

class _PulsePageState extends State<PulsePage> {
  Part? _front;
  bool _learned = false;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final hour = now.hour + now.minute / 60;
    final readings = readParts(context);
    final waiting = decisions(context);
    final safety = context.watch<SafetyStore>();
    final alert = safety.openAlerts.firstOrNull;
    final say = _say(context, readings, waiting, alert, safety.emergency, hour);
    const ink = Color(0xFFFFF4E2);
    // The headline keeps to one line, so that the works have room. Only when a
    // wheel is in front may it be longer: that wheel makes way for it.
    final size = MediaQuery.sizeOf(context).width < 380 ? 29.0 : 34.0;
    final headline = SceneTitle(
      say.line,
      above: say.above,
      below: say.below,
      ink: ink,
      size: size,
      oneLine: _front == null,
    );
    final usual = SceneTitle('The works', above: say.above, below: 'Turn', ink: ink, size: size);
    return SceneHome(
      title: 'Pulse',
      height: 470,
      ink: ink,
      edge: SceneEdge.flat,
      headline: headline,
      scene: ClockRoom(
        top: SceneTitle.clearOf(context, usual) + 8,
        clear: SceneTitle.clearOf(context, headline) + 8,
        hour: hour,
        readings: readings,
        waiting: waiting,
        front: _front,
        help: alert != null || safety.emergency != null ? 'SOS' : null,
        onHelp: () => alert == null
            ? context.push(const AlarmPage())
            : context.openLink(AppLink(LinkKind.alert, alert.id)),
        onFront: (part) => setState(() => _front = part),
        onOpen: (part) => PartPage.open(context, part),
        onPull: openDecision,
        onTurned: () => _learned ? null : setState(() => _learned = true),
      ),
      children: const [
        OutageLine('admin'),
        SizedBox(height: 10),
        MorningBrief(),
        FeesChart(),
        SectionsChart(),
        ApplicantsChart(),
      ],
    );
  }

  ({String above, String line, String below}) _say(
    BuildContext context,
    Map<Part, Reading> readings,
    List<Decision> waiting,
    SosAlert? alert,
    Emergency? emergency,
    double hour,
  ) {
    final people = context.campus.people;
    if (_front case final part?) {
      return (
        above: part.label,
        line: paired(readings[part]!.line),
        below: paired(readings[part]!.below),
      );
    }
    if (alert != null) {
      final who = people.byId(alert.personId).first;
      return (
        above: '${alert.what}, ${alert.place}',
        line: '$who needs help',
        below: alert.responderId == null
            ? 'Nobody is on the way yet.'
            : '${people.byId(alert.responderId!).first} is on the way.',
      );
    }
    final hello = '${Fmt.greeting(hour)}, ${context.me.first}';
    if (emergency != null) {
      return (
        above: hello,
        line: 'The alarm is on',
        below: '${emergency.safe.length} people are safe so far.',
      );
    }
    if (waiting.isNotEmpty) {
      return (
        above: hello,
        line: waiting.length == 1
            ? 'One slip in the works'
            : '${waiting.length} slips in the works',
        below: waiting.length > ClockRoom.most
            ? 'Pull one out to decide it. ${waiting.length - ClockRoom.most} more lie on your desk.'
            : 'Pull one out to decide it.',
      );
    }
    return (
      above: hello,
      line: 'The works run free',
      below: _learned ? 'Nothing waits for you.' : 'Give a wheel a push.',
    );
  }
}
