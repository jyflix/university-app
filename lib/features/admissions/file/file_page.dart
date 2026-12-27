import '../../../core/core.dart';
import '../../shared/applicants/words.dart';
import '../garden/greenhouse_light.dart';
import 'admission_card.dart';
import 'folder.dart';
import 'interview.dart';
import 'notes.dart';
import 'offer_page.dart';
import 'potting_scene.dart';
import 'reach.dart';

/// The parts of a file where something can be missing.
enum FileSpot { papers, interview }

/// One applicant: their plant on the potting table, and under it the buff
/// folder with everything the desk knows.
class FilePage extends StatefulWidget {
  const FilePage(this.id, {super.key, this.spot, this.fresh = false});
  final String id;

  /// Scrolls here first, because something is missing in this place.
  final FileSpot? spot;

  /// Whether the file was made a moment ago. Its seed then falls into the pot.
  final bool fresh;

  @override
  State<FilePage> createState() => _FilePageState();
}

class _FilePageState extends State<FilePage> {
  final _scene = GlobalKey<PottingSceneState>();
  final _papers = GlobalKey(), _interview = GlobalKey();
  final _scroll = PageScroll();

  /// The stage of the file when the page was opened.
  late final Stage? _cameAs = context.campus.admissions.all
      .where((a) => a.id == widget.id)
      .firstOrNull
      ?.stage;
  bool _learned = false;

