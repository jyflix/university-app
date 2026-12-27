import 'package:material_ui/material_ui.dart';

import '../design/theme.dart';
import 'buttons.dart';
import 'chips.dart';
import 'fields.dart';
import 'rows.dart';
import 'sheet.dart';

/// Asks somebody who turns a request down for the reason, which the person who
/// asked will read. Returns null when the sheet is closed without one.
///
/// A tap on one of the [usual] reasons sends it at once. With [send], the label
/// of a button, the tap only fills a text field, so the reason can be changed
/// before it goes.
Future<String?> askWhy(
  BuildContext context, {
  required String title,
  required String lead,
  required List<String> usual,
  String? send,
}) => showCampusSheet<String>(
  context,
  title: title,
  lead: lead,
  builder: (sheet) => send != null
      ? _InWords(usual, send)
      : Column(
          children: [
            for (final why in usual)
              CampusRow(
                title: why,
                pad: 19,
                rule: why != usual.last,
                trailing: Icon(Icons.send_rounded, size: 20, color: sheet.hues.bloomText),
                onTap: () => Navigator.pop(sheet, why),
              ),
          ],
        ),
);

/// The usual reasons above a text field, and a button that sends what is in it.
class _InWords extends StatefulWidget {
  const _InWords(this.usual, this.send);
  final List<String> usual;
  final String send;

  @override
  State<_InWords> createState() => _InWordsState();
}

class _InWordsState extends State<_InWords> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ChoiceWrap(
        options: {for (final why in widget.usual) why: why},
        isOn: (why) => _text.text == why,
        onTap: (why) => setState(
          () => _text.value = TextEditingValue(
            text: why,
            selection: TextSelection.collapsed(offset: why.length),
          ),
        ),
      ),
      const SizedBox(height: 14),
      CampusField(
        label: 'Reason',
        controller: _text,
        hint: 'A few words are enough',
        maxLength: 80,
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 12),
      CampusButton(
        widget.send,
        tone: Tone.bad,
        onTap: _text.text.trim().isEmpty ? null : () => Navigator.pop(context, _text.text.trim()),
      ),
    ],
  );
}
