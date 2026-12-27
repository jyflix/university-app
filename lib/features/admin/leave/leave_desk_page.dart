import 'package:flutter/rendering.dart' show RenderAbstractViewport;

import '../../../core/core.dart';
import 'cover.dart';
import 'leave_scene.dart';

/// A leave letter on the registrar's desk: who asks, which classes it leaves
/// open, who could take them, and what is decided.
class LeaveDeskPage extends StatefulWidget {
  const LeaveDeskPage(this.id, {super.key});
  final String id;

  @override
  State<LeaveDeskPage> createState() => _LeaveDeskPageState();
}

class _LeaveDeskPageState extends State<LeaveDeskPage> {
  final _scroll = PageScroll();
  final _slip = GlobalKey();

  /// Who takes the classes. Null until somebody chose, then `(id)` or `(null)`
  /// for nobody.
  (String?,)? _pick;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _grant(Leave l, String? cover) {
    // The letter was taken back in the meantime. The page shows that.
    if (l.status != LeaveStatus.pending) return;
    if (context.campus.people.byId(l.personId).role == Role.teacher) l.coverId = cover;
    context.campus.leave.decide(l.id, approve: true);
    _show();
  }

  /// Scrolls up, but only as far as the stamp stays in view. So the scene at the
  /// top can be seen as well, where whoever got the leave walks away.
  void _show() => WidgetsBinding.instance.addPostFrameCallback((_) {
    final slip = _slip.currentContext?.findRenderObject();
    if (!mounted || slip == null || !_scroll.hasClients) return;
    final to = Glide.atRest(() => RenderAbstractViewport.of(slip).getOffsetToReveal(slip, 1)).offset
        .clamp(0.0, _scroll.position.maxScrollExtent);
    context.calm
        ? _scroll.jumpTo(to)
        : _scroll.animateTo(to, duration: Moves.settle, curve: Moves.ease);
  });

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LeaveStore>();
    context.watch<TimetableStore>();
    final now = context.watchNow();
    final l = store.all.where((x) => x.id == widget.id).firstOrNull;
    if (l == null) {
      return const GonePage(
        title: 'Leave',
        line: 'This letter was taken back.',
        action: 'See the other letters',
        link: AppLink(LinkKind.leave),
      );
    }
    final people = context.campus.people;
    final who = people.byId(l.personId), plan = CoverPlan(context.campus, l);
    final waiting = l.status == LeaveStatus.pending;
    final coverId = waiting ? (_pick == null ? l.coverId ?? plan.best : _pick!.$1) : l.coverId;
    final cover = people.find(coverId);
    final light = IndoorLight.of(context);
    final days = l.days == 1 ? Fmt.date(l.from) : '${Fmt.date(l.from)} to ${Fmt.date(l.to)}';
    final open = plan.classes.length, off = plan.classes.where((s) => s.cancelled).length;
    final next = store.pending.where((x) => x.id != l.id).firstOrNull;