  @override
  void initState() {
    super.initState();
    if (widget.spot case final spot?) {
      Future.delayed(const Duration(milliseconds: 650), () => _goTo(spot));
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _goTo(FileSpot spot) {
    final at = (spot == FileSpot.papers ? _papers : _interview).currentContext;
    if (!mounted || at == null || !at.mounted) return;
    Scrollable.ensureVisible(
      at,
      alignment: .22,
      duration: context.motion(Moves.settle),
      curve: Moves.ease,
    );
  }

  void _top() {
    if (_scroll.offset > 4) {
      context.calm
          ? _scroll.jumpTo(0)
          : _scroll.animateTo(0, duration: Moves.settle, curve: Moves.ease);
    }
  }

  void _moveOn(Applicant a) {
    setState(() => _learned = true);
    if (a.atRegistrar) {
      context.push(OfferPage(a.id));
      return;
    }
    if (a.holds(context.campus.clock.now) != null) {
      return _goTo(a.stage == Stage.verified ? FileSpot.interview : FileSpot.papers);
    }
    if (a.stage == Stage.verified) {
      context.push(OfferPage(a.id));
      return;
    }
    _top();
    final store = context.campus.admissions;
    if (store.advance(a.id)) {
      say(
        context,
        a.movedOn,
        icon: a.stage == Stage.enrolled ? Icons.local_florist_rounded : Icons.arrow_upward_rounded,
        paper: Paper.buff,
      );
    } else if (store.blocker(a) case final why?) {
      say(context, why, icon: Icons.priority_high_rounded, paper: Paper.buff);
    }
  }

  void _set(Applicant a, String paper, bool received) {
    context.campus.admissions.setPaper(a.id, paper, received: received);
    Buzz.tap(context);
    if (received && a.missing.isEmpty && a.stage == Stage.applied) {
      say(
        context,
        'All five are in. ${a.first} can be verified.',
        icon: Icons.inventory_2_rounded,
        paper: Paper.buff,
      );
    }
  }

  void _remind(Applicant a) {
    remind(context, a);
    Buzz.tap(context);
    _top();
    _scene.currentState?.water();
  }

  void _back(Applicant a) {
    context.campus.admissions.stepBack(a.id);
    Buzz.tap(context);
    _top();
    say(
      context,
      '${a.first} is back with the ${a.stage.many.toLowerCase()}',
      icon: Icons.undo_rounded,
      paper: Paper.buff,
    );
  }

  Future<void> _withdraw(Applicant a) async {
    final offered = a.stage == Stage.offered;
    if (!await confirm(
      context,
      title: offered ? 'Did ${a.first} decline?' : 'Close ${a.first}’s file?',
      line:
          '${offered ? 'Their seat is free for someone else.' : 'Do this when they no longer want a place.'} The plant leaves the greenhouse. The file stays in the drawer, but this cannot be undone.',
      yes: offered ? 'Close the file' : 'Withdraw it',
      no: 'Keep it',
    )) {
      return;
    }
    if (!mounted) return;
    context.campus.admissions.withdraw(a.id);
    Buzz.thud(context);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AdmissionStore>();
    final now = context.watchNow();
    final a = store.all.where((a) => a.id == widget.id).firstOrNull;
    if (a == null) {
      return const GonePage(
        title: 'Applicant',
        line: 'This file is not in the drawer any more.',
        action: 'See all files',
        link: AppLink(LinkKind.applicant),
      );
    }
    final light = GreenhouseLight.of(context, now);
    final programme = store.programme(a.programmeId);
    final flower = a.stage == Stage.enrolled;
    return ScenePage(
      title: a.name,
      ink: light.sky.barInk,
      height: 440,
      picture: 214,
      edge: SceneEdge.flat,
      controller: _scroll,
      headline: SceneTitle(
        a.name,
        above: programme.name,
        below: flower
            ? 'Enrolled. ${Fmt.plural(store.left(programme.id), 'seat')} left after them.'
            : a.line(now),
        ink: light.sky.ink,
      ),
      scene: (context, clear) => PottingScene(
        key: _scene,
        a: a,
        clear: clear,
        light: light,
        fresh: widget.fresh,
        hint: !_learned,
        onMoveOn: () => _moveOn(a),
        onRefused: () => say(
          context,
          a.holds(now) ?? (flower ? 'It is in flower already' : 'This file is closed'),
          icon: Icons.priority_high_rounded,
          paper: Paper.buff,
        ),
      ),
      footer: a.withdrawn || flower ? null : _action(context, a, now),
      children: [
        if (flower) AdmissionCard(a, fresh: _cameAs != Stage.enrolled),
        const SizedBox(height: 22),
        Row(
          children: [
            Expanded(
              child: CampusButton(
                'Call',
                tone: Tone.quiet,
                icon: Icons.call_rounded,
                onTap: () => callApplicant(context, a),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: CampusButton(
                'Write',
                tone: Tone.quiet,
                icon: Icons.chat_bubble_rounded,
                onTap: () =>
                    writeToApplicant(context, a, onReminded: () => _scene.currentState?.water()),
              ),
            ),
          ],
        ),
        const SizedBox(height: 26),
        KeyedSubtree(
          key: _papers,
          child: ApplicantFolder(a, onSet: (paper, received) => _set(a, paper, received)),
        ),
        if (a.stage.index >= Stage.offered.index || a.atRegistrar) ...[
          const SizedBox(height: 14),
          CampusRow(
            leading: a.atRegistrar
                ? FaceAvatar.of(context.campus.people.persona(Role.admin), size: 40)
                : const GoldSeal(size: 40, ribbons: false),
            title: 'The offer letter',
            sub: a.atRegistrar
                ? 'Signed. ${context.campus.people.persona(Role.admin).first} puts the seal on it.'
                : 'Signed, sealed and sent. Read it again.',
            trailing: Icon(Icons.chevron_right_rounded, color: context.hues.inkFaint),
            rule: false,
            onTap: () => context.push(OfferPage(a.id)),
          ),
        ],
        if (a.stage.index >= Stage.verified.index || a.interviewAt != null)
          KeyedSubtree(
            key: _interview,
            child: InterviewPart(a, startOpen: widget.spot == FileSpot.interview),
          ),
        NotesPart(a),
        if (!a.withdrawn && !flower) ...[
          const SizedBox(height: 30),
          if (a.stage.index > 0)
            CampusButton(
              'Step back to ${Stage.values[a.stage.index - 1].growth.toLowerCase()}',
              tone: Tone.ghost,
              icon: Icons.undo_rounded,
              onTap: () => _back(a),
            ),
          CampusButton(
            a.stage == Stage.offered ? '${a.first} declined the offer' : 'Withdraw the application',
            tone: Tone.ghost,
            icon: Icons.folder_off_rounded,
            onTap: () => _withdraw(a),
          ),
        ],
      ],
    );
  }

  Widget _action(BuildContext context, Applicant a, DateTime now) => Swap(
    child: KeyedSubtree(
      key: ValueKey((a.stage, a.holds(now) == null, a.remindedToday(now))),
      child: switch (a) {
        _ when a.atRegistrar => Handoff(
          to: Role.admin,
          doing: 'to seal the offer',
          link: AppLink(LinkKind.applicant, a.id),
        ),
        _ when a.holds(now) == null => CampusButton(
          a.moveOn,
          icon: a.stage == Stage.verified ? Icons.mail_rounded : Icons.arrow_upward_rounded,
          onTap: () => _moveOn(a),
        ),
        _ when a.talksLater(now) => CampusButton(
          'We have talked',
          icon: Icons.forum_rounded,
          onTap: () => talked(context, a),
        ),
        Applicant(stage: Stage.verified) => CampusButton(
          'Find a time for the interview',
          icon: Icons.event_rounded,
          onTap: () => _goTo(FileSpot.interview),
        ),
        _ when a.remindedToday(now) => const CampusButton(
          'Reminded today',
          icon: Icons.check_rounded,
          onTap: null,
        ),
        _ => CampusButton(
          'Remind ${a.first}',
          icon: Icons.water_drop_rounded,
          onTap: () => _remind(a),
        ),
      },
    ),
  );
}
