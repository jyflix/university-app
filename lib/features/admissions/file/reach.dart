import 'dart:async';

import '../../../core/core.dart';
import '../../shared/applicants/words.dart';

/// Opens a sheet that acts out a call to an applicant. Nobody is really rung.
/// What came of the call goes into the file as a note.
Future<void> callApplicant(BuildContext context, Applicant a) => showCampusSheet(
  context,
  title: 'Calling ${a.first}',
  lead: a.phone.isEmpty
      ? 'No number in the file. The call is only played on this phone.'
      : '${a.phone}. The call is only played on this phone.',
  builder: (_) => _Call(a),
);

/// Opens a sheet with the messages the desk sends every day. None of them leaves
/// the phone: the file only keeps a note of what was written. [onReminded] is
/// called after a reminder about something that is missing.
Future<void> writeToApplicant(BuildContext context, Applicant a, {VoidCallback? onReminded}) =>
    showCampusSheet(
      context,
      title: 'Write to ${a.first}',
      lead: 'The message stays on this phone. The file remembers what you sent.',
      builder: (sheet) => _Write(a, onReminded: onReminded),
    );

/// Keeps in the file what was said: `Called, did not pick up.`
void _log(BuildContext context, Applicant a, String did, String what) =>
    context.campus.admissions.note(a.id, '$did ${Fmt.inside(what)}.');

class _Call extends StatefulWidget {
  const _Call(this.a);
  final Applicant a;

  @override
  State<_Call> createState() => _CallState();
}

class _CallState extends State<_Call> {
  late final Timer _answers;

  /// Whether the applicant has picked up.
  bool _on = false;

  @override
  void initState() {
    super.initState();
    _answers = Timer(const Duration(milliseconds: 2600), () {
      if (!mounted) return;
      Buzz.tap(context);
      setState(() => _on = true);
    });
  }

  @override
  void dispose() {
    _answers.cancel();
    super.dispose();
  }

  String get _words => switch (widget.a.stage) {
    Stage.enquiry => 'Yes, hello. I was hoping you would ring.',
    Stage.applied => 'Hello. Is something still missing?',
    Stage.verified => 'Hello. Is it about the interview?',
    Stage.offered => 'I have your letter right here.',
    Stage.enrolled => 'Hello. When does the semester start?',
  };

  List<String> get _outcomes => switch (widget.a.stage) {
    Stage.applied => const [
      'Will send it this week',
      'Did not know, thanked us',
      'Did not pick up',
    ],
    Stage.verified => const ['Coming on time', 'Asked for another day', 'Did not pick up'],
    Stage.offered => const ['Says yes', 'Wants a week to think', 'Did not pick up'],
    _ => const ['Wants to visit first', 'Asked about the hostel', 'Did not pick up'],
  };

  @override
  Widget build(BuildContext context) {
    final a = widget.a;
    final h = context.hues;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            SizedBox.square(
              dimension: 104,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (!_on)
                    Positioned.fill(
                      child: LivePaint(
                        of: h.bloom,
                        (canvas, size, time) => _rings(canvas, size, time, h.bloom),
                      ),
                    ),
                  FaceAvatar(a.face, size: 72, seed: stableHash(a.id)),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Swap(
                  child: Text(
                    _on ? '“$_words”' : 'Ringing',
                    key: ValueKey(_on),
                    style: T.heading.size(20),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Text('What came of it?', style: T.body.tint(h.inkSoft)),
        const SizedBox(height: 10),
        ChoiceWrap<String>(
          options: {for (final o in _outcomes) o: o},
          isOn: (_) => false,
          onTap: (o) {
            _log(context, a, 'Called,', o);
            Navigator.of(context).pop();
          },
        ),
        const SizedBox(height: 16),
        CampusButton(
          'Hang up',
          icon: Icons.call_end_rounded,
          tone: Tone.bad,
          onTap: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }

  static void _rings(Canvas canvas, Size size, double time, Color color) {
    final p = Paint()..style = PaintingStyle.stroke;
    for (var i = 0; i < 2; i++) {
      final t = (time * .6 + i / 2) % 1;
      canvas.drawCircle(
        size.center(Offset.zero),
        36 + 16 * t,
        p
          ..strokeWidth = 4 * (1 - t) + .5
          ..color = color.withValues(alpha: .6 * (1 - t)),
      );
    }
  }
}

class _Write extends StatelessWidget {
  const _Write(this.a, {required this.onReminded});
  final Applicant a;
  final VoidCallback? onReminded;

  @override
  Widget build(BuildContext context) {
    final now = context.campus.clock.now;
    final campus = context.campus.admissions;
    final left = campus.left(a.programmeId);
    final messages = [
      (
        'How to find us',
        'We are in the Clock Tower, five minutes on foot from Banyan Gate. Ask for Tashi.',
      ),
      if (a.stage == Stage.offered)
        (
          'Your seat is waiting',
          'You have a place, and we are holding it for you. ${Fmt.plural(left, 'seat')} are left in the programme.',
        ),
      (
        'Come and see the hostel',
        'Kaveri House is open to visitors every day until the evening. Bring your family.',
      ),
    ];
    void done(String said) {
      Navigator.of(context).pop();
      say(context, said, icon: Icons.send_rounded);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (a.need != null && !a.remindedToday(now))
          CampusRow(
            title: a.need!,
            sub: 'A friendly reminder about what is still missing.',
            trailing: const Icon(Icons.send_rounded, size: 20),
            onTap: () {
              remind(context, a);
              done('Reminder written to ${a.first}');
              onReminded?.call();
            },
          ),
        for (final (i, (title, text)) in messages.indexed)
          CampusRow(
            title: title,
            sub: text,
            subLines: 3,
            trailing: const Icon(Icons.send_rounded, size: 20),
            rule: i < messages.length - 1,
            onTap: () {
              _log(context, a, 'Wrote:', title);
              done('Written to ${a.first}');
            },
          ),
      ],
    );
  }
}
