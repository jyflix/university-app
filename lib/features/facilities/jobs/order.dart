import '../../../core/core.dart';

/// [jobs] in the order to do them: what is begun, then what is urgent, then
/// whatever has waited longest. All that were reported within an hour of the
/// oldest make one round, which begins with the one nearest to [from].
List<Job> inOrder(Iterable<Job> jobs, Place from) {
  double far(Job j) {
    final p = placeOf(j);
    return (Offset(p.x, p.y) - Offset(from.x, from.y)).distance;
  }

  int rank(Job j) => (j.status == JobStatus.started ? 0 : 2) + (j.urgent ? 0 : 1);

  final waiting = [...jobs]
    ..sort((a, b) {
      final by = rank(a).compareTo(rank(b));
      return by != 0 ? by : a.raisedAt.compareTo(b.raisedAt);
    });
  final order = <Job>[];
  while (order.length < waiting.length) {
    final oldest = waiting[order.length];
    final round = waiting
        .skip(order.length)
        .takeWhile(
          (j) => rank(j) == rank(oldest) && j.raisedAt.difference(oldest.raisedAt).inMinutes < 60,
        )
        .toList();
    order.addAll(round..sort((a, b) => far(a).compareTo(far(b))));
  }
  return order;
}

/// The building of a job, or the clock tower when the job names a building that
/// does not exist.
Place placeOf(Job j) =>
    University.places.firstWhere((p) => p.id == j.placeId, orElse: () => University.place('admin'));

/// Where the technician probably is: at the job they have begun, else where
/// they last finished one today, else in the office in the clock tower.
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
