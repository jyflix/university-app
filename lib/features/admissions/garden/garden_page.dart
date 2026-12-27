import '../../../core/core.dart';
import '../../shared/applicants/plant_picture.dart';
import '../../shared/applicants/words.dart';
import '../file/file_page.dart';
import '../file/offer_page.dart';
import '../files/files_page.dart';
import 'beds.dart';
import 'greenhouse.dart';
import 'greenhouse_light.dart';
import 'growth_rail.dart';
import 'in_hand.dart';

/// The first page of the admission desk: every applicant as a plant in the
/// greenhouse, then the one you picked, then whatever cannot wait.
class GardenPage extends StatefulWidget {
  const GardenPage({super.key});

  @override
  State<GardenPage> createState() => _GardenPageState();
}

class _GardenPageState extends State<GardenPage> {
  final _house = GlobalKey<GreenhouseState>();
  final _scroll = PageScroll();
  String? _picked;
  Stage _here = Stage.verified;
  bool _learned = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// The plant that is picked until you touch another: somebody who can have an
  /// offer, else somebody who has one, else anybody.
  static Applicant? _first(AdmissionStore store, DateTime now) =>
      _ready(store, now).firstOrNull ??
      store.at(Stage.offered).firstOrNull ??
      store.all.where((a) => !a.withdrawn).firstOrNull;

  static Iterable<Applicant> _ready(AdmissionStore store, DateTime now) =>
      store.at(Stage.verified).where((a) => a.holds(now) == null);

  /// Moves a file on after its plant was pulled up. An offer has to be signed
  /// first, so that opens the letter. False when something is missing.
  bool _moveOn(String id) {
    final store = context.campus.admissions, a = store.byId(id);
    if (a.stage == Stage.verified && store.blocker(a) == null) {
      context.push(OfferPage(id));
      return true;
    }
    if (!store.advance(id)) return false;
    say(
      context,
      a.movedOn,
      icon: a.stage == Stage.enrolled ? Icons.local_florist_rounded : Icons.arrow_upward_rounded,
      paper: Paper.buff,
    );
    return true;
  }

  /// The button does what a pull on the plant does.
  void _grow(String id) {
    if (context.campus.admissions.byId(id).stage == Stage.verified) {
      context.push(OfferPage(id));
      return;
    }
    _top();
    _house.currentState?.moveOn(id);
  }

  void _remind(Applicant a) {
    remind(context, a);
    _house.currentState?.water(a.id);
    Buzz.tap(context);
    _top();
  }

  void _pick(Applicant a) {
    setState(() => _picked = a.id);
    _top();
    WidgetsBinding.instance.addPostFrameCallback((_) => _house.currentState?.show(a.id));
  }

  void _top() {
    if (_scroll.offset < 4) return;
    context.calm
        ? _scroll.jumpTo(0)
        : _scroll.animateTo(0, duration: Moves.settle, curve: Moves.ease);
  }

