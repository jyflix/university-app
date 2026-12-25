import '../../../../core/core.dart';

/// The cover of an applicant's file, without marks or notes.
class ApplicantFile extends StatelessWidget {
  const ApplicantFile(this.applicant, {super.key, required this.programme});
  final Applicant applicant;
  final String programme;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    return Slip(
      paper: Paper.buff,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SlipHead(title: 'Applicant file', number: applicant.fileNo, issuer: 'Admissions office'),
        const SizedBox(height: 14),
        SlipField('Name', applicant.name, strong: true),
        const SizedBox(height: 8),
        SlipField('Applies for', programme),
        const SizedBox(height: 8),
        _Pair(SlipField('Stage', applicant.withdrawn ? 'Withdrawn' : applicant.stage.label), SlipField('Since', Fmt.day(applicant.since, now))),
      ]),
    );
  }
}

/// What a class has to do, as pinned to the board.
class WorkSheet extends StatelessWidget {
  const WorkSheet(this.work, {super.key, required this.course, required this.handedIn, required this.of});
  final Assignment work;
  final Course course;
  final int handedIn;
  final int of;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    return Slip(
      paper: Paper.white,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SlipHead(title: work.title, issuer: '${course.name}, ${work.section}'),
        const SizedBox(height: 12),
        Text(work.brief, style: T.body.tint(Hues.slipInk)),
        const SizedBox(height: 14),
        _Pair(SlipField('Due', Fmt.dayTime(work.due, now)), SlipField('Handed in', '$handedIn of $of')),
      ]),
    );
  }
}

/// A question to a class with the answers so far.
class PollSheet extends StatelessWidget {
  const PollSheet(this.poll, {super.key});
  final Poll poll;

  @override
  Widget build(BuildContext context) => Slip(
        paper: Paper.pink,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SlipHead(title: poll.question, issuer: 'Section ${poll.section}, ${Fmt.plural(poll.votes.length, 'answer')}'),
          const SizedBox(height: 6),
          for (final (i, option) in poll.options.indexed)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(child: Text(option, style: T.body.weight(600).tint(Hues.slipInk))),
                  const SizedBox(width: 12),
                  Text('${poll.countFor(i)}', style: T.figureSmall.tint(Hues.slipInk)),
                ]),
                const SizedBox(height: 4),
                TweenAnimationBuilder<double>(
                  tween: Tween(end: poll.share(i)),
                  duration: context.motion(Moves.brisk),
                  curve: Moves.ease,
                  builder: (context, share, _) => SizedBox(
                    height: 9,
                    child: Stack(children: [
                      const Positioned.fill(child: DecoratedBox(decoration: ShapeDecoration(color: Color(0x22241C30), shape: StadiumBorder()))),
                      if (share > 0) FractionallySizedBox(widthFactor: share, child: const DecoratedBox(decoration: ShapeDecoration(color: Hues.slipInk, shape: StadiumBorder()), child: SizedBox.expand())),
                    ]),
                  ),
                ),
              ]),
            ),
        ]),
      );
}

/// A class register, as numbers without names.
class RegisterSheet extends StatelessWidget {
  const RegisterSheet(this.session, this.register, {super.key, required this.of});
  final ClassSession session;
  final Register register;
  final int of;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final r = register;
    return Stamped(
      key: ValueKey(r.submitted),
      down: r.submitted,
      at: const Alignment(.9, -.9),
      stamp: const RubberStamp('CLOSED', size: 19),
      child: Slip(
        paper: Paper.buff,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SlipHead(title: 'Class register', issuer: 'Section ${session.slot.section}'),
          const SizedBox(height: 14),
          SlipField('Class', session.course.name, strong: true),
          const SizedBox(height: 8),
          _Pair(SlipField('When', Fmt.dayTime(session.start, now)), SlipField('Where', session.room)),
          const SizedBox(height: 8),
          SlipField('Present', r.submitted ? '${of - r.count(Mark.absent)} of $of' : 'Not counted yet'),
        ]),
      ),
    );
  }
}

/// The board in the window of a bus.
class BusSheet extends StatelessWidget {
  const BusSheet(this.route, this.next, this.departs, {super.key, required this.late});
  final BusRoute route;

  /// The stop it is driving to. Null while it is parked.
  final String? next;
  final DateTime departs;
  final int late;

  @override
  Widget build(BuildContext context) => Slip(
        paper: Paper.canary,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SlipHead(title: route.name, issuer: 'Campus bus', number: route.bus),
          const SizedBox(height: 14),
          SlipField('Goes from', '${route.stops.first.name} to ${route.stops.last.name}'),
          const SizedBox(height: 8),
          _Pair(
            next == null ? SlipField('Leaves', Fmt.time(departs)) : SlipField('Next stop', next!),
            SlipField(next == null ? 'Takes' : 'Late by', next == null ? '${route.minutes} min' : (late == 0 ? 'Nothing' : '$late min')),
          ),
        ]),
      );
}

class _Pair extends StatelessWidget {
  const _Pair(this.left, this.right);
  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: left), const SizedBox(width: 18), Expanded(child: right)]);
}
