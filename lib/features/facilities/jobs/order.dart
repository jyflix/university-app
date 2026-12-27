import '../../../core/core.dart';

/// What to do first: what you have begun, then urgent things, then whatever
/// has waited longest. Of two that waited as long, the nearer one.
List<Job> inOrder(Iterable<Job> jobs, Place from) {
  double far(Job j) {
    final p = placeOf(j);
    return (Offset(p.x, p.y) - Offset(from.x, from.y)).distance;
  }

  return [...jobs]..sort((a, b) {
    final begun = (b.status == JobStatus.started ? 1 : 0) - (a.status == JobStatus.started ? 1 : 0);
    if (begun != 0) return begun;
    final urgent = (b.urgent ? 1 : 0) - (a.urgent ? 1 : 0);
    if (urgent != 0) return urgent;
    final waited = a.raisedAt.difference(b.raisedAt);
    return waited.inMinutes.abs() < 60 ? far(a).compareTo(far(b)) : waited.inMinutes;
  });
}

/// The building of a job. Old cards may name one that is gone.
Place placeOf(Job j) =>
    University.places.firstWhere((p) => p.id == j.placeId, orElse: () => University.place('admin'));

/// Where the technician is: at the job they have begun, else where they last
/// finished one today, else in the office under the clock.
Place whereabouts(JobStore jobs, String personId, DateTime now) {
  final mine = jobs.assignedTo(personId);
  final begun = mine.where((j) => j.status == JobStatus.started).firstOrNull;
  if (begun != null) return placeOf(begun);
  final done = [
    for (final j in mine)
      if (j.doneAt != null && DateUtils.isSameDay(j.doneAt, now)) j,
  ]..sort((a, b) => b.doneAt!.compareTo(a.doneAt!));
  return done.isEmpty ? University.place('admin') : placeOf(done.first);
}