  void _open(String id) {
    final a = context.campus.admissions.byId(id);
    context.push(
      FilePage(
        id,
        spot: a.holds(context.campus.clock.now) == null
            ? null
            : (a.stage == Stage.verified ? FileSpot.interview : FileSpot.papers),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AdmissionStore>();
    final now = context.watchNow();
    final light = GreenhouseLight.of(context, now);
    final picked =
        store.all.where((a) => a.id == _picked && !a.withdrawn).firstOrNull ?? _first(store, now);
    final (line, below) = _say(store, now);
    // On a short screen the plants need the room more than the words do, and
    // the button for the picked one comes before the numbers.
    final low = MediaQuery.sizeOf(context).height < 720,
        short = low || MediaQuery.textScalerOf(context).scale(10) > 12;
    final headline = SceneTitle(
      line,
      above: short ? null : '${Fmt.greeting(light.hour)}, ${context.me.first}',
      below: short ? null : below,
      ink: light.sky.ink,
    );
    final rail = GrowthRail(
      counts: {for (final s in Stage.values) s: store.count(s)},
      here: _here,
      onGo: (s) => _house.currentState?.walkTo(s),
    );
    final inHand = picked == null
        ? null
        : InHand(
            picked,
            onMoveOn: () => _grow(picked.id),
            onRemind: () => _remind(picked),
            onTalked: () => talked(context, picked),
            onOpen: () => _open(picked.id),
          );
    return SceneHome(
      title: 'Garden',
      height: 468,
      ink: light.sky.barInk,
      controller: _scroll,
      scene: Greenhouse(
        key: _house,
        clear: SceneTitle.clearOf(context, headline),
        light: light,
        // New seeds are planted at the end of the row.
        stages: {
          for (final s in Stage.values)
            s: s == Stage.enquiry ? store.at(s).reversed.toList() : store.at(s),
        },
        picked: picked?.id,
        hint: !_learned,
        onPick: (id) => setState(() => _picked = id),
        onMoveOn: _moveOn,
        onOpen: _open,
        onLearned: () => setState(() => _learned = true),
        onWalk: (s) => setState(() => _here = s),
      ),
      headline: headline,
      children: [
        const OutageLine('admin'),
        const SizedBox(height: 4),
        if (low && inHand != null) ...[
          inHand,
          const SizedBox(height: 22),
          rail,
        ] else ...[
          rail,
          const SizedBox(height: 22),
          ?inHand,
        ],
        ..._waiting(store, now),
        SectionHead('Seats', trailing: _Legend()),
        SeatBeds(onOpen: (p) => context.push(FilesPage(programmeId: p.id))),
        ..._sources(store),
      ],
    );
  }

  (String, String) _say(AdmissionStore store, DateTime now) {
    final offers = store.count(Stage.offered), ready = _ready(store, now).length;
    final tight = AdmissionStore.programmes.reduce(
          (a, b) => store.left(b.id) < store.left(a.id) ? b : a,
        ),
        left = store.left(tight.id);
    return (
      offers > 0
          ? '${Fmt.plural(offers, 'offer')} out'
          : switch (store.count(Stage.enquiry)) {
              _ when ready > 0 => '$ready ready for an offer',
              0 => 'Nothing to grow yet',
              final seeds => '${Fmt.plural(seeds, 'seed')} in the soil',
            },
      left == 0 ? '${tight.short} is full' : '${Fmt.plural(left, 'seat')} left in ${tight.short}',
    );
  }

  /// What cannot wait: offers that lie with the registrar, interviews in the
  /// next two days, and files that need a paper or an interview time.
  List<Widget> _waiting(AdmissionStore store, DateTime now) {
    final soon = [
      for (final a in store.at(Stage.verified))
        if (a.interviewAt case final at? when at.isAfter(now) && at.difference(now).inHours < 48) a,
    ]..sort((a, b) => a.interviewAt!.compareTo(b.interviewAt!));
    final stuck = [
      for (final a in store.at(Stage.applied))
        if (a.need != null) a,
      for (final a in store.at(Stage.verified))
        if (a.need != null) a,
    ];
    final dry = [
      for (final a in stuck)
        if (!a.remindedToday(now)) a,
    ];
    final shown = stuck.length > 5 ? 4 : stuck.length;
    final upstairs = store.toSeal, registrar = context.campus.people.persona(Role.admin).first;
    return [
      if (upstairs.isNotEmpty) SectionHead('With $registrar for the seal'),
      for (final (i, a) in upstairs.indexed)
        CampusRow(
          key: ValueKey('upstairs ${a.id}'),
          leading: PlantThumb(a),
          title: a.name,
          sub: 'Signed ${Fmt.dayTimeIn(a.signedAt!, now)}',
          trailing: Icon(Icons.chevron_right_rounded, size: 21, color: context.hues.inkFaint),
          rule: i < upstairs.length - 1,
          onTap: () => _open(a.id),
        ),
      if (soon.isNotEmpty)
        SectionHead(
          'Interviews',
          action: 'All files',
          onAction: () => context.push(const FilesPage()),
        ),
      for (final (i, a) in soon.indexed)
        CampusRow(
          key: ValueKey('soon ${a.id}'),
          leading: _TimeBlock(a.interviewAt!, now),
          title: a.name,
          sub: '${store.programme(a.programmeId).short}. Entrance score ${a.score}.',
          rule: i < soon.length - 1,
          onTap: () => _open(a.id),
        ),
      if (stuck.isNotEmpty)
        SectionHead(
          'Thirsty',
          action: dry.length > 1 ? 'Remind all ${dry.length}' : null,
          onAction: () => _remindAll(dry),
        ),
      for (final (i, a) in stuck.take(shown).indexed)
        CampusRow(
          key: ValueKey('thirsty ${a.id}'),
          leading: PlantThumb(a),
          title: a.name,
          sub: a.remindedToday(now) ? '${a.need}. Reminded today.' : a.need,
          trailing: Icon(
            a.remindedToday(now) ? Icons.done_rounded : Icons.chevron_right_rounded,
            size: 21,
            color: context.hues.inkFaint,
          ),
          rule: i < shown - 1,
          onTap: () => _pick(a),
        ),
      if (stuck.length > shown)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: CampusButton(
            '${stuck.length - shown} more like this',
            tone: Tone.ghost,
            onTap: () => context.push(const FilesPage(stuck: true)),
          ),
        ),
    ];
  }

  void _remindAll(List<Applicant> dry) {
    for (final a in dry) {
      remind(context, a);
      _house.currentState?.water(a.id);
    }
    Buzz.tap(context);
    say(
      context,
      '${dry.length} reminders written. They stay on this phone.',
      icon: Icons.water_drop_rounded,
      paper: Paper.buff,
    );
    _top();
    _house.currentState?.walkTo(Stage.applied);
  }

  List<Widget> _sources(AdmissionStore store) {
    final from = <String, int>{};
    for (final a in store.all) {
      from[a.source] = (from[a.source] ?? 0) + 1;
    }
    final most = from.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    if (most.isEmpty) return const [];
    final names = from.keys.toList()..sort();
    return [
      const SectionHead('How they found us'),
      Text(
        '${most.first.key == 'Friend' ? 'A friend told them' : most.first.key}, for ${most.first.value} of ${store.all.length}.',
        style: T.body.tint(context.hues.inkSoft),
      ),
      const SizedBox(height: 12),
      SplitBar(
        parts: [for (final e in most) (e.key, e.value, context.hues.tone(names.indexOf(e.key)))],
      ),
    ];
  }
}

/// Explains the holes in the flower beds below.
class _Legend extends StatelessWidget {
  @override
  Widget build(BuildContext context) =>
      Text('Each hole is a free seat', style: T.small.tint(context.hues.inkSoft));
}

/// The hour and the day of an interview, at the start of its row.
class _TimeBlock extends StatelessWidget {
  const _TimeBlock(this.at, this.now);
  final DateTime at;
  final DateTime now;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 62,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(Fmt.timeShort(at), style: T.figure.tint(context.hues.ink)),
        const SizedBox(height: 3),
        Text(
          sameDay(at, now) ? 'Today' : Fmt.weekdayShort(at),
          style: T.tiny.tint(context.hues.inkSoft),
        ),
      ],
    ),
  );
}
