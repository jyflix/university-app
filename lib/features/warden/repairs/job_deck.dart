import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';

import '../../../core/core.dart';
import 'job_card.dart';

/// New job cards on top of each other. Pull the top one up to somebody in the
/// scene, or use the buttons below it.
class JobDeck extends StatefulWidget {
  const JobDeck({
    super.key,
    required this.jobs,
    required this.crew,
    required this.over,
    required this.onOver,
    required this.handOf,
    required this.nailOf,
    required this.onGive,
  });
  final List<Job> jobs;
  final List<Person> crew;

  /// The index in [crew] of whoever stands at this point of the screen, or
  /// null.
  final int? Function(Offset at) over;

  /// Called when the card comes to somebody else, or with null when it is over
  /// nobody.
  final ValueChanged<int?> onOver;

  /// Where on the screen a person of the crew takes the card, and where it
  /// hangs afterwards.
  final Offset Function(int who) handOf;
  final Offset Function(int who) nailOf;
  final void Function(Job job, Person to, bool urgent) onGive;

  @override
  State<JobDeck> createState() => _JobDeckState();
}

class _JobDeckState extends State<JobDeck> with TickerProviderStateMixin {
  late final _back = AnimationController.unbounded(vsync: this);
  late final _go = AnimationController(vsync: this, duration: const Duration(milliseconds: 460));
  late final _turn = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
  late final Ticker _hand = createTicker(_draw);
  late final _moves = Listenable.merge([_back, _go, _turn, _pull, _drawn, _small]);
  final _rest = GlobalKey();

  /// Where the finger has taken the card, counted from where it lay.
  final _pull = ValueNotifier(Offset.zero);

  /// How far the card has moved from the finger towards the hand that is held
  /// out for it, so that it covers nobody's face, and the scale it is drawn at.
  final _drawn = ValueNotifier(Offset.zero);
  final _small = ValueNotifier<double>(1);
  Offset _from = Offset.zero;
  Offset _goal = Offset.zero;
  Duration _last = Duration.zero;
  bool _held = false;
  int _first = 0;
  int? _over;
  final _urgent = <String, bool>{};

  static const _tiny = .34;

  @override
  void initState() {
    super.initState();
    _back.addListener(() => _pull.value = _from * _back.value);
  }

  @override
  void dispose() {
    _hand.dispose();
    for (final c in [_back, _go, _turn]) {
      c.dispose();
    }
    for (final v in [_pull, _drawn, _small]) {
      v.dispose();
    }
    super.dispose();
  }

  Job get _job => widget.jobs[_first % widget.jobs.length];
  bool _isUrgent(Job j) => _urgent[j.id] ?? j.urgent;
  bool get _busy => _go.isAnimating || _turn.isAnimating;

  /// The middle of the card while it lies on the deck, on the screen.
  Offset get _middle {
    final box = _rest.currentContext!.findRenderObject()! as RenderBox;
    return box.localToGlobal(box.size.center(Offset.zero));
  }

  Size get _size => (_rest.currentContext!.findRenderObject()! as RenderBox).size;

  void _start(Offset _) {
    if (_busy) return;
    _back.stop();
    Buzz.tick(context);
    setState(() => _held = true);
    _last = Duration.zero;
    if (!context.calm && !_hand.isActive) _hand.start();
  }

  void _move(DragUpdateDetails d) {
    if (!_held) return;
    _pull.value += d.delta;
    final who = widget.over(d.globalPosition);
    if (who != _over) {
      _over = who;
      if (who != null) Buzz.tick(context);
      widget.onOver(who);
    }
    if (context.calm) _draw(null);
  }

  /// One frame of a pull. The card follows the finger exactly, and drifts from
  /// there to the hand of whoever is under it. Without [now] it is there at
  /// once.
  void _draw(Duration? now) {
    final k = now == null
        ? 1.0
        : 1 - math.exp(-math.min(.05, (now - _last).inMicroseconds / 1e6) * 15);
    if (now != null) _last = now;
    final who = _over;
    final to = who == null || !_held
        ? Offset.zero
        : (widget.handOf(who) +
                  Offset(_size.width * .12, _size.height * .5) * _tiny -
                  _middle -
                  _pull.value) *
              .86;
    final small = who == null ? 1 - (_pull.value.distance / 240).clamp(0.0, 1.0) * .42 : _tiny;
    _drawn.value += (to - _drawn.value) * k;
    _small.value += (small - _small.value) * k;
  }

  void _end(Offset speed) {
    if (!_held) return;
    _hand.stop();
    setState(() => _held = false);
    _pull.value += _drawn.value;
    _drawn.value = Offset.zero;
    final who = _over;
    if (who != null) {
      unawaited(_give(who));
    } else if (_pull.value.distance < 6 && speed.distance < 50) {
      _pull.value = Offset.zero;
      _small.value = 1;
      context.openLink(AppLink(LinkKind.job, _job.id));
    } else {
      _from = _pull.value;
      if (context.calm || _from == Offset.zero) {
        _pull.value = Offset.zero;
        _small.value = 1;
      } else {
        final along = (speed.dx * _from.dx + speed.dy * _from.dy) / _from.distanceSquared;
        unawaited(
          _back.animateWith(
            SpringSimulation(
              const SpringDescription(mass: 1, stiffness: 210, damping: 20),
              1,
              0,
              along.clamp(-9, 9),
            ),
          ),
        );
        _small.value = 1;
      }
    }
  }

