import 'package:flutter/services.dart';

import '../../../../core/core.dart';
import 'held_paper.dart';
import 'paper_form.dart';

/// The page of one request to the registrar: the paper, who has it, and what the
/// student can do. A waiting request can be taken back, a sealed paper can be
/// tilted and shared, and a declined one can be asked for again.
class PaperPage extends StatelessWidget {
  const PaperPage({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context) {
    final papers = context.watch<PaperStore>();
    final r = papers.all.where((p) => p.id == id).firstOrNull;
    if (r == null) {
      return const GonePage(
        title: 'Papers',
        line: 'This request was taken back',
        action: 'See all papers',
        link: AppLink(LinkKind.paper),
      );
    }
    final now = context.watchNow();
    final h = context.hues;
    final people = context.campus.people;
    final registrar = people.persona(Role.admin);
    final sealed = r.status == PaperStatus.sealed, refused = r.status == PaperStatus.refused;
    return CampusPage(
      title: r.kind.label,
      lead: switch (r.status) {
        PaperStatus.asked => 'It lies on ${registrar.styled}’s desk in the Clock Tower.',
        PaperStatus.sealed => 'Drag it sideways and the gold catches the light.',
        PaperStatus.refused =>
          r.declineReason == null
              ? '${registrar.styled} said no.'
              : '${registrar.styled} said no, and why.',
      },
      footer: switch (r.kind) {
        _ when !sealed => null,
        PaperKind.idCard || PaperKind.nameChange => CampusButton(
          'See your card',
          icon: Icons.badge_rounded,
          onTap: () => context.openLink(const AppLink(LinkKind.card)),
        ),
        _ => CampusButton('Share', icon: Icons.ios_share_rounded, onTap: () => _share(context, r)),
      },
      children: [
        const SizedBox(height: 6),
        Swap(
          child: sealed
              ? HeldPaper(r, key: const ValueKey('sealed'), onOpen: () => Buzz.tap(context))
              : PaperSlip(r, key: const ValueKey('paper'), lift: .6),
        ),
        const SizedBox(height: 26),
        Hands([
          Hand(people.byId(r.studentId), 'Asked', r.at),
          Hand(
            registrar,
            sealed ? 'Sealed' : (refused ? 'Declined' : 'Seals it'),
            r.decidedAt,
            stopped: refused,
          ),
        ]),
        const SizedBox(height: 20),
        if (r.status == PaperStatus.asked) ...[
          Handoff(to: Role.admin, doing: 'to seal it', link: AppLink(LinkKind.paper, r.id)),
          const SizedBox(height: 14),
        ],
        if (refused) ...[
          Text(
            'You can ask again, or talk about it at the Clock Tower office.',
            style: T.body.tint(h.inkSoft),
          ),
          const SizedBox(height: 16),
          Builder(
            builder: (button) => CampusButton(
              'Ask again',
              icon: Icons.edit_rounded,
              onTap: () => button.pushPaper(PaperForm(r.kind, like: r), paper: Paper.white),
            ),
          ),
          const SizedBox(height: 14),
        ],
        if (r.kind != PaperKind.nameChange)
          Fact(r.kind == PaperKind.idCard ? 'Old card' : 'For', r.why),
        Fact('Asked', '${Fmt.day(r.at, now)} at ${Fmt.time(r.at)}'),
        Fact('Serial', r.serial),
        if (r.status == PaperStatus.asked) ...[
          const SizedBox(height: 18),
          CampusButton('Take it back', tone: Tone.ghost, onTap: () => _takeBack(context, papers)),
        ],
      ],
    );
  }

  void _takeBack(BuildContext context, PaperStore papers) {
    Buzz.tap(context);
    say(context, 'Request taken back', icon: Icons.undo_rounded, paper: Paper.white);
    Navigator.of(context).pop();
    papers.withdraw(id);
  }

  void _share(BuildContext context, PaperRequest r) {
    final guardian = context.campus.people.find(context.me.guardianId);
    showCampusSheet<void>(
      context,
      title: 'Share this paper',
      lead: 'Whoever has the serial can check the paper with the registrar.',
      builder: (sheet) => Column(
        children: [
          if (guardian != null)
            CampusRow(
              leading: FaceAvatar.of(guardian),
              title: guardian.name,
              sub: 'Gets a copy to look at',
              onTap: () {
                Navigator.pop(sheet);
                context.campus.papers.share(r.id, guardian.id);
                say(
                  context,
                  '${guardian.first} has a copy now',
                  icon: Icons.ios_share_rounded,
                  paper: Paper.white,
                );
              },
            ),
          CampusRow(
            leading: const GlyphDisc(Icons.tag_rounded),
            title: 'Copy the serial',
            sub: '${r.serial}, to paste into a form',
            rule: false,
            onTap: () {
              Clipboard.setData(ClipboardData(text: r.serial));
              Navigator.pop(sheet);
              say(
                context,
                '${r.serial} copied',
                icon: Icons.content_copy_rounded,
                paper: Paper.white,
              );
            },
          ),
        ],
      ),
    );
  }
}
