import '../../../core/core.dart';
import '../../shared/requests/repairs/job_form.dart';
import '../repairs/give_page.dart';
import '../repairs/job_card.dart';
import '../rooms/residents_page.dart';
import '../round/roll_call.dart';
import '../word/word_form.dart';

/// The part of the page about the evening round: when it is, the button that
/// starts it, and the result once it is closed. It can also move the clock of
/// the campus to the evening and back.
class RollStrip extends StatelessWidget {
  const RollStrip(
    this.roll, {
    super.key,
    required this.closed,
    required this.night,
    required this.onStart,
  });
  final RollCall roll;
  final bool closed;
  final bool night;
  final VoidCallback onStart;

  void _toEvening(BuildContext context) {
    Buzz.tap(context);
    context.campus.clock.jumpTo(University.curfewHour.toDouble());
    RollCall.gather(context.campus, .9);
  }

  void _toNow(BuildContext context) {
    Buzz.tap(context);
    context.campus.clock.followDevice();
    if (!RollCall.eveningAt(context.campus.clock.hour)) RollCall.scatter(context.campus, .25);
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final moved = !context.watch<CampusClock>().followsDevice;
    final back = moved
        ? CampusButton(
            'Back to the real time',
            small: true,
            tone: Tone.ghost,
            icon: Icons.schedule_rounded,
            onTap: () => _toNow(context),
          )
        : null;
    if (closed) {
      final at = context.campus.hostel.rollClosedAt!;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 10),
          CampusRow(
            title: 'Roll call closed at ${Fmt.time(at)}',
            sub: roll.missing.isEmpty
                ? 'Everyone is where they should be.'
                : '${context.campus.people.persona(Role.security).first} has the ${roll.missing.length == 1 ? 'name' : 'names'}: ${namesOf(roll.missing)}.',
            trailing: CampusButton(
              'Open again',
              small: true,
              wide: false,
              tone: Tone.quiet,
              onTap: () {
                Buzz.tap(context);
                context.campus.hostel.reopenRoll();
              },
            ),
            rule: false,
          ),
          ?back,
        ],
      );
    }
    if (night) {
      return Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CampusButton(
              roll.begun ? 'Carry on with roll call' : 'Start roll call',
              icon: Icons.nightlight_round,
              onTap: onStart,
            ),
            const SizedBox(height: 9),
            Text(
              '${roll.total - roll.counted} people to count${roll.excused.isEmpty ? '' : ', ${roll.excused.length} excused with a pass'}.',
              textAlign: TextAlign.center,
              style: T.small.size(14).tint(h.inkSoft),
            ),
            ?back,
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 10),
        CampusRow(
          title: 'Roll call is at 9 pm',
          sub: 'The campus clock can jump there.',
          trailing: CampusButton(
            'Go to 9 pm',
            small: true,
            wide: false,
            tone: Tone.quiet,
            onTap: () => _toEvening(context),
          ),
          rule: false,
        ),
        ?back,
      ],
    );
  }
}

/// The outpasses of people who should have been back by now.
class LateSlips extends StatelessWidget {
  const LateSlips({super.key});

  @override
  Widget build(BuildContext context) {
    final late = context.watch<OutpassStore>().late;
    final now = context.watchNow();
    if (late.isEmpty) return const SizedBox.shrink();
    return GlideColumn(
      children: [
        const SectionHead('Late', top: 18),
        for (final (i, p) in late.indexed)
          _LateRow(
            p,
            key: ValueKey(p.id),
            late: now.difference(p.backBy),
            rule: i < late.length - 1,
          ),
      ],
    );
  }
}

class _LateRow extends StatelessWidget {
  const _LateRow(this.pass, {super.key, required this.late, required this.rule});
  final Outpass pass;
  final Duration late;
  final bool rule;

  @override
  Widget build(BuildContext context) {
    final p = context.campus.people.byId(pass.studentId);
    return CampusRow(
      leading: FaceAvatar.of(p, size: 46, ring: context.hues.warn),
      title: '${p.name}, ${p.room}',
      sub: '${Fmt.span(late)} late from ${pass.destination}',
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          RoundButton(Icons.call_rounded, label: 'Call ${p.first}', onTap: () => context.call(p)),
          const SizedBox(width: 8),
          RoundButton(
            Icons.chat_bubble_rounded,
            label: 'Write to ${p.first}',
            onTap: () => context.writeTo(p),
          ),
        ],
      ),
      onTap: () => context.openLink(AppLink(LinkKind.outpass, pass.id)),
      rule: rule,
    );
  }
}

/// The pile of what waits for the warden: outpasses to stamp, repairs to give
/// to somebody, and people who need a bed. Not there when nothing waits.
class DeskPile extends StatelessWidget {
  const DeskPile({super.key});