  /// Moves the card to the nail of person [who] and reports it as given.
  Future<void> _give(int who) async {
    if (_busy) return;
    final job = _job, to = widget.crew[who];
    widget.onOver(who);
    if (!context.calm) {
      _goal = widget.nailOf(who) - _middle;
      // With the button the card starts on the deck: the way is longer, and
      // the arm has to come up first.
      _go.duration = Duration(milliseconds: _pull.value == Offset.zero ? 620 : 420);
      await _go.forward(from: 0).orCancel.catchError((_) {});
      if (!mounted) return;
    }
    Buzz.thud(context);
    _over = null;
    widget.onOver(null);
    // After the last card the deck goes away. The card must not lie on it again.
    if (widget.jobs.length > 1) {
      _go.value = 0;
      _pull.value = Offset.zero;
      _small.value = 1;
    }
    widget.onGive(job, to, _isUrgent(job));
  }

  /// Puts the top card at the back of the deck.
  Future<void> _next() async {
    if (_busy || _held) return;
    Buzz.tick(context);
    if (!context.calm) {
      await _turn.forward(from: 0).orCancel.catchError((_) {});
      if (!mounted) return;
    }
    setState(() => _first = (_first + 1) % widget.jobs.length);
    _turn.value = 0;
  }

  /// How far the cards below have come up, 0 to 1.
  double get _rise {
    if (_turn.value > 0) return Moves.ease.transform(_turn.value);
    if (_go.value > 0) return 1;
    return Curves.easeOut.transform((_pull.value.distance / 200).clamp(0.0, 1.0));
  }

  @override
  Widget build(BuildContext context) {
    final all = widget.jobs, n = all.length;
    final job = _job;
    final large = MediaQuery.textScalerOf(context).scale(10) > 11.5;
    final tall = JobCard.formatOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          key: _rest,
          height: tall,
          child: AnimatedBuilder(
            animation: _moves,
            child: EagerDrag(
              onStart: _start,
              onMove: _move,
              onEnd: _end,
              child: Semantics(
                button: true,
                label: 'Job card',
                onTap: () => context.openLink(AppLink(LinkKind.job, job.id)),
                child: JobCard(
                  job,
                  key: ValueKey(job.id),
                  urgent: _isUrgent(job),
                  lift: _held ? 2 : 1,
                  tall: tall,
                ),
              ),
            ),
            builder: (_, top) {
              // While the top card is put away, it is also drawn below the
              // others, where it comes back.
              final below = math.min(3, _turn.value > 0 ? n : n - 1);
              return Stack(
                clipBehavior: Clip.none,
                fit: StackFit.expand,
                children: [
                  for (var i = below; i > 0; i--)
                    _under(
                      all[(_first + i) % n],
                      i - _rise,
                      tall,
                      fade: i == 3 || (i == n && _turn.value > 0),
                    ),
                  if (_turn.value > 0) _away(top!) else _pulled(top!),
                ],
              );
            },
          ),
        ),
        AnimatedContainer(
          duration: context.motion(Moves.brisk),
          curve: Moves.ease,
          height: 14.0 + math.min(n - 1, 2) * 7,
        ),
        Row(
          children: [
            ChoicePill(
              'Urgent',
              icon: Icons.priority_high_rounded,
              on: _isUrgent(job),
              onTap: () {
                Buzz.tap(context);
                setState(() => _urgent[job.id] = !_isUrgent(job));
              },
            ),
            const Spacer(),
            Swap(
              alignment: Alignment.centerRight,
              child: SizedBox(
                key: ValueKey(n > 1),
                height: 44,
                child: n < 2
                    ? null
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${_first % n + 1} of $n',
                            style: T.figureSmall.tint(context.hues.inkSoft),
                          ),
                          const SizedBox(width: 10),
                          RoundButton(
                            Icons.arrow_forward_rounded,
                            label: 'Next card',
                            onTap: _next,
                          ),
                        ],
                      ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // Large letters need a line for each name.
        Flex(
          direction: large ? Axis.vertical : Axis.horizontal,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (i, p) in widget.crew.indexed) ...[
              if (i > 0) const SizedBox(width: 10, height: 10),
              Flexible(
                flex: large ? 0 : 1,
                child: SizedBox(
                  width: double.infinity,
                  child: CampusButton(
                    'Give to ${p.first}',
                    tone: i == 0 ? Tone.bloom : Tone.quiet,
                    onTap: () => _give(i),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  /// A card [depth] cards below the top one.
  Widget _under(Job j, double depth, double tall, {required bool fade}) => Opacity(
    opacity: fade ? _rise : 1,
    child: Transform.translate(
      offset: Offset(0, depth * 7),
      child: Transform.rotate(
        angle: math.sin(depth * math.pi / 2) * .011,
        child: ExcludeSemantics(
          child: IgnorePointer(
            child: JobCard(j, urgent: _isUrgent(j), lift: .5, tall: tall),
          ),
        ),
      ),
    ),
  );

  /// The top card slides off over the edge of the screen.
  Widget _away(Widget card) {
    final t = Curves.easeInCubic.transform((_turn.value / .8).clamp(0, 1));
    return Transform.translate(
      offset: Offset(-(MediaQuery.sizeOf(context).width + 30) * t, 0),
      child: Transform.rotate(angle: -.1 * t, child: card),
    );
  }

  Widget _pulled(Widget card) {
    final t = Curves.easeInOutCubic.transform(_go.value);
    final at = Offset.lerp(_pull.value + _drawn.value, _goal, t)!;
    // On its way back to the deck the card grows to its full size.
    final size = _back.isAnimating ? 1 - (at.distance / 240).clamp(0.0, 1.0) * .42 : _small.value;
    return Opacity(
      opacity: 1 - Curves.easeIn.transform(((_go.value - .82) / .18).clamp(0, 1)),
      child: Transform.translate(
        offset: at,
        child: Transform.rotate(
          angle: (at.dx * .0006).clamp(-.1, .1) * (1 - t),
          child: Transform.scale(scale: size + (.1 - size) * t, child: card),
        ),
      ),
    );
  }
}
