import 'dart:math' as math;

import '../../../core/core.dart';
import '../hall/chalk.dart';
import '../hall/hall.dart';
import '../hall/hall_motion.dart';
import '../hall/hall_palette.dart';
import 'student_page.dart';

/// Remembers who had a turn, per section, so nobody is picked twice before
/// everyone was picked once. Kept while the app runs.
class Turns {
  Turns._();
  static final _had = <String, Set<String>>{};
  static Set<String> of(String section) => _had.putIfAbsent(section, () => {});
}

/// Picks somebody from a section at random. The lights go down, and a spotlight
/// hops from face to face, slows, and stays on one.
class PickPage extends StatefulWidget {
  const PickPage(this.section, {super.key, this.seed});
  final String section;

  /// Fixes the choice in tests.
  final int? seed;

  @override
  State<PickPage> createState() => _PickPageState();
}

class _PickPageState extends State<PickPage> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 3600))
    ..addListener(_travel);
  late final _dice = math.Random(widget.seed);
  final _spot = ValueNotifier<HallSpot?>(null);
  late final List<Person> _people = context.campus.people.section(widget.section);
  late final Set<String> _had = Turns.of(widget.section);
  List<int> _path = const [];
  int _hop = -1;
  int? _picked;
  int _round = 0;

  @override
  void dispose() {
    _c.dispose();
    _spot.dispose();
    super.dispose();
  }

  /// People marked away in the class that is on now stay out of it.
  Set<String> _away() {
    final c = context.campus;
    final s = c.timetable.teacherNowOrNext(context.me.id, c.clock.now);
    if (s == null || s.slot.section != widget.section || s.start.isAfter(c.clock.now)) {
      return const {};
    }
    return {
      for (final e in c.attendance.registerFor(s).marks.entries)
        if (e.value == Mark.absent || e.value == Mark.excused) e.key,
    };
  }

  void _pick() {
    final away = _away();
    List<int> waiting() => [
      for (final (i, p) in _people.indexed)
        if (!_had.contains(p.id) && !away.contains(p.id)) i,
    ];
    var from = waiting();
    if (from.isEmpty) {
      _had.clear();
      from = waiting();
    }
    if (from.isEmpty) return;
    final winner = from[_dice.nextInt(from.length)];
    final path = <int>[_picked ?? _dice.nextInt(_people.length)];
    while (path.length < 17) {
      final next = _dice.nextInt(_people.length);
      if (next != path.last && next != winner) path.add(next);
    }
    path.add(winner);
    Buzz.tap(context);
    setState(() {
      _path = path;
      _hop = -1;
      _picked = null;
      _round++;
    });
    context.calm ? _c.value = 1 : _c.forward(from: 0);
    if (context.calm) _travel();
  }

  void _travel() {
    if (_path.isEmpty) return;
    final hops = _path.length - 1;
    // Quick at first, then slower and slower.
    final along = (1 - math.pow(1 - _c.value, 2.3).toDouble()) * hops;
    final k = math.min(along.floor(), hops - 1);
    final t = _c.value == 1 ? 1.0 : Curves.easeInOutCubic.transform(along - k);
    _spot.value = (
      from: _path[k],
      to: _path[k + 1],
      t: t,
      tight: Curves.easeIn.transform(_c.value),
    );
    if (k != _hop) {
      _hop = k;
      Buzz.tick(context);
    }
    if (_c.value == 1 && _picked == null) {
      Buzz.thud(context);
      setState(() {
        _picked = _path.last;
        _had.add(_people[_picked!].id);
      });
    }
  }

  void _startOver() {
    Buzz.tap(context);
    _spot.value = null;
    setState(() {
      _had.clear();
      _picked = null;
      _path = const [];
      _round++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final top = MediaQuery.paddingOf(context).top;
    final look = HallPalette.of(context);
    final who = _picked == null ? null : _people[_picked!];
    final spinning = _path.isNotEmpty && who == null;
    return Scaffold(
      backgroundColor: context.hues.ground,
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: Hall(
                    people: _people,
                    seat: (i) => Seat(stands: i == _picked),
                    boardBottom: Hall.boardBottomFor(context),
                    hour: context.campus.clock.hour,
                    rows: math.max(4, (_people.length / (width / 54)).ceil()),
                    named: true,
                    low: _path.isNotEmpty,
                    spot: _spot,
                    dots: {
                      for (final (i, p) in _people.indexed)
                        if (_had.contains(p.id)) i,
                    },
                    tag: (i) => _people[i].name,
                    onTap: spinning ? null : (_) {},
                    label: who == null
                        ? 'The hall, ${_people.length} people'
                        : '${who.name} is in the spotlight',
                  ),
                ),
                Positioned(
                  left: Gap.page,
                  top: top + 66,
                  width: width * Hall.boardWide - Gap.page - 10,
                  child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.15,
                    child: ChalkBoard(
                      id: (_round, spinning),
                      board: look.board,
                      quick: true,
                      child: Semantics(
                        liveRegion: true,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ChalkText(widget.section, size: 16.5),
                            const SizedBox(height: 2),
                            ChalkText(
                              who?.name ?? (spinning ? 'And it is' : 'Who goes next?'),
                              size: 33,
                              weight: 700,
                              width: 102,
                              shrink: true,
                              color: who == null ? HallPalette.chalk : HallPalette.yellowChalk,
                            ),
                            const SizedBox(height: 4),
                            ChalkText(
                              who != null
                                  ? 'Roll ${who.roll}. Over to you.'
                                  : (spinning ? 'Nobody look down' : 'Everyone gets one turn'),
                              shrink: true,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 14,
                  top: top + 8,
                  child: RoundButton(
                    Icons.arrow_back_rounded,
                    label: 'Back',
                    onTap: () => Navigator.maybePop(context),
                    fill: HallPalette.chalk.withValues(alpha: .16),
                    ink: HallPalette.chalk,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              Gap.page,
              12,
              Gap.page,
              math.max(14, MediaQuery.paddingOf(context).bottom),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _had.isEmpty
                      ? 'Nobody has had a turn yet.'
                      : '${_had.length} of ${_people.length} had their turn. A dot on the desk marks them.',
                  style: T.small.size(14).tint(context.hues.inkSoft),
                ),
                const SizedBox(height: 10),
                CampusButton(
                  who == null ? 'Pick someone' : 'Pick someone else',
                  icon: Icons.highlight_rounded,
                  onTap: spinning ? null : _pick,
                ),
                const SizedBox(height: 4),
                // Keeps its height, so the hall does not jump when a name is out.
                Visibility.maintain(
                  visible: who != null,
                  child: Row(
                    children: [
                      Expanded(
                        child: CampusButton(
                          who == null ? 'Their page' : '${who.first}’s page',
                          small: true,
                          tone: Tone.ghost,
                          onTap: () => context.push(StudentPage(who!.id)),
                        ),
                      ),
                      Expanded(
                        child: CampusButton(
                          'Start over',
                          small: true,
                          tone: Tone.ghost,
                          onTap: _startOver,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
