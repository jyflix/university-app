import '../../../../core/core.dart';
import 'paper_form.dart';

/// The overview of everything a student gets from the registrar: a pad for each
/// kind of paper that can be asked for, and below it the requests made so far.
class PapersPage extends StatelessWidget {
  const PapersPage({super.key});

  static const _icons = {
    PaperKind.bonafide: Icons.workspace_premium_rounded,
    PaperKind.transcript: Icons.format_list_numbered_rounded,
    PaperKind.idCard: Icons.badge_rounded,
    PaperKind.nameChange: Icons.spellcheck_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final mine = context.watch<PaperStore>().of(context.me.id);
    final now = context.watchNow();
    final registrar = context.campus.people.persona(Role.admin);
    final open = [
      for (final p in mine)
        if (p.status == PaperStatus.asked) p,
    ];
    final refused = [
      for (final p in mine)
        if (p.status == PaperStatus.refused) p,
    ];
    final sealed = [
      for (final p in mine)
        if (p.status == PaperStatus.sealed) p,
    ];
    return CampusPage(
      title: 'Papers',
      lead: 'Take a slip and fill it in. ${registrar.styled} seals it.',
      children: [
        const SizedBox(height: 4),
        PadTray([
          for (final k in PaperKind.values)
            Pad(
              k.label,
              icon: _icons[k]!,
              paper: Paper.white,
              onTap: (sheet) => sheet.pushPaper(PaperForm(k), paper: Paper.white),
            ),
        ]),
        if (mine.isEmpty) ...[
          const SizedBox(height: 20),
          const EmptyState(
            title: 'No papers yet',
            line: 'What you ask for shows up here, and stays once it is sealed.',
          ),
        ],
        if (open.isNotEmpty) ...[
          const SectionHead('On the way'),
          for (final (i, p) in open.indexed)
            Appear(key: ValueKey(p.id), index: i, child: _Letter(p, now)),
        ],
        if (sealed.isNotEmpty) ...[
          const SectionHead('Yours to keep'),
          for (final (i, p) in sealed.indexed)
            Appear(key: ValueKey(p.id), index: open.length + i, child: _Letter(p, now)),
        ],
        if (refused.isNotEmpty) ...[
          const SectionHead('Declined'),
          for (final (i, p) in refused.indexed)
            Appear(
              key: ValueKey(p.id),
              index: open.length + sealed.length + i,
              child: _Letter(p, now),
            ),
        ],
      ],
    );
  }
}

/// One request, drawn as a folded letter. It carries the registrar's face while
/// it waits, a gold seal once it is sealed, and a red sign when it was declined.
class _Letter extends StatelessWidget {
  const _Letter(this.paper, this.now);
  final PaperRequest paper;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final registrar = context.campus.people.persona(Role.admin);
    final (String line, Widget mark) = switch (paper.status) {
      PaperStatus.asked => ('On ${registrar.first}’s desk', FaceAvatar.of(registrar, size: 46)),
      PaperStatus.refused => (
        'Declined ${Fmt.onDay(paper.decidedAt!, now)}',
        const Icon(Icons.block_rounded, size: 34, color: Hues.stampRed),
      ),
      PaperStatus.sealed => (
        'Sealed ${Fmt.onDay(paper.decidedAt!, now)}',
        const GoldSeal(size: 58),
      ),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Press(
        onTap: () => context.openLink(AppLink(LinkKind.paper, paper.id)),
        give: .98,
        child: Slip(
          paper: Paper.white,
          lift: paper.status == PaperStatus.asked ? .5 : 1,
          padding: EdgeInsets.zero,
          child: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 14, 98, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(paper.kind.label, style: T.heading),
                        const SizedBox(height: 3),
                        Text(
                          paper.why,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: T.body.tint(Hues.slipInkSoft),
                        ),
                      ],
                    ),
                  ),
                  CustomPaint(
                    painter: _FlapPainter(),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 11, 98, 14),
                      child: Text(
                        line,
                        style: T.label.tint(
                          paper.status == PaperStatus.refused ? Hues.stampRed : Hues.slipInk,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              Positioned(top: 0, bottom: 0, right: 18, width: 62, child: Center(child: mark)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Draws the lower flap of a folded letter: a slightly darker ground, with a
/// shadow along the fold at its upper edge.
class _FlapPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final top = Rect.fromLTWH(0, 0, size.width, 7);
    canvas
      ..drawRect(Offset.zero & size, Paint()..color = const Color(0x0C2A1A50))
      ..drawRect(
        top,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x262A1A50), Color(0x002A1A50)],
          ).createShader(top),
      );
  }

  @override
  bool shouldRepaint(_FlapPainter old) => false;
}
