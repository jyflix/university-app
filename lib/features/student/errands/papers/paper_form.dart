import 'package:flutter/services.dart';

import '../../../../core/core.dart';
import 'paper_page.dart';

/// The form that asks the registrar for one [kind] of paper. Once it is sent,
/// the [PaperPage] of the request takes its place.
class PaperForm extends StatefulWidget {
  const PaperForm(this.kind, {super.key, this.like});
  final PaperKind kind;

  /// A request that was declined, whose answers are filled in at the start.
  final PaperRequest? like;

  @override
  State<PaperForm> createState() => _PaperFormState();
}

class _PaperFormState extends State<PaperForm> {
  late final _text = TextEditingController(
    text: widget.kind == PaperKind.nameChange ? widget.like?.corrected?.$1 : widget.like?.why,
  );

  /// The document that shows the correct name. Only for a name correction.
  late String? _proof = _proofs
      .where((p) => p.toLowerCase() == widget.like?.corrected?.$2.toLowerCase())
      .firstOrNull;

  // Suggestions for a certificate, a transcript, a new card and a name
  // correction.
  static const _uses = [
    'Education loan',
    'Student rail pass',
    'Passport',
    'Scholarship',
    'Renting a room',
  ];
  static const _goals = ['Applying for a job', 'An internship', 'Studying abroad', 'Scholarship'];
  static const _fates = ['It is lost', 'It is broken', 'It was stolen', 'The photo is too old'];
  static const _proofs = ['Birth certificate', 'School certificate', 'Passport', 'Aadhaar card'];

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  String get _written => _text.text.trim();

  @override
  Widget build(BuildContext context) {
    final campus = context.campus;
    final me = context.me;
    final kind = widget.kind;
    final registrar = campus.people.persona(Role.admin);
    final waiting = campus.papers
        .of(me.id)
        .any((p) => p.kind == kind && p.status == PaperStatus.asked);
    return SlipForm(
      title: kind.label,
      paper: Paper.white,
      form: kind.label,
      issuer: 'Office of the Registrar',
      to: registrar,
      toDoes: 'seals it',
      send: 'Tear off and send',
      onSend: (context) {
        final why = kind == PaperKind.nameChange
            ? PaperRequest.correction(
                _written,
                _proof!.toLowerCase().replaceFirst('aadhaar', 'Aadhaar'),
              )
            : _written;
        final paper = campus.papers.ask(me.id, kind, why);
        context.goOn(AppLink(LinkKind.paper, paper.id), PaperPage(id: paper.id));
      },
      ready: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Ready to go', style: T.title.size(23)),
          const SizedBox(height: 5),
          Text(
            waiting
                ? 'One like this is already on ${registrar.first}’s desk. This would be a second one.'
                : kind == PaperKind.idCard
                ? '${registrar.styled} seals it. Your old card stops working then.'
                : '${registrar.styled} seals it, or says no. You hear either way.',
            style: T.body.tint(context.hues.inkSoft),
          ),
        ],
      ),
      steps: switch (kind) {
        PaperKind.bonafide => [
          _words('For', 'What is it for?', _uses, 'One paper is good for one purpose.'),
        ],
        PaperKind.transcript => [
          _words('For', 'What is it for?', _goals, 'It lists every semester so far.'),
        ],
        PaperKind.idCard => [_words('Old card', 'What happened to the old card?', _fates, null)],
        PaperKind.nameChange => [
          SlipStep(
            label: 'Correct name',
            question: 'How is it spelled?',
            hint: 'On record now: ${me.name}',
            value: _written.isEmpty || _written == me.name ? null : _written,
            ask: (_) => CampusField(
              label: 'Correct name',
              controller: _text,
              hint: 'Your full name',
              formatters: [LengthLimitingTextInputFormatter(48)],
              onChanged: (_) => setState(() {}),
            ),
          ),
          SlipStep(
            label: 'Written on',
            question: 'Which paper shows it?',
            hint: 'Bring it along when the office asks for it.',
            value: _proof,
            auto: true,
            ask: (_) => ChoiceWrap(
              options: {for (final p in _proofs) p: p},
              isOn: (p) => p == _proof,
              onTap: (p) => setState(() => _proof = p),
            ),
          ),
        ],
      },
    );
  }

  /// A step that is answered by tapping one of the [usual] answers, or in one's
  /// own words.
  SlipStep _words(String label, String question, List<String> usual, String? hint) => SlipStep(
    label: label,
    question: question,
    hint: hint,
    value: _written.isEmpty ? null : _written,
    ask: (_) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ChoiceWrap(
          options: {for (final u in usual) u: u},
          isOn: (u) => _text.text == u,
          onTap: (u) => setState(() => _text.text = u),
        ),
        const SizedBox(height: 14),
        CampusField(
          label: 'Or in your own words',
          controller: _text,
          hint: 'One line is enough',
          formatters: [LengthLimitingTextInputFormatter(80)],
          onChanged: (_) => setState(() {}),
        ),
      ],
    ),
  );
}
