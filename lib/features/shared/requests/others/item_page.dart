import '../../../../core/core.dart';
import 'held_slip.dart';
import 'item.dart';

/// Somebody else's slip. They hold it up, you read it, and one tap makes you
/// the person who can do something about it.
class ItemPage extends StatelessWidget {
  const ItemPage(this.kind, this.id, {super.key});
  final String kind;
  final String id;

  @override
  Widget build(BuildContext context) {
    final item = Item.of(context, kind, id);
    if (item == null) return DeadEnd(kind);
    final me = context.me;
    final mine = item.whose?.id == me.id;
    final first = item.whose?.first ?? item.name?.split(' ').first;
    final owner = item.owner == me.role ? null : item.owner;
    final link = AppLink(kind, id);
    return CampusPage(
      title: mine
          ? 'Your ${item.what}'
          : (first == null ? 'Someone’s ${item.what}' : '$first’s ${item.what}'),
      lead: mine || item.sealed ? item.line : '${item.line} You can only read it here.',
      children: [
        const SizedBox(height: 6),
        HeldSlip(
          face: item.whose?.face ?? item.face,
          name: item.whose?.name ?? item.name ?? '',
          wall: _wallOf(kind),
          child: item.slip,
        ),
        const SizedBox(height: 26),
        if (item.next case final next? when next != me.role)
          Handoff(to: next, doing: item.doing, link: link)
        else if (owner != null)
          OpenAs(owner, line: _other, link: link),
        // Whoever hears that somebody is ill may want to ask how they are.
        if (kind == LinkKind.visit && !mine)
          if (item.whose case final who?) ...[
            const SizedBox(height: 10),
            CampusButton(
              'Write to ${who.first}',
              icon: Icons.chat_bubble_rounded,
              tone: Tone.quiet,
              onTap: () => context.writeTo(who),
            ),
          ],
      ],
    );
  }
}

/// The page for a link to a kind of slip without a single one to show. It says
/// how such slips work and whose desk they go to.
class DeskPage extends StatelessWidget {
  const DeskPage(this.kind, {super.key});
  final String kind;

  /// What it is, how it goes, whose desk it is, and who starts it.
  static ({String title, String line, IconData icon, Paper paper, Role desk, Role from})? _about(
    String kind,
  ) => switch (kind) {
    LinkKind.outpass => (
      title: 'Outpasses',
      line: 'A student asks, a guardian signs, and the warden puts a stamp on it.',
      icon: Icons.confirmation_number_rounded,
      paper: Paper.canary,
      desk: Role.warden,
      from: Role.student,
    ),
    LinkKind.order => (
      title: 'Canteen tokens',
      line: 'Every order gets a token and hangs on the rail until it is cooked.',
      icon: Icons.restaurant_rounded,
      paper: Paper.pink,
      desk: Role.cafeteria,
      from: Role.student,
    ),
    LinkKind.invoice => (
      title: 'Bills',
      line: 'The accounts office writes them, guardians pay them.',
      icon: Icons.receipt_long_rounded,
      paper: Paper.sky,
      desk: Role.accounts,
      from: Role.guardian,
    ),
    LinkKind.wallet => (
      title: 'Campus wallets',
      line: 'Students have one, and guardians fill it. Nobody else sees what is in it.',
      icon: Icons.account_balance_wallet_rounded,
      paper: Paper.sky,
      desk: Role.guardian,
      from: Role.student,
    ),
    LinkKind.work => (
      title: 'Assignments',
      line: 'Teachers set them, students hand them in, and marks come back.',
      icon: Icons.description_rounded,
      paper: Paper.white,
      desk: Role.teacher,
      from: Role.student,
    ),
    LinkKind.register => (
      title: 'Class registers',
      line: 'Teachers close one after every class. Guardians hear about anyone who was missing.',
      icon: Icons.fact_check_rounded,
      paper: Paper.buff,
      desk: Role.teacher,
      from: Role.guardian,
    ),
    LinkKind.result => (
      title: 'Results',
      line: 'They come in a sealed envelope that the student opens.',
      icon: Icons.mail_rounded,
      paper: Paper.white,
      desk: Role.student,
      from: Role.guardian,
    ),
    LinkKind.applicant => (
      title: 'Applicants',
      line:
          'Everyone who wants to study here has a file, from the first question to the first day.',
      icon: Icons.folder_shared_rounded,
      paper: Paper.buff,
      desk: Role.admissions,
      from: Role.admin,
    ),
    LinkKind.loan => (
      title: 'Library slips',
      line: 'Every book that is out has one, with the day it is due.',
      icon: Icons.menu_book_rounded,
      paper: Paper.mint,
      desk: Role.librarian,
      from: Role.student,
    ),
    LinkKind.paper => (
      title: 'Certificates',
      line: 'Students ask for them, and the registrar puts a seal on each one.',
      icon: Icons.workspace_premium_rounded,
      paper: Paper.white,
      desk: Role.admin,
      from: Role.student,
    ),
    LinkKind.poll => (
      title: 'Questions to a class',
      line: 'A teacher asks, the class answers on their phones, and everyone sees the bars grow.',
      icon: Icons.poll_rounded,
      paper: Paper.pink,
      desk: Role.teacher,
      from: Role.student,
    ),
    LinkKind.leave => (
      title: 'Leave',
      line:
          'Staff have twelve days a year and ask the registrar. Students need an outpass to go out, and a note from ${University.clinic} when they are ill.',
      icon: Icons.event_available_rounded,
      paper: Paper.buff,
      desk: Role.admin,
      from: Role.teacher,
    ),
    _ => null,
  };