  @override
  Widget build(BuildContext context) {
    final stamp = context.watch<OutpassStore>().toStamp;
    final give = toGive(context.watch<JobStore>());
    final beds = context.watch<HostelStore>().toHouse, people = context.campus.people;
    Widget slip(String kind, String id, Widget child) => Press(
      key: ValueKey('$kind-$id'),
      onTap: () => context.openLink(AppLink(kind, id)),
      give: .98,
      child: SlipHero(id: '$kind-$id', child: child),
    );
    if (stamp.isEmpty && give.isEmpty && beds.isEmpty) return const SizedBox.shrink();
    return SlipPile(
      title: 'On your desk',
      slips: [
        for (final p in stamp) slip(LinkKind.outpass, p.id, OutpassSlip(p, compact: true)),
        for (final j in give) slip(LinkKind.job, j.id, JobSlip(j, compact: true)),
        for (final b in beds)
          slip(
            LinkKind.bed,
            b.id,
            SlipNote(
              paper: Paper.canary,
              icon: Icons.bed_rounded,
              title: b.from == null
                  ? 'A bed for ${people.byId(b.personId).name}'
                  : 'Another room for ${people.byId(b.personId).name}',
              line: b.why,
            ),
          ),
      ],
    );
  }
}

/// Who is out with a pass, and until when.
class OutList extends StatelessWidget {
  const OutList({super.key});

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final out = [
      for (final p in context.watch<OutpassStore>().withStatus(PassStatus.out))
        if (!p.lateAt(now)) p,
    ]..sort((a, b) => a.backBy.compareTo(b.backBy));
    if (out.isEmpty) return const SizedBox.shrink();
    return GlideColumn(
      children: [
        const SectionHead('Out on a pass'),
        for (final (i, p) in out.indexed)
          if (context.campus.people.byId(p.studentId) case final who)
            CampusRow(
              key: ValueKey(p.id),
              leading: FaceAvatar.of(who, size: 46),
              title: '${who.name}, ${who.room}',
              sub: '${p.destination}, back ${Fmt.by(p.backBy, now)}',
              trailing: Icon(Icons.chevron_right_rounded, color: context.hues.inkFaint),
              onTap: () => context.openLink(AppLink(LinkKind.outpass, p.id)),
              rule: i < out.length - 1,
            ),
      ],
    );
  }
}

/// The blank forms the warden can fill in: a word to the house, a repair, a
/// visitor.
class HousePads extends StatelessWidget {
  const HousePads({super.key, required this.onWord});
  final ValueChanged<BuildContext> onWord;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SectionHead('Write something'),
      PadTray([
        Pad('A word to the house', icon: Icons.campaign_rounded, paper: Paper.white, onTap: onWord),
        Pad(
          'A repair',
          icon: Icons.handyman_rounded,
          paper: Paper.buff,
          onTap: (sheet) => sheet.pushPaper(const JobForm(after: GivePage.new), paper: Paper.buff),
        ),
        Pad(
          'Expect a visitor',
          icon: Icons.person_add_rounded,
          paper: Paper.lilac,
          onTap: (sheet) => sheet.openLink(const AppLink(LinkKind.visitor)),
        ),
      ]),
    ],
  );
}

/// Opens the form for a word to the house or to one floor. True when it was
/// sent.
Future<bool?> openWord(BuildContext from) =>
    from.pushPaper<bool>(const WordForm(), paper: Paper.white);

/// The latest notice to the house, and how many people have read it.
class HouseWords extends StatelessWidget {
  const HouseWords({super.key});

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final last = context
        .watch<BoardStore>()
        .notices
        .where((n) => n.kind == NoticeKind.hostel)
        .fold<Notice?>(null, (a, b) => a == null || b.at.isAfter(a.at) ? b : a);
    if (last == null) return const SizedBox.shrink();
    final readers = last.readBy.where((id) => id != last.byId).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHead('The last word to the house'),
        CampusRow(
          title: last.title,
          sub:
              '${last.floor == null ? '' : '${HostelStore.floorName(last.floor!)}, '}${Fmt.ago(last.at, now)}, ${readers == 0 ? 'not read yet' : 'read by ${Fmt.plural(readers, 'person', 'people')}'}',
          trailing: Icon(Icons.chevron_right_rounded, color: context.hues.inkFaint),
          onTap: () => context.openLink(AppLink(LinkKind.notice, last.id)),
          rule: false,
        ),
      ],
    );
  }
}

/// The row that opens the list of everyone who lives here.
class ResidentsRow extends StatelessWidget {
  const ResidentsRow({super.key});

  @override
  Widget build(BuildContext context) {
    final all = context.campus.hostel.residents;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHead('Residents'),
        CampusRow(
          leading: FaceStack(all.take(3).toList(), size: 34, max: 3, edge: context.hues.ground),
          title: '${all.length} people in ${HostelStore.floors * HostelStore.roomsPerFloor} rooms',
          sub: 'Rooms, phones and guardians',
          trailing: Icon(Icons.chevron_right_rounded, color: context.hues.inkFaint),
          onTap: () => context.push(const ResidentsPage()),
          rule: false,
        ),
      ],
    );
  }
}
