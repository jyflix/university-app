import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';

import '../../../core/core.dart';
import 'cat.dart';
import 'counter_painter.dart';
import 'date_stamp.dart';
import 'desk_job.dart';
import 'desk_motion.dart';
import 'desk_plan.dart';
import 'desk_spots.dart';
import 'hall_case.dart';
import 'hall_life.dart';
import 'hall_painter.dart';
import 'props_painter.dart';

/// The issue desk of Peepal Library, seen from the librarian's chair. To the
/// right, books go out: the date stamp is taken from its pad and brought down
/// on the slip. To the left they come back: the book is pushed through the
/// slit under the cat, and slides into its own gap on the shelf.
class IssueDesk extends StatefulWidget {
  const IssueDesk({
    super.key,
    required this.height,
    required this.clear,
    required this.queue,
    required this.onLend,
    required this.onBack,
    this.onDone,
    this.onGap,
    this.onBell,
    this.kept = const [],
  });

  /// Height of the scene, and where the headline ends in it.
  final double height;
  final double clear;

  /// Who stands at the desk, and why. The first one is being served.
  final List<DeskJob> queue;

  /// Called when the stamp has landed. The page writes the loan down.
  final ValueChanged<LendJob> onLend;

  /// Called when the book is in the box. The page ends the loan.
  final ValueChanged<BackJob> onBack;

  /// Called when the reader has gone and the desk is clear again.
  final ValueChanged<DeskJob>? onDone;

  /// Called with the loan behind a gap or card on the shelf that was touched.
  final ValueChanged<Loan>? onGap;

  /// Called when the bell is rung, to bring the next reader up.
  final VoidCallback? onBell;

  /// Books kept for other people. They stand on the counter.
  final List<Book> kept;

  @override
  State<IssueDesk> createState() => IssueDeskState();
}

/// Public, so that a button on the page can do the job with [act].
class IssueDeskState extends State<IssueDesk> with TickerProviderStateMixin {
  final _motion = DeskMotion();
  late final AnimationController _x = AnimationController.unbounded(vsync: this)
    ..addListener(_stampMoved);
  late final AnimationController _y = AnimationController.unbounded(vsync: this)
    ..addListener(_stampMoved);
  late final AnimationController _lift = AnimationController.unbounded(vsync: this)
    ..addListener(() => _set(() => _motion.lift = _lift.value));
  late final AnimationController _push = AnimationController.unbounded(vsync: this)
    ..addListener(() => _set(() => _motion.push = math.max(0, _push.value)));
  final _glides = <AnimationController>[];
  DateStampArt? _art;
  DeskBook? _book;
  TextPainter? _words;

  /// The job being finished. The stores have it already, and the desk still
  /// plays the rest of the scene.
  DeskJob? _playing;
  bool _busy = false;

  /// Whoever is on the way out, what they carry, and which way they go.
  ({Person who, Book? book, bool right})? _leaving;

  /// The ids of the people who have walked up already.
  final _here = <String>{};
  double _awakeUntil = 0;
  double _travel = 0;

  /// What the hand holds: true the stamp, false the book, null nothing.
  bool? _holding;

  /// Whether the stamp and the push have been used since the app started. Until
  /// then the desk shows a hint.
  static bool _stamped = false, _pushed = false;

  static const _spring = SpringDescription(mass: 1, stiffness: 210, damping: 21);

  DeskJob? get _job => _playing ?? widget.queue.firstOrNull;

  DeskPlan get _plan =>
      DeskPlan(Size(MediaQuery.sizeOf(context).width, widget.height), widget.clear);

  void _set(VoidCallback f) {
    f();
    _motion.tell();
  }

  @override
  void initState() {
    super.initState();
    _here.addAll([for (final j in widget.queue) ?j.who?.id]);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final today = context.campus.clock.today;
    if (_art == null || !sameDay(_art!.from, today)) _art = DateStampArt(today);
    _load();
    if (!_busy && _holding == null) _park();
  }

