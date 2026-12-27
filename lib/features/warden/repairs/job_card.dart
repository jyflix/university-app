import '../../../core/core.dart';

/// Whether something is broken in Kaveri House rather than anywhere else.
bool inHouse(Job j) => j.placeId == 'kaveri';

/// The repairs that have not been given to anybody yet, the urgent ones first
/// and then the ones from the house. Every new card on campus comes to the
/// warden.
List<Job> toGive(JobStore jobs) => jobs.withStatus(JobStatus.raised)
  ..sort((a, b) {
    if (a.urgent != b.urgent) return a.urgent ? -1 : 1;
    if (inHouse(a) != inHouse(b)) return inHouse(a) ? -1 : 1;
    return a.raisedAt.compareTo(b.raisedAt);
  });

/// A job card as it comes in: what is broken, drawn and in words, where, and
/// who said so.
class JobCard extends StatelessWidget {
  const JobCard(this.job, {super.key, this.urgent = false, this.lift = 1, this.tall});
  final Job job;
  final bool urgent;
  final double lift;

  /// The height of the card, for a pile where all have the same size. When it
  /// is null the card is as tall as its text needs.
  final double? tall;

  /// The height of a card on a pile: room for two lines of title and two of
  /// detail.
  static double formatOf(BuildContext context) =>
      34 + 144 * MediaQuery.textScalerOf(context).scale(10) / 10;

  @override
  Widget build(BuildContext context) {
    final by = context.campus.people.byId(job.raisedBy);
    final piled = tall != null;
    final detail = Text(
      job.detail,
      maxLines: piled ? 2 : 3,
      overflow: TextOverflow.ellipsis,
      style: T.small.size(14).tint(Hues.slipInk),
    );
    final card = Slip(
      paper: Paper.buff,
      lift: lift,
      padding: const EdgeInsets.fromLTRB(18, 15, 14, 15),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              mainAxisSize: piled ? MainAxisSize.max : MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  job.place,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.figureSmall.size(16).tint(Hues.stampRed),
                ),
                const SizedBox(height: 3),
                Text(
                  job.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: T.title.size(22).tint(Hues.slipInk),
                ),
                const SizedBox(height: 5),
                if (piled) Expanded(child: detail) else if (job.detail.isNotEmpty) detail,
                const SizedBox(height: 7),
                Text(
                  '${by.first}, ${Fmt.ago(job.raisedAt, context.watchNow())}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.small.tint(Hues.slipInkSoft),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.bottomCenter,
            children: [
              ThingPicture(job, height: 104),
              if (urgent)
                const Positioned(
                  top: 4,
                  child: RubberStamp('URGENT', color: Hues.stampRed, size: 15),
                ),
            ],
          ),
        ],
      ),
    );
    return piled ? SizedBox(height: tall, child: card) : card;
  }
}

/// A drawing of the broken thing.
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
        canvas
          ..clipRect(Offset(0, -size.height) & Size(size.width, size.height * 2))
          ..scale(size.height / 100);
        paintThing(
          canvas,
          job.kind,
          const IndoorLight(night: false),
          time,
          fault: Fault.about(job),
        );
      },
    ),
  );
}