  /// Whether there is anything to say about [kind].
  static bool knows(String kind) => _about(kind) != null;

  @override
  Widget build(BuildContext context) {
    final about = _about(kind)!;
    final me = context.me;
    final keeper = context.campus.people.persona(about.desk);
    final others = [
      for (final r in [about.desk, about.from])
        if (r != me.role) r,
    ];
    return CampusPage(
      title: about.title,
      lead: about.line,
      children: [
        const SizedBox(height: 6),
        HeldSlip(
          face: keeper.face,
          name: keeper.name,
          wall: _wallOf(kind),
          child: SlipNote(
            paper: about.paper,
            icon: about.icon,
            title: keeper.styled,
            line: keeper.title,
          ),
        ),
        const SizedBox(height: 26),
        for (final (i, r) in others.indexed)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
            child: OpenAs(r, line: _other, link: AppLink(kind)),
          ),
      ],
    );
  }
}

/// The page for a link to something that is not there any more. It shows the
/// stub that is left when a slip has been torn off.
class DeadEnd extends StatelessWidget {
  const DeadEnd(this.kind, {super.key});
  final String kind;

  @override
  Widget build(BuildContext context) => CampusPage(
    title: 'This slip is gone',
    lead: 'It was taken back, or the campus was set up anew since the link was made.',
    footer: CampusButton(
      'Go back',
      icon: Icons.arrow_back_rounded,
      onTap: () => Navigator.of(context).maybePop(),
    ),
    children: [
      const SizedBox(height: 6),
      HeldSlip(
        face: null,
        name: '',
        wall: _wallOf(kind),
        child: ExcludeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Slip(
                paper: Paper.white,
                bottom: SlipEdge.zigzag,
                padding: EdgeInsets.fromLTRB(18, 14, 18, 22),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: SlipHead(title: 'Stub', issuer: 'The rest was torn off here'),
                ),
              ),
              SizedBox(
                height: 96,
                child: LayoutBuilder(
                  builder: (context, box) => Stack(
                    clipBehavior: Clip.none,
                    children: [
                      // Two scraps that stayed behind.
                      Positioned(
                        left: box.maxWidth * .16,
                        top: 24,
                        child: Transform.rotate(
                          angle: -.4,
                          child: const Slip(
                            paper: Paper.white,
                            top: SlipEdge.zigzag,
                            lift: .5,
                            padding: EdgeInsets.zero,
                            child: SizedBox(width: 44, height: 26),
                          ),
                        ),
                      ),
                      Positioned(
                        right: box.maxWidth * .2,
                        top: 40,
                        child: Transform.rotate(
                          angle: .55,
                          child: const Slip(
                            paper: Paper.white,
                            bottom: SlipEdge.zigzag,
                            lift: .5,
                            padding: EdgeInsets.zero,
                            child: SizedBox(width: 32, height: 22),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 20),
      CampusRow(
        leading: const GlyphDisc(Icons.inbox_rounded),
        title: 'Look in your inbox',
        sub: 'Newer messages have links that work',
        rule: false,
        onTap: () => context.openLink(const AppLink(LinkKind.inbox)),
      ),
    ],
  );
}

const _other = 'See it with other eyes';

/// The wall behind whoever holds the slip, never the colour of the slip.
Color _wallOf(String kind) => switch (kind) {
  LinkKind.outpass => const Color(0xFFBFE3F2),
  LinkKind.order || LinkKind.poll => const Color(0xFFD3EBCB),
  LinkKind.invoice || LinkKind.wallet || LinkKind.result => const Color(0xFFFFD9B8),
  LinkKind.loan || LinkKind.visit => const Color(0xFFF6D6E4),
  LinkKind.visitor || LinkKind.parcel => const Color(0xFFFFE6A6),
  _ => const Color(0xFFC9D9F7),
};
