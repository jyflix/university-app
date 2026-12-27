import '../../../../core/core.dart';

/// The form that asks the library to get a book it does not have. Once it is
/// sent, [then] takes its place, or it closes with the result `true`.
class WishForm extends StatefulWidget {
  const WishForm({super.key, this.title = '', this.then});

  /// The title to start with, usually what was searched for.
  final String title;

  /// The page to go on to, for a form that was not opened from the library page.
  final Widget? then;

  @override
  State<WishForm> createState() => _WishFormState();
}

class _WishFormState extends State<WishForm> {
  late final _title = TextEditingController(text: widget.title);
  final _author = TextEditingController(), _why = TextEditingController();

  static const _usual = [
    'For a course',
    'To read before the exam',
    'For the pleasure of it',
    'For our book club',
  ];

  @override
  void dispose() {
    _title.dispose();
    _author.dispose();
    _why.dispose();
    super.dispose();
  }

  /// What is written in [c], or null when that is nothing.
  static String? _text(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  @override
  Widget build(BuildContext context) {
    final librarian = context.campus.people.persona(Role.librarian);
    void changed(String _) => setState(() {});
    return SlipForm(
      title: 'Ask for a book',
      paper: Paper.mint,
      form: 'Book wish',
      issuer: University.library,
      to: librarian,
      toDoes: 'looks for it',
      send: 'Ask ${librarian.first}',
      onSend: (context) {
        context.campus.library.miss(
          title: _title.text.trim(),
          author: _author.text.trim(),
          personId: context.me.id,
          why: _why.text.trim(),
        );
        if (widget.then case final library?) {
          context.goOn(const AppLink(LinkKind.loan), library);
        } else {
          Navigator.of(context).pop(true);
        }
      },
      ready: (context) => Text(
        'If the library gets it, the first copy is kept for you.',
        style: T.body.size(16.5).tint(context.hues.inkSoft),
      ),
      steps: [
        SlipStep(
          label: 'Title',
          question: 'What is it called?',
          value: _text(_title),
          ask: (_) => CampusField(
            label: 'Title',
            controller: _title,
            hint: 'The Palace of Illusions',
            maxLength: 70,
            capitals: TextCapitalization.words,
            onChanged: changed,
          ),
        ),
        SlipStep(
          label: 'Written by',
          question: 'Who wrote it?',
          value: _text(_author),
          ask: (_) => CampusField(
            label: 'Author',
            controller: _author,
            hint: 'Chitra Banerjee Divakaruni',
            maxLength: 50,
            capitals: TextCapitalization.words,
            onChanged: changed,
          ),
        ),
        SlipStep(
          label: 'For',
          question: 'What do you want it for?',
          optional: true,
          value: _text(_why),
          ask: (_) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ChoiceWrap(
                options: {for (final w in _usual) w: w},
                isOn: (w) => w == _why.text,
                onTap: (w) => setState(() => _why.text = w),
              ),
              const SizedBox(height: 14),
              CampusField(
                label: 'Or in your own words',
                controller: _why,
                hint: 'I want to know how it ends',
                maxLength: 60,
                onChanged: changed,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
