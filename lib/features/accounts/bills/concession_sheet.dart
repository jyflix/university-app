import 'package:flutter/services.dart';

import '../../../core/core.dart';

/// Takes something off a bill. It is written on the slip in pen while you
/// decide.
Future<void> showConcession(BuildContext context, String id) =>
    showCampusSheet<void>(context, title: 'Take some off', builder: (_) => _Concession(id));

class _Concession extends StatefulWidget {
  const _Concession(this.id);
  final String id;

  @override
  State<_Concession> createState() => _ConcessionState();
}

class _ConcessionState extends State<_Concession> {
  /// In percent.
  static const _shares = {10: '10%', 25: 'A quarter', 50: 'Half', 100: 'All of it'};
  static const _reasons = [
    'Scholarship',
    'Family hardship',
    'Second child here',
    'Staff family',
    'Billed too much',
  ];

  late final Invoice _bill = context.campus.finance.byId(widget.id);
  late final _sum = TextEditingController(text: _bill.concession > 0 ? '${_bill.concession}' : '');
  late final _why = TextEditingController(text: _bill.concessionReason);

  @override
  void dispose() {
    _sum.dispose();
    _why.dispose();
    super.dispose();
  }

  int get _amount => int.tryParse(_sum.text) ?? 0;
  bool get _tooMuch => _amount > _bill.gross;

  /// Rounded to tens, so that it can be paid in notes.
  int _of(int share) => share == 100 ? _bill.gross : (_bill.gross * share / 1000).round() * 10;

  static void _write(TextEditingController c, String text) => c.value = TextEditingValue(
    text: text,
    selection: TextSelection.collapsed(offset: text.length),
  );

  void _save() {
    Buzz.thud(context);
    context.campus.finance.concede(_bill.id, _amount, _why.text.trim());
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final why = _why.text.trim();
    final left = (_bill.gross - _amount).clamp(0, _bill.gross);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Slip(
          paper: Paper.sky,
          padding: const EdgeInsets.fromLTRB(16, 13, 16, 15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SlipLine(_bill.title, Fmt.rupees(_bill.gross)),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        why.isEmpty ? 'For what reason?' : why,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: _pen(why.isEmpty),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _amount == 0 ? '\u2212₹' : Fmt.rupees(-_amount),
                      style: _pen(_amount == 0),
                    ),
                  ],
                ),
              ),
              const DottedRule(),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Text('Leaves to pay', style: T.lead.weight(740).tint(Hues.slipInk)),
                  ),
                  RollingNumber(
                    left,
                    prefix: '₹',
                    style: T.figure.tint(Hues.slipInk),
                    duration: const Duration(milliseconds: 380),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        ChoiceWrap<int>(
          options: _shares,
          isOn: (s) => _amount > 0 && _amount == _of(s),
          onTap: (s) => setState(() => _write(_sum, '${_of(s)}')),
        ),
        const SizedBox(height: 14),
        CampusField(
          label: 'Or an amount in rupees',
          controller: _sum,
          keyboard: TextInputType.number,
          formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
          help: _tooMuch ? 'The whole bill is only ${Fmt.rupees(_bill.gross)}.' : null,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 18),
        ChoiceWrap<String>(
          options: {for (final r in _reasons) r: r},
          isOn: (r) => why == r,
          onTap: (r) => setState(() => _write(_why, r)),
        ),
        const SizedBox(height: 14),
        CampusField(
          label: 'Reason, as it goes on the bill',
          controller: _why,
          hint: 'Sports scholarship',
          maxLength: 40,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 16),
        CampusButton(
          _amount >= _bill.gross && !_tooMuch ? 'Waive the bill' : 'Write it on the bill',
          icon: Icons.edit_rounded,
          onTap: _amount > 0 && !_tooMuch && why.isNotEmpty ? _save : null,
        ),
        const SizedBox(height: 8),
        Text(
          'Whoever pays gets a message.',
          textAlign: TextAlign.center,
          style: T.small.tint(h.inkSoft),
        ),
      ],
    );
  }

  static TextStyle _pen(bool faint) => T.lead
      .size(18)
      .weight(540)
      .width(94)
      .copyWith(fontStyle: FontStyle.italic)
      .tint(dryInk.withValues(alpha: faint ? .5 : 1));
}
