import '../../../../core/core.dart';
import '../course_look.dart';
import '../focus/grove_strip.dart';
import '../poll/speech.dart';
import '../work/work_list.dart';
import 'exams.dart';
import 'flower_painter.dart';
import 'flower_scene.dart';
import 'forecast.dart';
import 'miss_ruler.dart';
import 'study_links.dart';

/// The Study tab. Attendance is a flower in a notebook, with a ruler below it
/// that shows what missed classes would do. Then come a sealed result, an open
/// poll, the work, the exams, the grove and the links to further pages.
class StudyHome extends StatefulWidget {
  const StudyHome({super.key});

  @override
  State<StudyHome> createState() => _StudyHomeState();
}

class _StudyHomeState extends State<StudyHome> {
  final _missed = ValueNotifier<double>(0);
  final _picked = ValueNotifier<String?>(null);

  @override
  void dispose() {
    _missed.dispose();
    _picked.dispose();
    super.dispose();
  }

  /// Kept as one list, so holding up a petal does not rebuild the page.
  static const _below = <Widget>[
    ResultWaiting(),
    PollTeaser(),
    WorkSection(),
    ExamSection(),
    GroveStrip(),
    StudyLinks(),
  ];

  void _pick(String? code) {
    _missed.value = 0;
    _picked.value = code;
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<String?>(
    valueListenable: _picked,
    builder: (context, picked, _) {
      context
        ..watch<AttendanceStore>()
        ..watch<TimetableStore>();
      final forecast = Forecast.of(context.campus, context.me, context.watchNow(), code: picked);
      final ink = NotebookLook.of(context).pencil;
      // The room is always measured for the headline without a chosen course
      // or missed classes, so the flower and the ruler stay in place when the
      // headline changes.
      final like = _verdict(context, forecast, null, 0, ink);
      return SceneHome(
        title: 'Study',
        height: 500,
        share: .56,
        picture: 226,
        overlap: 16,
        ink: ink,
        edge: SceneEdge.torn,
        scene: FlowerScene(
          forecast: forecast,
          missed: _missed,
          picked: picked,
          onPick: _pick,
          clear: SceneTitle.clearOf(context, like),
        ),
        headline: SceneHeadline(
          like: like,
          child: ValueListenableBuilder<double>(
            valueListenable: _missed,
            builder: (context, missed, _) =>
                _verdict(context, forecast, picked, missed.round(), ink),
          ),
        ),
        children: [
          MissRuler(key: ValueKey(picked), forecast: forecast, missed: _missed),
          ..._below,
        ],
      );
    },
  );
}

SceneTitle _verdict(BuildContext context, Forecast f, String? picked, int missed, Color ink) {
  final say = _say(context, f, picked, missed);
  return SceneTitle(say.line, above: say.above, below: say.below, ink: ink, oneLine: true);
}

/// The three lines of the headline.
typedef _Say = ({String above, String line, String below});

/// What the headline says about [missed] more absences, for the course [picked]
/// or for all courses when it is null.
_Say _say(BuildContext context, Forecast f, String? picked, int missed) {
  final table = context.campus.timetable;
  String nick(String code) => table.course(code).nick;
  final above = missed == 0
      ? 'Attendance'
      : 'If you miss the next ${missed == 1 ? 'class' : missed}';
  if (picked != null) {
    final t = f.after(picked, missed);
    return (
      above: missed == 0 ? '${t.present} of ${t.held} classes' : above,
      line: table.course(picked).name,
      below: switch (t) {
        Tally(mustAttend: > 0) => 'Come to the next ${t.mustAttend} to get back to 75%',
        Tally(canMiss: 0) => 'Not one more can be missed',
        _ => 'You can still miss ${t.canMiss}${missed == 0 ? '' : ' more'}',
      },
    );
  }
  final under = f.under(missed);
  final list = Fmt.list(under.map(nick));
  return switch (under.length) {
    0 => (above: above, line: 'All in bloom', below: 'Every course is above the 75% you need'),
    1 => (
      above: above,
      line: '$list is wilting',
      below: 'Come to the next ${f.after(under.first, missed).mustAttend} to get back to 75%',
    ),
    5 => (
      above: above,
      line: 'Nothing left to pick',
      below: 'No course would let you sit its exam',
    ),
    final n => (above: above, line: '$n of 5 are wilting', below: list),
  };
}
