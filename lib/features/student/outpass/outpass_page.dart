import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart' show RenderAbstractViewport;

import '../../../core/core.dart';
import 'new_marks.dart';
import 'outpass_form.dart';

/// The page of one outpass: the full slip with its signature, stamp and punches,
/// the people it goes through, and what the student can do next.
///
/// Right under the slip is what matters most at the moment: the code for the
/// gate once the pass is approved, or the time that is left while the student is
/// out.
class OutpassPage extends StatefulWidget {
  const OutpassPage(this.id, {super.key, this.torn = false});
  final String id;

  /// Whether the pass has just been sent and opens out of its form. The slip then
  /// slides up from where the pad lay, and the rest of the page follows.
  final bool torn;

  @override
  State<OutpassPage> createState() => _OutpassPageState();
}

class _OutpassPageState extends State<OutpassPage> {
  final _scroll = PageScroll();
  final _slip = GlobalKey();
  final _card = GlobalKey();
  final _hands = GlobalKey();
  final _rest = GlobalKey();

  /// Scrolls to the card under the slip after a moment.
  Timer? _look;

  /// Throws petals after a moment.
  Timer? _cheer;

  /// The status of the pass when it was last looked at.
  PassStatus? _was;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final status = _find(context.watch<OutpassStore>())?.status;
    if (status == _was) return;
    // On a small phone the card is below the fold. It comes into view by
    // itself, once the mark above it has been made.
    if (status == PassStatus.approved || status == PassStatus.out) {
      _look?.cancel();
      _look = Timer(Duration(milliseconds: _was == null ? 700 : 1100), _reveal);
    }
    _was = status;
  }

  @override
  void dispose() {
    _look?.cancel();
    _cheer?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  /// The pass, or null when it is gone.
  Outpass? _find(OutpassStore store) => store.all.where((p) => p.id == widget.id).firstOrNull;

  /// Scrolls down until the whole card under the slip can be seen.
  void _reveal() {
    final box = _card.currentContext?.findRenderObject();
    if (!mounted || box is! RenderBox || !_scroll.hasClients) return;
    final low =
        Glide.atRest(() => RenderAbstractViewport.of(box).getOffsetToReveal(box, 1)).offset +
        MediaQuery.paddingOf(context).bottom +
        22;
    final to = math.min(low, _scroll.position.maxScrollExtent);
    if (to <= _scroll.offset) return;
    context.calm
        ? _scroll.jumpTo(to)
        : _scroll.animateTo(to, duration: const Duration(milliseconds: 700), curve: Moves.inOut);
  }

  /// Throws petals from the slip when the last punch says that the student is
  /// back, and in time.
  void _marked(PassStatus status) {
    if (status != PassStatus.returned ||
        (_find(context.campus.outpass)?.lateAt(context.campus.clock.now) ?? true)) {
      return;
    }
    _cheer = Timer(const Duration(milliseconds: 240), () {
      final slip = _slip.currentContext;
      if (slip != null && slip.mounted) PetalBurst.fire(slip, RoleLook.of(Role.student).flower);
    });
  }

  void _again(Outpass pass) =>
      Navigator.of(context)
          .pushReplacement(MaterialPageRoute<void>(builder: (_) => OutpassForm(like: pass)));

  Future<void> _takeBack(Outpass pass) async {
    final store = context.campus.outpass;
    if (await confirm(
      context,
      title: 'Take this pass back?',
      line: 'The gate will no longer accept it.',
      yes: 'Take it back',
    )) {
      store.cancel(pass.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pass = _find(context.watch<OutpassStore>());
    if (pass == null) {
      return const GonePage(
        title: 'Outpass',
        line: 'This pass is not in the book any more.',
        action: 'Ask for a new one',
        link: AppLink(LinkKind.outpass),
      );
    }
    final now = context.watchNow();
    return CampusPage(
      title: switch (pass.status) {
        _ when pass.overAt(now) => 'Not used',
        PassStatus.requested => 'Waiting for a signature',
        PassStatus.consented => 'Waiting for the stamp',
        PassStatus.approved =>
          sameDay(pass.leaveAt, now) || pass.leaveAt.isBefore(now)
              ? 'Ready to go'
              : 'Ready for ${Fmt.dayIn(pass.leaveAt, now)}',
        PassStatus.out => pass.lateAt(now) ? 'You are late' : 'Out and about',
        PassStatus.returned => 'Back on campus',
        PassStatus.declined => 'Not this time',
        PassStatus.cancelled => 'Taken back',
      },
      controller: _scroll,
      children: [
        const SizedBox(height: 6),
        NewMarks(
          pass,
          onMark: _marked,
          builder: (context, shown) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _FromPad(
                on: widget.torn,
                child: SlipHero(
                  key: _slip,
                  id: '${LinkKind.outpass}-${pass.id}',
                  child: OutpassSlip(shown),
                ),
              ),
              _Now(
                key: _card,
                child: switch (pass.status) {
                  PassStatus.approved when !pass.overAt(now) => Padding(
                    key: const ValueKey(1),
                    padding: const EdgeInsets.only(top: 18),
                    child: _GateCode(pass, now),
                  ),
                  PassStatus.out => Padding(
                    key: const ValueKey(2),
                    padding: const EdgeInsets.only(top: 18),
                    child: _BackBy(pass, now),
                  ),
                  _ => const SizedBox(width: double.infinity),
                },
              ),
              // Once the pass is taken back or has run out, nobody has to act
              // on it, so the row of people closes.
              _after(
                5,
                Fold(
                  key: _hands,
                  open: pass.status != PassStatus.cancelled && !pass.overAt(now),
                  child: Padding(
                    padding: const EdgeInsets.only(top: 18),
                    child: Hands.outpass(context, shown),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        _after(
          7,
          Swap(
            key: _rest,
            child: Column(
              key: ValueKey((pass.status, pass.overAt(now))),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _next(context, pass, now),
            ),
          ),
        ),
      ],
    );
  }

  /// Brings [child] in once the slip has slid into its place. A page that did
  /// not open out of the form shows it at once.
  Widget _after(int index, Widget child) =>
      widget.torn ? Appear(index: index, child: child) : child;

  /// The end of the page: who has to act next, or what the student can do with a
  /// pass that is over.
  List<Widget> _next(BuildContext context, Outpass pass, DateTime now) {
    final link = AppLink(LinkKind.outpass, pass.id);
    final late = pass.lateAt(now);
    Text say(String line) => Text(line, style: T.body.size(16.5));
    if (pass.overAt(now)) {
      return [
        say('It ran until ${Fmt.dayTimeIn(pass.backBy, now)}, and you did not go.'),
        const SizedBox(height: 18),
        CampusButton('Same trip again', icon: Icons.replay_rounded, onTap: () => _again(pass)),
      ];
    }
    return [
      ...switch (pass.status) {
        PassStatus.requested => [
          Handoff(to: Role.guardian, doing: 'to sign it', link: link),
          if (pass.kind == PassKind.urgent) ...[
            const SizedBox(height: 18),
            say('It is urgent, so the warden may stamp it before that.'),
            const SizedBox(height: 14),
            Handoff(to: Role.warden, doing: 'to stamp it', link: link),
          ],
        ],
        PassStatus.consented => [Handoff(to: Role.warden, doing: 'to stamp it', link: link)],
        PassStatus.approved => [Handoff(to: Role.security, doing: 'to open the gate', link: link)],
        PassStatus.out => [
          if (late) ...[
            _CallWarden(context.campus.people.persona(Role.warden)),
            const SizedBox(height: 14),
          ],
          Handoff(to: Role.security, doing: 'to let you back in', link: link),
        ],
        PassStatus.returned => [
          say(
            late
                ? 'In at ${Fmt.time(pass.inAt!)}, ${Fmt.span(pass.inAt!.difference(pass.backBy))} late. ${_whoKnows(context)} know.'
                : 'In at ${Fmt.time(pass.inAt!)}, in good time.',
          ),
          const SizedBox(height: 18),
          CampusButton(
            'Same trip again',
            icon: Icons.replay_rounded,
            tone: Tone.quiet,
            onTap: () => _again(pass),
          ),
        ],
        PassStatus.declined => [
          say('Change what was asked, and send a new one.'),
          const SizedBox(height: 18),
          CampusButton('Write a new one', icon: Icons.edit_rounded, onTap: () => _again(pass)),
        ],
        PassStatus.cancelled => [
          say('You took this one back. Nobody has to do anything.'),
          const SizedBox(height: 18),
          CampusButton(
            'Write a new one',
            icon: Icons.edit_rounded,
            tone: Tone.quiet,
            onTap: () => _again(pass),
          ),
        ],
      },
      if (pass.active && pass.status != PassStatus.out) ...[
        const SizedBox(height: 10),
        CampusButton('Take it back', tone: Tone.ghost, onTap: () => _takeBack(pass)),
      ],
    ];
  }
}

/// The first names of the warden and of the guardian, who both see when the
/// student is late: `Meera and Sunil`.
String _whoKnows(BuildContext context) => [
  context.campus.people.persona(Role.warden).first,
  ?context.campus.people.find(context.me.guardianId)?.first,
].join(' and ');

/// Slides [child] up into its place from where the top sheet of the pad lay on
/// the form, if [on]. The page appears around it meanwhile.
class _FromPad extends StatelessWidget {
  const _FromPad({required this.on, required this.child});
  final bool on;
  final Widget child;

  /// How much lower the sheet lies on the form. That page also has a row with
  /// the receiver, and the binding of the pad.
  static const _way = 62.0;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: on && !context.calm ? 1 : 0, end: 0),
    duration: context.motion(const Duration(milliseconds: 820)),
    curve: const Interval(.22, 1, curve: Moves.spring),
    builder: (_, t, child) => Transform.translate(offset: Offset(0, _way * t), child: child),
    child: child,
  );
}

/// The place of the card under the slip. A new card fades in over the old one,
/// while the page below moves to make room or to close up.
class _Now extends StatelessWidget {
  const _Now({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Resize(
    duration: Moves.settle,
    child: AnimatedSwitcher(
      duration: context.motion(Moves.brisk),
      switchInCurve: const Interval(.28, 1, curve: Moves.ease),
      switchOutCurve: const Interval(.6, 1, curve: Curves.easeInQuad),
      layoutBuilder: (now, before) => Stack(
        clipBehavior: Clip.none,
        children: [
          for (final b in before) Positioned(left: 0, right: 0, top: 0, child: b),
          ?now,
        ],
      ),
      child: child,
    ),
  );
}

/// The card with the code of the pass: a square for the camera at the gate, and
/// the number to read out. For a pass that starts later it also says from when
/// the gate accepts it.
class _GateCode extends StatelessWidget {
  const _GateCode(this.pass, this.now);
  final Outpass pass;
  final DateTime now;

  @override
  Widget build(BuildContext context) => Slip(
    paper: Paper.canary,
    child: Row(
      children: [
        CodeSquare(pass.code, size: 124),
        const SizedBox(width: 18),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Show this at the gate', style: T.heading.tint(Hues.slipInk)),
              const SizedBox(height: 5),
              Text('Or read out the number:', style: T.small.tint(Hues.slipInkSoft)),
              const SizedBox(height: 7),
              Text(pass.code, style: T.figure.size(27).tint(Hues.slipInk)),
              if (pass.earlyAt(now)) ...[
                const SizedBox(height: 7),
                Text(
                  'From ${Fmt.dayTimeIn(pass.leaveAt.subtract(Outpass.grace), now)}',
                  style: T.small.weight(560).tint(Hues.slipInk),
                ),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

/// The card that counts down to the time at which the student has to be back.
class _BackBy extends StatelessWidget {
  const _BackBy(this.pass, this.now);
  final Outpass pass;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final left = pass.backBy.difference(now);
    final whole = pass.backBy.difference(pass.outAt ?? pass.leaveAt);
    final share = whole.inSeconds <= 0 ? 0.0 : (left.inSeconds / whole.inSeconds).clamp(0.0, 1.0);
    final late = left.isNegative;
    return Panel(
      child: Row(
        children: [
          Ring(
            share,
            color: late || share < .15 ? h.bad : h.bloom,
            child: Icon(
              late ? Icons.running_with_errors_rounded : Icons.directions_walk_rounded,
              color: late ? h.bad : h.bloomText,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  late
                      ? 'Head back now'
                      : '${left.inHours < 24 ? Fmt.span(left) : Fmt.plural(left.inDays, 'day')} left',
                  style: T.heading.tint(late ? h.bad : h.ink),
                ),
                const SizedBox(height: 2),
                Text(
                  late
                      ? 'You were due ${Fmt.at(pass.backBy, now)}. ${_whoKnows(context)} can see that.'
                      : 'Be back ${Fmt.by(pass.backBy, now)}.',
                  style: T.body.tint(h.inkSoft),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The button that calls the warden, for a student who is late.
class _CallWarden extends StatelessWidget {
  const _CallWarden(this.warden);
  final Person warden;

  @override
  Widget build(BuildContext context) => CampusButton(
    'Tell ${warden.first} why',
    icon: Icons.call_rounded,
    onTap: () => context.call(warden),
  );
}
