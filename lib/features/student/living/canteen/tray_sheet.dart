import '../../../../core/core.dart';

/// Opens the sheet in which the student changes what is on the tray and leaves a
/// note for the kitchen. [read] returns the present tray.
Future<void> showTraySheet(
  BuildContext context, {
  required Map<String, int> Function() read,
  required void Function(String dish, int count) onCount,
  required String note,
  required ValueChanged<String> onNote,
}) => showCampusSheet<void>(
  context,
  title: 'On your tray',
  builder: (_) => _TraySheet(read: read, onCount: onCount, note: note, onNote: onNote),
);

class _TraySheet extends StatefulWidget {
  const _TraySheet({
    required this.read,
    required this.onCount,
    required this.note,
    required this.onNote,
  });
  final Map<String, int> Function() read;
  final void Function(String dish, int count) onCount;
  final String note;
  final ValueChanged<String> onNote;

  @override
  State<_TraySheet> createState() => _TraySheetState();
}

class _TraySheetState extends State<_TraySheet> {
  static const _wishes = ['No onion', 'Less spicy', 'Extra chutney', 'Pack it'];

  /// The dishes that were on the tray at the start. They all stay in the list, so
  /// one that was taken off can be put back.
  late final List<String> _dishes = widget.read().keys.toList();
  late final _note = TextEditingController(text: widget.note)..addListener(_noted);

  void _noted() {
    widget.onNote(_note.text);
    setState(() {});
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canteen = context.watch<CanteenStore>();
    final now = widget.read();
    final h = context.hues;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, id) in _dishes.indexed)
          CampusRow(
            pad: 8,
            rule: i < _dishes.length - 1,
            faint: (now[id] ?? 0) == 0,
            leading: DishPicture(id, size: 52, faint: (now[id] ?? 0) == 0),
            title: canteen.dish(id).name,
            sub: Fmt.rupees(canteen.dish(id).price * (now[id] ?? 0)),
            trailing: Counter(
              value: now[id] ?? 0,
              small: true,
              max: canteen.dish(id).stock,
              what: canteen.dish(id).name,
              onChanged: (n) => setState(() => widget.onCount(id, n)),
            ),
          ),
        const SizedBox(height: 14),
        CampusField(
          label: 'Note for the kitchen',
          controller: _note,
          hint: 'One without onion',
          maxLength: 60,
        ),
        const SizedBox(height: 10),
        ChoiceWrap(
          options: {for (final w in _wishes) w: w},
          isOn: (w) => _note.text == w,
          onTap: (w) => _note.text = _note.text == w ? '' : w,
        ),
        const SizedBox(height: 18),
        CampusButton('Done', onTap: () => Navigator.pop(context)),
        const SizedBox(height: 4),
        Text(
          '${context.campus.people.persona(Role.cafeteria).first} reads the note first.',
          textAlign: TextAlign.center,
          style: T.small.tint(h.inkSoft),
        ),
      ],
    );
  }
}
