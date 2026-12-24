import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/physics.dart';

import '../../../core/core.dart';
import 'job_card.dart';

/// New job cards on top of each other. Pull the top one up to somebody in the
/// scene, or use the buttons below it.
class JobDeck extends StatefulWidget {
  const JobDeck({super.key, required this.jobs, required this.crew, required this.over, required this.onOver, required this.handOf, required this.onGive});
  final List<Job> jobs;
  final List<Person> crew;

  /// Who stands at this point of the screen.
  final int? Function(Offset at) over;
  final ValueChanged<int?> onOver;

  /// Where on the screen that person takes the card.
  final Offset Function(int who) handOf;
  final void Function(Job job, Person to, bool urgent) onGive;

  @override
  State<JobDeck> createState() => _JobDeckState();
}

class _JobDeckState extends State<JobDeck> with TickerProviderStateMixin {
  late final _back = AnimationController.unbounded(vsync: this);
  late final _go = AnimationController(vsync: this, duration: const Duration(milliseconds: 380));
  final _card = GlobalKey();
  Offset _pull = Offset.zero;
  Offset _from = Offset.zero;
  Offset _goal = Offset.zero;
  bool _held = false;
  int _first = 0;
  int? _over;
  final _urgent = <String, bool>{};

  @override
  void initState() {
    super.initState();
    _back.addListener(() => setState(() => _pull = _from * _back.value));
  }

  @override
  void dispose() {
    _back.dispose();
    _go.dispose();
    super.dispose();
  }

  Job get _job => widget.jobs[_first % widget.jobs.length];
  bool _isUrgent(Job j) => _urgent[j.id] ?? j.urgent;

  void _start(Offset _) {
    if (_go.isAnimating) return;
    _back.stop();
    Buzz.tick(context);
    setState(() => _held = true);
  }

  Offset get _middle {
    final box = _card.currentContext!.findRenderObject()! as RenderBox;
    return box.localToGlobal(box.size.center(Offset.zero));
  }

  void _move(DragUpdateDetails d) {
    if (!_held) return;
    setState(() => _pull += d.delta);
    final who = widget.over(d.globalPosition);
    if (who != _over) {
      _over = who;
      if (who != null) Buzz.tick(context);
      widget.onOver(who);
    }
  }

  void _end(Offset speed) {
    if (!_held) return;
    _held = false;
    final who = _over;
    if (who != null) {
      unawaited(_give(who));
    } else if (_pull.distance < 6 && speed.distance < 50) {
      setState(() => _pull = Offset.zero);
      context.openLink(AppLink(LinkKind.job, _job.id));
    } else {
      _from = _pull;
      if (context.calm || _from == Offset.zero) {
        setState(() => _pull = Offset.zero);
      } else {
        final along = (speed.dx * _from.dx + speed.dy * _from.dy) / _from.distanceSquared;
        unawaited(_back.animateWith(SpringSimulation(const SpringDescription(mass: 1, stiffness: 210, damping: 20), 1, 0, along.clamp(-9, 9))));
      }
    }
  }

  /// The card shrinks into the hand that is held out for it.
  Future<void> _give(int who) async {
    if (_go.isAnimating) return;
    final job = _job, to = widget.crew[who];
    widget.onOver(who);
    if (!context.calm) {
      _goal = widget.handOf(who) - _middle + _pull;
      _from = _pull;
      await _go.forward(from: 0).orCancel.catchError((_) {});
      if (!mounted) return;
    }
    Buzz.thud(context);
    _go.value = 0;
    _pull = Offset.zero;
    _over = null;
    widget.onOver(null);
    widget.onGive(job, to, _isUrgent(job));
  }

  void _next() {
    Buzz.tick(context);
    setState(() => _first = (_first + 1) % widget.jobs.length);
  }

  @override
  Widget build(BuildContext context) {
    final job = _job, urgent = _isUrgent(job);
    final large = MediaQuery.textScalerOf(context).scale(10) > 11.5;
    final below = math.min(widget.jobs.length - 1, 2);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Stack(clipBehavior: Clip.none, children: [
        for (var i = below; i > 0; i--)
          Positioned.fill(
            child: Transform.translate(
              offset: Offset(0, i * 7.0),
              child: Transform.rotate(angle: i.isOdd ? .012 : -.009, child: Slip(paper: Paper.buff, lift: .5, child: const SizedBox.expand())),
            ),
          ),
        AnimatedBuilder(
          animation: _go,
          child: EagerDrag(
            onStart: _start,
            onMove: _move,
            onEnd: _end,
            child: Semantics(
              button: true,
              label: 'Job card. ${job.title}, ${job.place}',
              onTap: () => context.openLink(AppLink(LinkKind.job, job.id)),
              child: Swap(child: KeyedSubtree(key: ValueKey(job.id), child: JobCard(job, urgent: urgent, lift: _held ? 2 : 1))),
            ),
          ),
          builder: (_, child) {
            final t = Curves.easeInOutCubic.transform(_go.value);
            final far = (_pull.distance / 240).clamp(0.0, 1.0);
            return Transform.translate(
              key: _card,
              offset: Offset.lerp(_pull, _goal, t)!,
              child: Transform.rotate(
                angle: (_pull.dx * .0006).clamp(-.12, .12) * (1 - t),
                child: Transform.scale(scale: (1 - far * .52) * (1 - t * .86), child: child),
              ),
            );
          },
        ),
      ]),
      SizedBox(height: 14.0 + below * 7),
      Row(children: [
        ChoicePill('Urgent', icon: Icons.priority_high_rounded, on: urgent, onTap: () {
          Buzz.tap(context);
          setState(() => _urgent[job.id] = !urgent);
        }),
        const Spacer(),
        if (widget.jobs.length > 1) ...[
          Text('${_first % widget.jobs.length + 1} of ${widget.jobs.length}', style: T.figureSmall.tint(context.hues.inkSoft)),
          const SizedBox(width: 10),
          RoundButton(Icons.arrow_forward_rounded, label: 'Next card', onTap: _next),
        ],
      ]),
      const SizedBox(height: 12),
      // Large letters need a line for each name.
      Flex(direction: large ? Axis.vertical : Axis.horizontal, mainAxisSize: MainAxisSize.min, children: [
        for (final (i, p) in widget.crew.indexed) ...[
          if (i > 0) const SizedBox(width: 10, height: 10),
          Flexible(flex: large ? 0 : 1, child: SizedBox(width: double.infinity, child: CampusButton('Give to ${p.first}', tone: i == 0 ? Tone.bloom : Tone.quiet, onTap: () => _give(i)))),
        ],
      ]),
    ]);
  }
}