    return ScenePage(
      title: 'Leave for ${who.first}',
      ink: light.ink,
      edge: SceneEdge.flat,
      height: 380,
      share: .44,
      picture: 186,
      controller: _scroll,
      headline: SceneTitle(
        switch (l.status) {
          LeaveStatus.pending =>
            '${who.first} asks for ${l.days == 1 ? 'a day' : Fmt.plural(l.days, 'day')}',
          LeaveStatus.approved => '${who.first} may go',
          LeaveStatus.declined => '${who.first} stays',
        },
        above: days,
        below: switch (l.status) {
          _ when who.role != Role.teacher => '${who.title}, no classes to cover.',
          LeaveStatus.declined => 'The classes stay as they are.',
          _ when open == 0 => 'No class is touched.',
          LeaveStatus.pending => '${Fmt.plural(open, 'class', 'classes')} would stand open.',
          LeaveStatus.approved when off == open =>
            '${Fmt.plural(open, 'class', 'classes')} ${open == 1 ? 'is' : 'are'} cancelled.',
          LeaveStatus.approved =>
            off == 0
                ? '${cover!.styled} steps in.'
                : '${cover!.styled} takes ${open - off} of $open.',
        },
        ink: light.ink,
        size: MediaQuery.sizeOf(context).width < 380 ? 27 : 31,
      ),
      scene: (context, clear) => LeaveScene(
        asker: who,
        cover: l.status == LeaveStatus.declined || who.role != Role.teacher ? null : cover,
        gone: l.status == LeaveStatus.approved,
        board: _board(plan, who, now),
        clear: clear,
      ),
      footer: waiting ? _decide(context, plan, l, cover) : _after(context, next),
      children: [
        const SizedBox(height: 22),
        LeaveSlip(l, key: _slip),
        const SizedBox(height: 12),
        Text(
          '${who.first} has ${store.balance(who.id)} of 12 days left this year.',
          style: T.small.tint(context.hues.inkSoft),
        ),
        if (waiting && plan.classes.isNotEmpty) ...[
          SectionHead(open == 1 ? 'The class it touches' : 'The classes it touches'),
          for (final (i, s) in plan.classes.indexed)
            _ClassLine(s, now: now, rule: i < open - 1, fate: _fate(plan, cover, s)),
          const SectionHead('Who could take over'),
          for (final p in plan.teachers)
            _CoverRow(
              p,
              line: plan.line(p),
              on: p.id == coverId,
              onTap: plan.classes.any((s) => plan.canTake(p, s)) ? () => _choose(p.id) : null,
            ),
          _CoverRow(
            null,
            line: '${open == 1 ? 'It is' : 'They are'} cancelled and the students are told',
            on: coverId == null,
            onTap: () => _choose(null),
          ),
        ],
        ..._whoNext(plan, l, cover),
        if (l.status == LeaveStatus.approved && open > 0) ...[
          SectionHead('What happens to the ${open == 1 ? 'class' : 'classes'}'),
          for (final (i, s) in plan.classes.indexed)
            _ClassLine(
              s,
              now: now,
              rule: i < open - 1,
              fate: s.cancelled ? null : people.find(s.teacherId),
            ),
          const SizedBox(height: 14),
          Text('The students know it already.', style: T.body.tint(context.hues.inkSoft)),
        ],
      ],
    );
  }

  /// The people who hear of the decision: the one who asked, the one who steps
  /// in, and one of the students.
  List<Widget> _whoNext(CoverPlan plan, Leave l, Person? cover) {
    if (l.status == LeaveStatus.pending) return const [];
    final hers = plan.classes
        .where((s) => s.slot.section == context.campus.people.byId(Cast.student).section)
        .firstOrNull;
    final taken = plan.classes.where((s) => !s.cancelled).firstOrNull;
    return [
      for (final next in [
        if (l.personId == Cast.teacher)
          Handoff(
            to: Role.teacher,
            doing: l.status == LeaveStatus.approved ? 'to hear about it' : 'to pick other days',
            link: AppLink(LinkKind.leave, l.id),
          ),
        if (cover?.id == Cast.teacher && taken != null)
          Handoff(
            to: Role.teacher,
            doing: 'to step in',
            link: AppLink(LinkKind.register, taken.id),
          ),
        if (hers != null)
          Handoff(
            to: Role.student,
            doing: 'to read about it',
            link: AppLink(LinkKind.register, hers.id),
          ),
      ]) ...[const SizedBox(height: 14), next],
    ];
  }

  void _choose(String? id) {
    Buzz.tick(context);
    setState(() => _pick = (id,));
  }

  static Person? _fate(CoverPlan plan, Person? cover, ClassSession s) =>
      cover != null && plan.canTake(cover, s) ? cover : null;

  static (String, String) _board(CoverPlan plan, Person who, DateTime now) {
    final s = plan.classes.where((s) => !s.cancelled).firstOrNull ?? plan.classes.firstOrNull;
    if (s == null) {
      final l = plan.leave,
          away =
              'Away ${l.days == 1 ? Fmt.onDay(l.from, now) : 'for ${Fmt.plural(l.days, 'day')}'}';
      return (
        who.role == Role.teacher ? 'No class' : who.styled,
        switch (l.status) {
          LeaveStatus.pending => '$away?',
          LeaveStatus.approved => away,
          LeaveStatus.declined => 'On duty',
        },
      );
    }
    return (
      s.course.name,
      '${s.slot.section}, ${Fmt.weekdayShort(s.start)} ${Fmt.timeShort(s.start)}',
    );
  }

  Widget _decide(BuildContext context, CoverPlan plan, Leave l, Person? cover) {
    final takes = cover != null && plan.classes.any((s) => plan.canTake(cover, s));
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: CampusButton('Not this time', tone: Tone.quiet, onTap: () => _decline(context, l)),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 3,
          child: CampusButton(
            plan.classes.isEmpty
                ? 'Grant it'
                : (takes ? 'Grant, ${cover.first} steps in' : 'Grant and cancel'),
            onTap: () => _grant(l, takes ? cover.id : null),
          ),
        ),
      ],
    );
  }

  Widget _after(BuildContext context, Leave? next) => next == null
      ? CampusButton('Back', tone: Tone.quiet, onTap: () => Navigator.of(context).maybePop())
      : CampusButton(
          'Next, ${context.campus.people.byId(next.personId).styled}',
          onTap: () => context.goOn(AppLink(LinkKind.leave, next.id), LeaveDeskPage(next.id)),
        );

  Future<void> _decline(BuildContext context, Leave l) async {
    final who = context.campus.people.byId(l.personId);
    final why = await askWhy(
      context,
      title: 'Why not these days?',
      lead: '${who.first} reads your answer on the letter.',
      usual: const [
        'Too many people are away',
        'It is an exam week',
        'Nobody can take over',
        'Let us find another day',
      ],
    );
    if (why == null || !context.mounted) return;
    context.campus.leave.decide(l.id, approve: false, reason: why);
    _show();
  }
}

