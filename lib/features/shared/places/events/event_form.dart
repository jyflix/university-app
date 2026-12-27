import '../../../../core/core.dart';
import 'poster.dart';

/// The form that announces an event. It is printed as a poster, whose picture
/// is picked from the words written here. Closes with the id of the event.
class EventForm extends StatefulWidget {
  const EventForm({super.key});

  @override
  State<EventForm> createState() => _EventFormState();
}

class _EventFormState extends State<EventForm> {
  final _title = TextEditingController();
  final _about = TextEditingController();
  late DateTime _day = dayPlus(context.campus.clock.now, 1);
  int _minute = 17 * 60;
  bool _timed = false;
  Place? _place;
  int? _seats;

  /// The ids of the places to choose from: those where a crowd fits.
  static const _places = ['hall', 'ground', 'canteen', 'library', 'banyan', 'admin'];
  static const _sizes = {
    30: 'A class, 30',
    80: 'A room, 80',
    200: 'A hall, 200',
    500: 'A crowd, 500',
  };

  @override
  void dispose() {
    _title.dispose();
    _about.dispose();
    super.dispose();
  }

  static String? _text(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
  DateTime get _start => dayPlus(_day, 0, _minute);

  @override
  Widget build(BuildContext context) {
    final me = context.me;
    final now = context.campus.clock.now;
    return SlipForm(
      title: 'Put up a poster',
      paper: Paper.lilac,
      form: 'Event',
      issuer: me.styled,
      send: 'Put it up',
      onSend: (context) {
        final e = context.campus.board.announce(
          title: _title.text.trim(),
          host: me.styled,
          about: _about.text.trim(),
          place: _place!.name,
          start: _start,
          by: me.id,
          seats: _seats!,
        );
        Navigator.of(context).pop(e.id);
      },
      ready: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('This is how it hangs', style: T.title.size(23)),
          const SizedBox(height: 14),
          Center(
            child: SizedBox(
              width: 210,
              child: Appear(
                scale: .8,
                curve: Moves.bouncy,
                child: Poster(
                  CampusEvent(
                    id: 'draft',
                    title: _title.text.trim(),
                    host: me.styled,
                    about: _about.text.trim(),
                    place: _place!.name,
                    start: _start,
                    hours: 2,
                    seats: _seats!,
                    tone: 0,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'It goes up on every phone at once, and people take their tickets from it.',
            style: T.body.tint(context.hues.inkSoft),
          ),
        ],
      ),
      steps: [
        SlipStep(
          label: 'What',
          question: 'What is on?',
          hint: 'The picture follows your words. Try music, kites, cricket, a film or a talk.',
          value: _text(_title),
          ask: (_) => CampusField(
            label: 'Title',
            controller: _title,
            hint: 'Sitar on the lawn',
            maxLength: 36,
            onChanged: (_) => setState(() {}),
          ),
        ),
        SlipStep(
          label: 'About',
          question: 'What should people know?',
          value: _text(_about),
          ask: (_) => CampusField(
            label: 'In a sentence or two',
            controller: _about,
            hint: 'What happens, and what to bring',
            lines: 3,
            maxLength: 140,
            onChanged: (_) => setState(() {}),
          ),
        ),
        SlipStep(
          label: 'When',
          question: 'When does it start?',
          value: _timed ? Fmt.dayTime(_start, now) : null,
          ask: (_) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DayStrip(
                first: dayPlus(now, 1),
                value: _day,
                onChanged: (d) => setState(() => (_day = d, _timed = true)),
              ),
              const SizedBox(height: 16),
              TimeWheel(
                minutes: _minute,
                from: 7 * 60,
                to: 21 * 60,
                step: 30,
                onChanged: (m) => setState(() => (_minute = m, _timed = true)),
              ),
            ],
          ),
          onTurn: () => setState(() => _timed = true),
        ),
        SlipStep(
          label: 'Where',
          half: true,
          question: 'Where?',
          value: _place?.name,
          auto: true,
          ask: (_) => ChoiceWrap<Place>(
            options: {for (final id in _places) University.place(id): University.place(id).name},
            isOn: (p) => p == _place,
            onTap: (p) => setState(() => _place = p),
          ),
        ),
        SlipStep(
          label: 'Seats',
          half: true,
          question: 'For how many people?',
          value: _seats == null ? null : '$_seats',
          auto: true,
          ask: (_) => ChoiceWrap<int>(
            options: _sizes,
            isOn: (n) => n == _seats,
            onTap: (n) => setState(() => _seats = n),
          ),
        ),
      ],
    );
  }
}
