import 'dart:async';

import '../../../core/core.dart';
import '../queue/patient_file.dart';

/// The medical file of one person: what they must never be given, every visit,
/// and whom to call. Whoever comes without a booking is taken in from here.
class FilePage extends StatelessWidget {
  const FilePage(this.personId, {super.key});
  final String personId;

  Future<void> _takeIn(BuildContext context, Person who) async {
    final reason = await showCampusSheet<String>(
      context,
      title: 'What brings ${who.first} here?',
      lead: 'They get a token and sit down on the bench.',
      builder: (_) => const _ReasonSheet(),
    );
    if (reason == null || !context.mounted) return;
    final health = context.campus.health;
    final v = health.book(
      personId: who.id,
      reason: reason,
      at: context.campus.clock.now,
      here: true,
      by: context.me.id,
    );
    say(
      context,
      '${who.first} is on the bench with token ${v.token}',
      icon: Icons.event_seat_rounded,
      paper: Paper.mint,
    );
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final people = context.campus.people;
    final who = people.byId(personId), home = people.find(who.guardianId);
    final health = context.watch<HealthStore>();
    final now = context.watchNow();
    final open = health.openOf(personId), rest = health.restNote(personId, now);
    return CampusPage(
      title: '${who.first}’s file',
      lead: rest == null ? null : 'Resting until ${Fmt.dayIn(rest.restUntil, now)}.',
      footer: open == null
          ? CampusButton(
              'Take ${who.first} in',
              icon: Icons.event_seat_rounded,
              onTap: () => unawaited(_takeIn(context, who)),
            )
          : CampusButton(
              switch (open.status) {
                VisitStatus.booked => 'Booked for ${Fmt.dayTimeIn(open.at, now)}',
                VisitStatus.waiting => 'On the bench, token ${open.token}',
                _ => 'In the room now',
              },
              tone: Tone.quiet,
              onTap: () => context.openLink(AppLink(LinkKind.visit, open.id)),
            ),
      children: [
        const SizedBox(height: 6),
        // Once somebody is taken in, the page closes and the queue comes up.
        // The folder must not fly back into the drawer then.
        HeroMode(
          enabled: open == null,
          child: SlipHero(id: 'file-$personId', child: PatientFile.whole(personId)),
        ),
        if (home != null) ...[
          const SectionHead('If something happens'),
          CampusRow(
            leading: FaceAvatar.of(home),
            title: home.name,
            sub: '${home.title}\n${home.phone}',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                RoundButton(
                  Icons.call_rounded,
                  label: 'Call ${home.first}',
                  onTap: () => context.call(home),
                ),
                const SizedBox(width: 8),
                RoundButton(
                  Icons.chat_bubble_rounded,
                  label: 'Write to ${home.first}',
                  onTap: () => context.writeTo(home),
                ),
              ],
            ),
            rule: false,
          ),
        ],
      ],
    );
  }
}

/// Asks why somebody has come, and returns the answer as text.
class _ReasonSheet extends StatefulWidget {
  const _ReasonSheet();

  @override
  State<_ReasonSheet> createState() => _ReasonSheetState();
}

class _ReasonSheetState extends State<_ReasonSheet> {
  final _why = TextEditingController();
  static const _usual = [
    'Fever',
    'Headache',
    'Stomach ache',
    'A cut or a fall',
    'Feels dizzy',
    'Cough and cold',
  ];

  @override
  void dispose() {
    _why.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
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
        hint: 'What they say, or what you see',
        maxLength: 70,
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 6),
      CampusButton(
        'Give them a token',
        icon: Icons.event_seat_rounded,
        onTap: _why.text.trim().isEmpty ? null : () => Navigator.pop(context, _why.text.trim()),
      ),
    ],
  );
}