/// One class and what becomes of it: somebody's face, or cancelled.
class _ClassLine extends StatelessWidget {
  const _ClassLine(this.s, {required this.now, required this.rule, required this.fate});
  final ClassSession s;
  final DateTime now;
  final bool rule;
  final Person? fate;

  @override
  Widget build(BuildContext context) => CampusRow(
    leading: SizedBox(
      width: 46,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(Fmt.timeShort(s.start), style: T.figure.size(19).tint(context.hues.ink)),
      ),
    ),
    title: s.course.name,
    sub: '${s.slot.section}. ${Fmt.day(s.date, now)}, ${s.room}',
    rule: rule,
    trailing: Swap(
      alignment: Alignment.centerRight,
      child: fate == null
          ? const Pill(
              'Cancelled',
              key: ValueKey('off'),
              tone: PillTone.warn,
              icon: Icons.close_rounded,
            )
          : Pill(
              fate!.first,
              key: ValueKey(fate!.id),
              tone: PillTone.good,
              icon: Icons.check_rounded,
            ),
    ),
  );
}

/// Somebody who could step in. Without a person, the choice that nobody does.
class _CoverRow extends StatelessWidget {
  const _CoverRow(this.who, {required this.line, required this.on, required this.onTap});
  final Person? who;
  final String line;
  final bool on;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final h = context.hues, p = who;
    return Semantics(
      selected: on,
      child: CampusRow(
        leading: p == null ? const GlyphDisc(Icons.event_busy_rounded) : FaceAvatar.of(p),
        title: p?.styled ?? 'Nobody',
        sub: line,
        faint: onTap == null,
        rule: p != null,
        onTap: onTap,
        trailing: onTap == null
            ? null
            : Icon(
                on ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded,
                color: on ? h.bloomText : h.inkFaint,
              ),
      ),
    );
  }
}
