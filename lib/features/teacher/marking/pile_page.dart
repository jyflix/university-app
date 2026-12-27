import 'dart:math' as math;

import 'package:flutter/physics.dart';

import '../../../core/core.dart';
import 'score_dial.dart';
import 'sheet.dart';
import 'spread.dart';

/// Marking as it is on a desk: a pile of sheets, a red pen, and a toss to the
/// side when one is done. Throw a sheet left to leave it for later.
class PilePage extends StatefulWidget {
  const PilePage(this.assignmentId, {super.key, this.only});
  final String assignmentId;

  /// Marks a single student's sheet, also when it has a mark already.
  final String? only;

  @override
  State<PilePage> createState() => _PilePageState();
}

class _PilePageState extends State<PilePage> with TickerProviderStateMixin {
  /// Brings a sheet back that was not thrown far enough: 1 where the finger let
  /// go, 0 on the pile.
  late final AnimationController _back = AnimationController.unbounded(vsync: this)
    ..addListener(() => _at.value = _let * _back.value);
  late final _pen = AnimationController(vsync: this, duration: const Duration(milliseconds: 430));
  late final _fly = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));

  late final WorkStore _work = context.campus.work;
  late final Assignment _a = _work.byId(widget.assignmentId);
  late final List<Submission> _queue = widget.only == null
      ? (_work.unmarked(_a.id)..sort((a, b) => a.at.compareTo(b.at)))
      : [?_work.submission(_a.id, widget.only!)];
  final List<Submission> _done = [];

  /// Where the top sheet is, away from its place on the pile.
  final _at = ValueNotifier(Offset.zero);
  Offset _let = Offset.zero;
  Offset _toss = Offset.zero;
  bool _busy = false;
  int? _score;
  final Set<String> _said = {};
  String _own = '';

  static const _ready = [
    'Clean work',
    'Show your steps',
    'Check the edge cases',
    'Say why it works',
    'Come and see me',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.only != null && _queue.isNotEmpty) {
      _score = _queue.first.score;
      _own = _queue.first.feedback ?? '';
    }
    _fly.addListener(
      () => _at.value = Offset.lerp(_let, _toss, Curves.easeOut.transform(_fly.value))!,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sort();
  }

  /// Brings the pile up to date, because students take sheets back and hand in
  /// new ones while the teacher marks. If the top sheet was taken back, it does
  /// not just vanish: it is pulled off the pile.
  void _sort() {
    if (_busy) return;
    final top = _queue.firstOrNull;
    bool isGone(Submission s) => _work.submission(_a.id, s.studentId) != s;
    _queue.removeWhere((s) => s != top && isGone(s));
    if (widget.only == null) {
      _queue.addAll([
        for (final s in _work.unmarked(_a.id))
          if (!_queue.contains(s)) s,
      ]);
    }
    if (top == null || !isGone(top)) return;
    _busy = true;
    afterFrame(this, _pulled);
  }

  Future<void> _pulled() async {
    _back.stop();
    Buzz.tap(context);
    say(
      context,
      '${context.campus.people.byId(_queue.first.studentId).first} took the sheet back',
      icon: Icons.undo_rounded,
    );
    await _throwTo(Offset(_at.value.dx, -MediaQuery.sizeOf(context).height), Offset.zero);
    if (mounted) _next(() => _queue.removeAt(0));
  }

  /// Clears the score and the remarks, for the next sheet.
  void _wipe() {
    _score = null;
    _own = '';
    _said.clear();
  }

  @override
  void dispose() {
    _back.dispose();
    _pen.dispose();
    _fly.dispose();
    _at.dispose();
    super.dispose();
  }

  String get _feedback {
    final parts = [..._ready.where(_said.contains), if (_own.trim().isNotEmpty) _own.trim()];
    if (parts.isEmpty) return '';
    final text = parts.join('. ');
    return RegExp(r'[.!?]$').hasMatch(text) ? text : '$text.';
  }

  void _grab() {
    if (_busy) return;
    _back.stop();
  }

  void _drag(Offset d) {
    if (!_busy) _at.value += d;
  }

  void _release(Offset v) {
    if (_busy) return;
    final at = _at.value;
    final far = at.dx + v.dx * .12;
    if (far > 130 && _score != null) {
      _finish(v);
    } else if (far < -130 && _queue.length > 1) {
      _later(v);
    } else {
      _let = at;
      if (at == Offset.zero || context.calm) {
        _at.value = Offset.zero;
        return;
      }
      // The spring takes over with the speed the finger had.
      final speed = (v.dx * at.dx + v.dy * at.dy) / at.distanceSquared;
      _back.animateWith(
        SpringSimulation(
          const SpringDescription(mass: 1, stiffness: 210, damping: 21),
          1,
          0,
          speed.clamp(-20, 20),
        ),
      );
      if (far > 130) say(context, 'Set a score first, then throw it', icon: Icons.edit_rounded);
    }
  }

  Future<void> _throwTo(Offset by, Offset v) async {
    _let = _at.value;
    _toss = by + Offset(0, _let.dy + v.dy * .12 + 40);
    if (context.calm) return;
    await _fly.forward(from: 0).orCancel.catchError((_) {});
  }

  Future<void> _finish(Offset v) async {
    if (_busy || _score == null) return;
    setState(() => _busy = true);
    final sub = _queue.first, score = _score!, words = _feedback;
    // The mark is saved even when the page was left while the sheet flew off.
    await _off(v);
    _work.grade(_a.id, sub.studentId, score: score, feedback: words.isEmpty ? null : words);
    if (!mounted) return;
    if (widget.only != null) {
      say(
        context,
        '${context.campus.people.byId(sub.studentId).first} has the mark now',
        icon: Icons.edit_rounded,
      );
      if (ModalRoute.isCurrentOf(context) ?? false) Navigator.of(context).pop();
      return;
    }
    _next(() {
      // A sheet that was taken back while it flew off has no mark.
      if (_queue.removeAt(0) case final s when s.marked) _done.add(s);
    });
    if (_queue.isNotEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) PetalBurst.fire(context, RoleLook.of(Role.teacher).flower);
    });
  }

  /// Draws the ring round the mark and sends the sheet off to the right.
  Future<void> _off(Offset v) async {
    final width = MediaQuery.sizeOf(context).width;
    Buzz.thud(context);
    if (!context.calm) {
      final ring = _pen.forward(from: 0).orCancel.catchError((_) {});
      // On a thrown sheet the ring is drawn while it flies.
      if (v == Offset.zero) {
        await ring;
        await Future<void>.delayed(const Duration(milliseconds: 90));
      }
      if (!mounted) return;
    }
    await _throwTo(Offset(width * 1.45, 0), v);
  }

  Future<void> _later(Offset v) async {
    setState(() => _busy = true);
    Buzz.tap(context);
    await _throwTo(Offset(-MediaQuery.sizeOf(context).width * 1.35, 0), v);
    if (mounted) _next(() => _queue.add(_queue.removeAt(0)));
  }

  void _next(VoidCallback change) {
    _pen.value = 0;
    _fly.value = 0;
    // Last, because the toss begins where the finger let go.
    _at.value = Offset.zero;
    setState(() {
      change();
      _busy = false;
      _wipe();
      _sort();
    });
  }

  Future<void> _writeOwn() async {
    final text = await showCampusSheet<String>(
      context,
      title: 'In red pen',
      lead:
          '${context.campus.people.byId(_queue.first.studentId).first} reads this next to the mark.',
      builder: (_) => _OwnWords(_own),
    );
    if (text != null && mounted) setState(() => _own = text.trim());
  }

  @override
  Widget build(BuildContext context) {
    context.watch<WorkStore>();
    if (_queue.isEmpty) return _Finished(_a, _done);
    return CampusPage(
      title: _a.title,
      actions: [if (widget.only == null) _Left(_queue.length)],
      footer: _controls(context),
      slivers: [
        SliverLayoutBuilder(
          builder: (context, box) => SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(Gap.page, 6, Gap.page, 0),
              // The sheet takes whatever the pen and the ruler leave free.
              child: SizedBox(
                height: math.max(250, box.viewportMainAxisExtent - box.precedingScrollExtent - 34),
                child: AnimatedBuilder(
                  animation: Listenable.merge([_at, _pen]),
                  builder: (context, _) => _pile(context),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _pile(BuildContext context) {
    final people = context.campus.people;
    final width = MediaQuery.sizeOf(context).width;
    final at = _at.value;
    // The others move up as it leaves, to a side or, pulled away, to the top.
    final gone = math
        .max(at.dx.abs() / (width * .7), _busy ? -at.dy / width : 0)
        .clamp(0.0, 1.0)
        .toDouble();
    final turn = (at.dx / width * .34).clamp(-.5, .5);
    Widget sheet(int i, {bool top = false}) {
      final s = _queue[i];
      return WorkSheet(
        key: ValueKey(s.studentId),
        assignment: _a,
        submission: s,
        person: people.byId(s.studentId),
        score: top ? _score : null,
        feedback: top ? _feedback : '',
        ring: top ? _pen.value : 0,
        lift: top ? 1 + gone : .5,
      );
    }

    final under = math.min(3, _queue.length - 1);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (var i = under; i >= 1; i--)
          Positioned.fill(
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: Transform.translate(
                  offset: Offset(0, 5.0 * (i - gone)),
                  child: Transform.rotate(
                    angle: (i.isOdd ? .021 : -.016) * (i == 1 ? 1 - gone : 1),
                    child: Transform.scale(
                      scale: 1 - .012 * (i - gone),
                      child: i == 1
                          ? sheet(i)
                          : const Slip(paper: Paper.white, lift: .5, child: SizedBox.expand()),
                    ),
                  ),
                ),
              ),
            ),
          ),
        Positioned.fill(
          child: GestureDetector(
            onPanStart: (_) => _grab(),
            onPanUpdate: (d) => _drag(d.delta),
            onPanEnd: (d) => _release(d.velocity.pixelsPerSecond),
            onPanCancel: () => _release(Offset.zero),
            child: Transform.translate(
              offset: at,
              child: Transform.rotate(angle: turn, child: sheet(0, top: true)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _controls(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ScoreDial(
        key: ValueKey(_queue.first.studentId),
        value: _score,
        max: _a.points,
        onChanged: (v) => setState(() => _score = v),
      ),
      const SizedBox(height: 10),
      SizedBox(
        height: 46 + 10 * (MediaQuery.textScalerOf(context).scale(1) - 1),
        child: ListView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          children: [
            ChoicePill(
              _own.isEmpty ? 'Write' : 'Rewrite',
              icon: Icons.edit_rounded,
              on: _own.isNotEmpty,
              onTap: _writeOwn,
            ),
            for (final r in _ready)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: ChoicePill(
                  r,
                  on: _said.contains(r),
                  onTap: () => setState(() => _said.contains(r) ? _said.remove(r) : _said.add(r)),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          if (_queue.length > 1) ...[
            CampusButton(
              'Later',
              tone: Tone.quiet,
              wide: false,
              onTap: _busy ? null : () => _later(Offset.zero),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: CampusButton(
              _score == null ? 'Set a score' : 'Give $_score of ${_a.points}',
              icon: Icons.edit_rounded,
              onTap: _score == null || _busy ? null : () => _finish(Offset.zero),
            ),
          ),
        ],
      ),
    ],
  );
}

/// A remark that is not among the ready ones.
class _OwnWords extends StatefulWidget {
  const _OwnWords(this.start);
  final String start;

  @override
  State<_OwnWords> createState() => _OwnWordsState();
}

class _OwnWordsState extends State<_OwnWords> {
  late final _text = TextEditingController(text: widget.start);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      CampusField(
        label: 'Feedback',
        controller: _text,
        hint: 'What was good, and what comes next',
        lines: 3,
        maxLength: 140,
        autofocus: true,
      ),
      const SizedBox(height: 14),
      CampusButton('Write it on the sheet', onTap: () => Navigator.pop(context, _text.text)),
    ],
  );
}

/// Sheets still on the pile.
class _Left extends StatelessWidget {
  const _Left(this.count);
  final int count;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$count left',
    child: ExcludeSemantics(
      child: Container(
        height: 44,
        // Ends where the sheet below ends.
        padding: const EdgeInsets.only(right: Gap.page - 14),
        child: Center(
          child: Row(
            children: [
              RollingNumber(
                count,
                style: T.figure.size(23).tint(context.hues.ink),
                duration: const Duration(milliseconds: 420),
              ),
              Text(' left', style: T.label.tint(context.hues.inkSoft)),
            ],
          ),
        ),
      ),
    ),
  );
}

/// What the page shows when no sheet is left: how the class did.
class _Finished extends StatelessWidget {
  const _Finished(this.a, this.done);
  final Assignment a;
  final List<Submission> done;

  @override
  Widget build(BuildContext context) {
    final work = context.campus.work;
    final marked = [
      for (final s in work.submissions(a.id))
        if (s.marked) s,
    ];
    return CampusPage(
      title: done.isEmpty ? 'Nothing to mark' : 'The pile is gone',
      lead: done.isEmpty
          ? '${a.title} has no unmarked sheets.'
          : '${Fmt.plural(done.length, 'sheet')} marked. Everyone can see theirs now.',
      footer: CampusButton(
        'Done',
        icon: Icons.check_rounded,
        onTap: () => Navigator.maybePop(context),
      ),
      children: [
        const SizedBox(height: 10),
        if (marked.isNotEmpty) Spread(a, marked),
        if (done.any((s) => s.studentId == Cast.student)) ...[
          const SizedBox(height: 22),
          Handoff(to: Role.student, doing: 'to read the mark', link: AppLink(LinkKind.work, a.id)),
        ],
      ],
    );
  }
}