  @override
  void didUpdateWidget(IssueDesk oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_playing != null) return;
    final was = oldWidget.queue.firstOrNull, now = widget.queue.firstOrNull;
    if (was?.who != null && !widget.queue.any((j) => j.who?.id == was!.who!.id)) {
      _walkOff(was!.who!, null, right: false);
    }
    if (was != now) _next(was?.book?.id != now?.book?.id);
    if (oldWidget.height != widget.height || oldWidget.clear != widget.clear) _park();
  }

  @override
  void dispose() {
    for (final c in [..._glides]) {
      _glides.remove(c);
      c.dispose();
    }
    _x.dispose();
    _y.dispose();
    _lift.dispose();
    _push.dispose();
    _motion.dispose();
    _art?.dispose();
    _book?.dispose();
    _words?.dispose();
    super.dispose();
  }

  void _load() {
    final book = _job?.book;
    if (_book?.book.id == book?.id) return;
    final old = _book;
    _book = book == null ? null : DeskBook(book);
    if (old != null) SchedulerBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  void _park() {
    _lift.value = 0;
    _x.value = _plan.pad.dx;
    _y.value = _plan.pad.dy;
  }

  void _next(bool newBook) {
    _load();
    _push.value = 0;
    if (_motion.days > 0) {
      final from = _motion.days;
      unawaited(_glide(520, (t) => _motion.days = from * (1 - Curves.easeInOut.transform(t))));
    }
    if (newBook && _book != null) {
      _motion.laid = 0;
      unawaited(_glide(560, (t) => _motion.laid = t));
    }
  }

  /// Calls [apply] with values from 0 to 1 over [ms] milliseconds. Ends early
  /// when the desk is taken off the screen, so check `mounted` afterwards.
  Future<void> _glide(int ms, ValueChanged<double> apply) async {
    if (context.calm) return _set(() => apply(1));
    final c = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: ms),
    );
    _glides.add(c);
    c.addListener(() => _set(() => apply(c.value)));
    await c.forward().orCancel.catchError((_) {}, test: (e) => e is TickerCanceled);
    if (_glides.remove(c)) c.dispose();
  }

  // The stamp. Its wheels turn on as it nears the slip, with a tick for every
  // day, and turn back when it returns with nothing done.

  void _stampMoved() {
    final before = _motion.days.floor();
    _motion.stamp = Offset(_x.value, _y.value);
    if (_job is LendJob && !_motion.inked && (_holding == true || !_busy)) {
      final plan = _plan;
      final way = 1 - (_motion.stamp - plan.slip).distance / (plan.pad - plan.slip).distance;
      _motion.days = LibraryStore.loanDays * (way * 1.18).clamp(0.0, 1.0);
      if (_holding == true && _motion.days.floor() != before) Buzz.tick(context);
    }
    _motion.tell();
  }

  /// Whether the stamp is over the slip, as far as the eye can tell.
  bool get _overSlip {
    final off = _motion.stamp - Offset(0, _motion.lift * .6) - _plan.slip;
    return off.dx.abs() < 64 && off.dy.abs() < 60;
  }

  /// Does what the hand would do: stamps the slip, or pushes the book through
  /// the slit. When the job is not ready, the stamp only hops.
  Future<void> act() async {
    final job = _job;
    if (_busy || job == null || !job.ready) return _shrug();
    _busy = true;
    if (job is BackJob) return _through(job);
    _holding = true;
    if (!context.calm) {
      final plan = _plan, from = plan.pad;
      unawaited(_lift.animateWith(SpringSimulation(_spring, _lift.value, 28, 0)));
      await _glide(780, (t) {
        final go = Curves.easeInOutCubic.transform(((t - .12) / .88).clamp(0, 1));
        _x.value = lerpDouble(from.dx, plan.slip.dx, go)!;
        _y.value = lerpDouble(from.dy, plan.slip.dy + 10, go)! - math.sin(go * math.pi) * 14;
      });
    }
    if (mounted) await _slam(job as LendJob);
  }

  /// Nothing to do yet: the stamp hops on its pad.
  void _shrug() {
    if (_busy || context.calm) return;
    Buzz.tick(context);
    _lift.animateWith(
      SpringSimulation(const SpringDescription(mass: 1, stiffness: 320, damping: 14), 0, 0, 190),
    );
  }

  Future<void> _slam(LendJob job) async {
    _busy = true;
    _stamped = true;
    final from = Offset(_x.value, _y.value), high = _lift.value, days = _motion.days;
    _lift.stop();
    final to = _plan.slip + const Offset(0, 17);
    await _glide(170, (t) {
      final hit = Curves.easeInQuad.transform(t);
      _x.value = lerpDouble(from.dx, to.dx, hit)!;
      _y.value = lerpDouble(from.dy, to.dy, hit)!;
      _lift.value = high * (1 - hit);
      _motion.days = lerpDouble(days, LibraryStore.loanDays.toDouble(), hit)!;
    });
    if (!mounted) return;
    Buzz.thud(context);
    _holding = null;
    _motion.inked = true;
    setState(() => _playing = job);
    widget.onLend(job);
    unawaited(_glide(300, (t) => _motion.jolt = t));
    await _glide(
      230,
      (t) => _motion.press =
          math.sin(math.min(t * 1.25, 1) * math.pi * .5) * (t < .8 ? 1 : (1 - t) * 5),
    );
    if (!mounted) return;
    _home(Offset.zero);
    await _glide(620, (_) {});
    if (!mounted) return;
    await _glide(860, (t) => _motion.handed = t);
    if (!mounted) return;
    Buzz.tick(context);
    _walkOff(job.who!, job.book, right: true);
    _finish(job);
  }

  /// Back to the pad on a spring, with whatever speed the hand gave it.
  void _home(Offset speed) {
    _holding = null;
    final to = _plan.pad;
    if (context.calm) return _park();
    _x.animateWith(SpringSimulation(_spring, _x.value, to.dx, speed.dx, snapToEnd: true));
    _y.animateWith(SpringSimulation(_spring, _y.value, to.dy, speed.dy, snapToEnd: true));
    _lift.animateWith(
      SpringSimulation(
        const SpringDescription(mass: 1, stiffness: 120, damping: 20),
        _lift.value,
        0,
        130,
        snapToEnd: true,
      ),
    );
  }

  // The book that comes back.

  Future<void> _through(BackJob job) async {
    _busy = true;
    _pushed = true;
    final from = _motion.push, far = _plan.book.dx - DeskPlan.slit + DeskBook.wide * .62;
    _push.stop();
    await _glide(
      from > 20 ? 260 : 720,
      (t) => _push.value = lerpDouble(from, far, Curves.easeInOutCubic.transform(t))!,
    );
    if (!mounted) return;
    Buzz.thud(context);
    _motion.shelved = 0;
    setState(() {
      _playing = job;
      _awakeUntil = Ambient.of(context).value + 3.4;
    });
    widget.onBack(job);
    _walkOff(job.who!, null, right: true);
    await _glide(420, (_) {});
    if (!mounted) return;
    await _glide(700, (t) => _motion.shelved = t);
    if (!mounted) return;
    Buzz.tap(context);
    _finish(job);
  }

  void _walkOff(Person who, Book? book, {required bool right}) {
    setState(() => _leaving = context.calm ? null : (who: who, book: book, right: right));
    _here.remove(who.id);
  }

  void _finish(DeskJob job) {
    _busy = false;
    setState(() => _playing = null);
    _motion
      ..handed = 0
      ..inked = false
      ..shelved = null;
    _next(true);
    widget.onDone?.call(job);
  }

  // Touches and drags on the picture.

  bool _onStamp(Offset at) {
    final r = Rect.fromLTWH(_motion.stamp.dx - 48, _motion.stamp.dy - _motion.lift - 100, 96, 112);
    return r.contains(_plan.unit(at));
  }

  bool _onBook(Offset at) =>
      _job is BackJob &&
      Rect.fromCenter(
        center: _plan.book - Offset(_motion.push, 0),
        width: 84,
        height: 84,
      ).contains(_plan.unit(at));

  void _grab(Offset at) {
    _travel = 0;
    _holding = _onStamp(at);
    if (_holding! && !(_job is LendJob && _job!.ready)) {
      _holding = null;
      _shrug();
      return;
    }
    Buzz.tick(context);
    if (_holding!) {
      _x.stop();
      _y.stop();
      context.calm
          ? _lift.value = 26
          : _lift.animateWith(SpringSimulation(_spring, _lift.value, 26, 60));
    } else {
      _push.stop();
    }
  }

  void _drag(DragUpdateDetails d) {
    if (_holding == null) return;
    final by = d.delta / _plan.u;
    _travel += d.delta.distance;
    if (_holding!) {
      _x.value = (_x.value + by.dx).clamp(20.0, _plan.w - 20);
      _y.value = (_y.value + by.dy).clamp(120.0, DeskPlan.tall + 10);
    } else {
      _push.value = math.max(-6, _push.value - by.dx);
    }
  }

  void _drop(Offset speed) {
    final held = _holding, job = _job;
    if (held == null || job == null) return;
    _holding = null;
    final v = speed / _plan.u;
    if (_travel < 8) {
      if (held) _lift.value = 0;
      unawaited(act());
    } else if (held && job is LendJob) {
      _overSlip ? unawaited(_slam(job)) : _home(v);
    } else if (job is BackJob) {
      if (_motion.push - v.dx * .14 > 42) {
        unawaited(_through(job));
      } else if (context.calm) {
        _push.value = 0;
      } else {
        _push.animateWith(SpringSimulation(_spring, _push.value, 0, -v.dx, snapToEnd: true));
      }
    }
  }

  void _tap(Offset at, HallCase shelf) {
    final p = _plan, spot = p.unit(at);
    if ((spot - p.bell).distance < math.max(24, 24 / p.u)) return _ring();
    if ((spot - p.cat - const Offset(0, -18)).distance < 34) {
      Buzz.tick(context);
      return setState(() => _awakeUntil = Ambient.of(context).value + 3.4);
    }
    if (widget.queue.length > 1 &&
        !_busy &&
        (spot.dx - p.stand(1).dx).abs() < 44 &&
        spot.dy < DeskPlan.counter) {
      return _ring();
    }
    if (shelf.gapAt(spot)?.loan case final loan?) {
      Buzz.tap(context);
      widget.onGap?.call(loan);
    }
  }

  void _ring() {
    Buzz.tap(context);
    unawaited(_glide(640, (t) => _motion.ring = 1 - t));
    if (!_busy) widget.onBell?.call();
  }

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    // The light changes every ten minutes.
    final light = LibraryLight(
      context.select<CampusClock, double>((c) => (c.hour * 6).floor() / 6),
      dark: context.hues.dark,
    );
    final plan = _plan, job = _job;
    final shelf = HallCase(library, plan);
    final time = Ambient.of(context);
    final people = context.campus.people;
    final reading = [for (final id in library.seats.values.take(3)) ?people.find(id)];
    final others = [
      for (final j in widget.queue)
        if (j.who != null && j.who!.id != job?.who?.id) j,
    ];
    final worst = shelf.slots
        .where((s) => s.late)
        .fold<Slot?>(null, (m, s) => m == null || s.days > m.days ? s : m);
    return ColoredBox(
      color: light.wallDeep,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: SizedBox(
          height: widget.height,
          child: Stack(
            fit: StackFit.expand,
            children: [
              RepaintBoundary(
                child: CustomPaint(painter: HallPainter(plan, shelf, light, reading)),
              ),
              RepaintBoundary(
                child: CustomPaint(
                  painter: HallLifePainter(
                    plan,
                    light,
                    time,
                    worst: worst,
                    words: _tagWords(worst),
                  ),
                ),
              ),
              if (others.firstOrNull?.who case final who?) _person(plan, who, 1, others.first),
              if (job?.who case final who? when _leaving?.who.id != who.id)
                _person(plan, who, 0, job!),
              if (_leaving case final l?)
                SceneFigure(
                  l.who.face,
                  key: ValueKey(l.who.id),
                  seed: stableHash(l.who.id),
                  at: plan.px(l.right ? plan.out : plan.stand(2)),
                  height: DeskPlan.reader * plan.u,
                  raise: l.book == null ? 0 : .46,
                  held: l.book == null ? null : (canvas) => paintCarried(canvas, l.book!),
                  leaves: true,
                  onArrive: () => setState(() => _leaving = null),
                ),
              RepaintBoundary(
                child: CustomPaint(painter: CounterPainter(plan, light, widget.kept)),
              ),
              RepaintBoundary(
                child: CustomPaint(
                  painter: CatPainter(
                    plan.px(plan.cat),
                    plan.u,
                    light,
                    time,
                    awakeUntil: _awakeUntil,
                  ),
                ),
              ),
              RepaintBoundary(
                child: CustomPaint(
                  painter: PropsPainter(
                    plan: plan,
                    light: light,
                    motion: _motion,
                    job: job,
                    book: _book,
                    stamp: _art!,
                    shelf: shelf,
                    time: time,
                    hint:
                        !context.calm &&
                        !_busy &&
                        job != null &&
                        job.ready &&
                        !(job is LendJob ? _stamped : _pushed),
                  ),
                ),
              ),
              GestureDetector(
                excludeFromSemantics: true,
                onTapUp: (d) => _tap(d.localPosition, shelf),
                child: EagerDrag(
                  catches: (at) => !_busy && (_onStamp(at) || _onBook(at)),
                  onStart: _grab,
                  onMove: _drag,
                  onEnd: _drop,
                  child: const SizedBox.expand(),
                ),
              ),
              DeskSpots(
                plan,
                shelf,
                job,
                onAct: act,
                onBell: widget.onBell == null ? null : _ring,
                onGap: widget.onGap,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _person(DeskPlan plan, Person who, int place, DeskJob job) {
    final fresh = !_here.contains(who.id);
    if (fresh) afterFrame(this, () => setState(() => _here.add(who.id)));
    return SceneFigure(
      who.face,
      key: ValueKey(who.id),
      seed: stableHash(who.id),
      at: plan.px(plan.stand(fresh && !context.calm ? 2 : place)),
      height: DeskPlan.reader * plan.u,
      raise: place > 0 && job is BackJob ? .4 : 0,
      held: place > 0 && job is BackJob ? (canvas) => paintCarried(canvas, job.book!) : null,
      label:
          '${who.name}, ${job is BackJob ? 'brings back' : 'is here for'} ${job.book?.title ?? 'a book'}',
    );
  }

  TextPainter? _tagWords(Slot? worst) {
    if (worst == null) return null;
    final text = '${Fmt.plural(worst.days, 'day')} late';
    if (_words?.text?.toPlainText() != text) {
      _words = TextPainter(
        text: TextSpan(text: text, style: T.figureSmall.size(13).weight(720).tint(Hues.slipInk)),
        textDirection: TextDirection.ltr,
      )..layout();
    }
    return _words;
  }
}
