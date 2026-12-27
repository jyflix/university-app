import 'package:flutter/services.dart';

import '../../../core/core.dart';
import '../mail/payer.dart';
import 'bill_page.dart';

/// Writes a new bill on the sky pad.
class BillForm extends StatefulWidget {
  const BillForm({super.key});

  @override
  State<BillForm> createState() => _BillFormState();
}

class _BillFormState extends State<BillForm> {
  static const _kinds = {
    'Mess fee, this quarter': Icons.restaurant_rounded,
    'Hostel rent': Icons.bed_rounded,
    'Exam fee': Icons.edit_note_rounded,
    'Bus pass': Icons.directions_bus_rounded,
    'Broken glassware': Icons.science_rounded,
    'Lost book': Icons.menu_book_rounded,
  };

  Person? _who;
  String? _title;
  final _lines = <InvoiceLine>[];
  DateTime? _due;

  int get _sum => _lines.fold(0, (s, l) => s + l.amount);

  @override
  Widget build(BuildContext context) {
    final campus = context.campus;
    final now = campus.clock.now;
    final who = _who;
    final payer = who == null ? null : (campus.people.find(who.guardianId) ?? who);
    return SlipForm(
      title: 'New bill',
      paper: Paper.sky,
      form: 'Bill',
      issuer: 'Accounts office, ${University.short}',
      to: payer,
      toDoes: 'pays it',
      send: 'Tear off and send',
      onSend: (context) {
        final bill = campus.finance.raise(
          studentId: who!.id,
          title: _title!,
          lines: [..._lines],
          due: _due!,
        );
        context.goOn(AppLink(LinkKind.invoice, bill.id), BillPage(bill.id));
      },
      ready: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${Fmt.rupees(_sum)}, ${dueLine(Invoice(id: '', studentId: who!.id, title: '', lines: _lines, due: _due!), now)}',
            style: T.title.size(23),
          ),
          const SizedBox(height: 5),
          Text(
            '${payer!.first} gets it on the phone and can pay there, or here at the counter.',
            style: T.body.tint(context.hues.inkSoft),
          ),
        ],
      ),
      steps: [
        SlipStep(
          label: 'Student',
          question: 'Who is it for?',
          value: who == null ? null : '${who.name}, ${who.title}',
          auto: true,
          ask: (_) => _StudentPick(picked: who, onPick: (p) => setState(() => _who = p)),
        ),
        SlipStep(
          label: 'What for',
          question: 'What is it for?',
          value: _title,
          auto: true,
          ask: (_) => ChoiceWrap<String>(
            options: {for (final k in _kinds.keys) k: k},
            icons: _kinds,
            isOn: (k) => k == _title,
            onTap: (k) => setState(() => _title = k),
          ),
        ),
        SlipStep(
          label: 'Lines',
          half: true,
          question: 'What does it cost?',
          hint: 'One line for each thing on the bill.',
          value: _lines.isEmpty
              ? null
              : (_lines.length == 1
                    ? Fmt.rupees(_sum)
                    : '${Fmt.rupees(_sum)}, ${_lines.length} lines'),
          ask: (_) => _Lines(
            lines: _lines,
            first: _title,
            onAdd: (l) => setState(() => _lines.add(l)),
            onDrop: (i) => setState(() => _lines.removeAt(i)),
          ),
        ),
        SlipStep(
          label: 'Due',
          question: 'When should it be paid?',
          value: _due == null ? null : Fmt.date(_due!),
          ask: (_) => DayStrip(
            first: dayPlus(now, 1),
            count: 30,
            value: _due,
            onChanged: (d) => setState(() => _due = d),
          ),
        ),
      ],
    );
  }
}

/// Finds a student by name, room or class.
class _StudentPick extends StatefulWidget {
  const _StudentPick({required this.picked, required this.onPick});
  final Person? picked;
  final ValueChanged<Person> onPick;

  @override
  State<_StudentPick> createState() => _StudentPickState();
}

class _StudentPickState extends State<_StudentPick> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final people = context.campus.people;
    // On a small phone the search has to stay in sight.
    final room = MediaQuery.sizeOf(context).height < 700 ? 3 : 5;
    final found = [
      for (final p in _query.isEmpty ? people.students : people.search(_query))
        if (p.role == Role.student) p,
    ].take(room).toList();
    return GlideColumn(
      children: [
        SearchField(
          hint: 'Name, room or class',
          onChanged: (v) => setState(() => _query = v.trim()),
        ),
        const SizedBox(height: 4),
        if (found.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text('No student called “$_query”.', style: T.body.tint(context.hues.inkSoft)),
          ),
        for (final p in found)
          CampusRow(
            key: ValueKey(p.id),
            title: p.name,
            sub: p.room == null ? p.title : 'Room ${p.room}, ${p.title}',
            subLines: 1,
            leading: FaceAvatar.of(p, size: 40),
            trailing: p.id == widget.picked?.id
                ? Icon(Icons.check_rounded, color: context.hues.bloomText)
                : null,
            pad: 9,
            rule: p != found.last,
            onTap: () => widget.onPick(p),
          ),
      ],
    );
  }
}

/// The lines of the bill so far, and a blank one.
class _Lines extends StatefulWidget {
  const _Lines({
    required this.lines,
    required this.first,
    required this.onAdd,
    required this.onDrop,
  });
  final List<InvoiceLine> lines;

  /// The kind of bill that was picked. Its words before the comma are filled in
  /// for the first line.
  final String? first;
  final ValueChanged<InvoiceLine> onAdd;
  final ValueChanged<int> onDrop;

  @override
  State<_Lines> createState() => _LinesState();
}

class _LinesState extends State<_Lines> {
  late final _what = TextEditingController(
    text: widget.lines.isEmpty ? widget.first?.split(',').first : null,
  );
  final _sum = TextEditingController();

  @override
  void dispose() {
    _what.dispose();
    _sum.dispose();
    super.dispose();
  }

  bool get _ready => _what.text.trim().isNotEmpty && (int.tryParse(_sum.text) ?? 0) > 0;

  void _add() {
    if (!_ready) return;
    Buzz.tap(context);
    widget.onAdd(InvoiceLine(_what.text.trim(), int.parse(_sum.text)));
    _what.clear();
    _sum.clear();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GlideColumn(
        children: [
          for (final (i, l) in widget.lines.indexed)
            CampusRow(
              key: ObjectKey(l),
              title: l.what,
              pad: 4,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(Fmt.rupees(l.amount), style: T.figureSmall.size(17)),
                  const SizedBox(width: 6),
                  RoundButton(
                    Icons.close_rounded,
                    label: 'Take ${l.what} off the bill',
                    fill: Colors.transparent,
                    onTap: () => widget.onDrop(i),
                  ),
                ],
              ),
            ),
          if (widget.lines.isNotEmpty) const SizedBox(height: 14),
        ],
      ),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 3,
            child: CampusField(
              label: 'What',
              controller: _what,
              hint: 'Meals, 90 days',
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: CampusField(
              label: 'Rupees',
              controller: _sum,
              keyboard: TextInputType.number,
              formatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _add(),
            ),
          ),
        ],
      ),
      const SizedBox(height: 14),
      CampusButton(
        'Add this line',
        icon: Icons.add_rounded,
        tone: Tone.quiet,
        small: true,
        onTap: _ready ? _add : null,
      ),
    ],
  );
}
