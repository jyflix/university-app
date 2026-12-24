import '../../../core/core.dart';

/// A job card as it comes in: what is broken, drawn and in words, where, and
/// who said so.
class JobCard extends StatelessWidget {
  const JobCard(this.job, {super.key, this.urgent = false, this.lift = 1});
  final Job job;
  final bool urgent;
  final double lift;

  @override
  Widget build(BuildContext context) {
    final by = context.campus.people.byId(job.raisedBy);
    return Slip(
      paper: Paper.buff,
      lift: lift,
      padding: const EdgeInsets.fromLTRB(18, 15, 14, 15),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(job.place, style: T.figureSmall.size(16).tint(Hues.stampRed)),
            const SizedBox(height: 3),
            Text(job.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.title.size(22).tint(Hues.slipInk)),
            const SizedBox(height: 5),
            if (job.detail.isNotEmpty) Text(job.detail, maxLines: 3, overflow: TextOverflow.ellipsis, style: T.small.size(14).tint(Hues.slipInk)),
            const SizedBox(height: 7),
            Text('${by.first}, ${Fmt.ago(job.raisedAt, context.watchNow())}', style: T.small.tint(Hues.slipInkSoft)),
          ]),
        ),
        const SizedBox(width: 10),
        Stack(clipBehavior: Clip.none, alignment: Alignment.bottomCenter, children: [
          ThingPicture(job, height: 104),
          if (urgent) const Positioned(top: 4, child: RubberStamp('URGENT', color: Hues.stampRed, size: 15)),
        ]),
      ]),
    );
  }
}

/// The broken thing itself.
class ThingPicture extends StatelessWidget {
  const ThingPicture(this.job, {super.key, required this.height});
  final Job job;
  final double height;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: LivePaint(
          of: (job.kind, job.title, height),
          size: Size(height * job.kind.wide / 100, height),
          (canvas, size, time) {
            canvas.scale(size.height / 100);
            paintThing(canvas, job.kind, const IndoorLight(night: false), time, fault: Fault.about(job));
          },
        ),
      );
}
