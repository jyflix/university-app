import '../../../core/core.dart';

extension StageWords on Stage {
  /// How far a plant has grown, 0 to 4.
  double get level => index.toDouble();

  /// Painted on the bench: `Seeds`.
  String get many => switch (this) {
        Stage.enquiry => 'Seeds',
        Stage.applied => 'Sprouts',
        Stage.verified => 'Saplings',
        Stage.offered => 'Buds',
        Stage.enrolled => 'In flower',
      };

  /// What the office calls it: `Papers to check`.
  String get means => switch (this) {
        Stage.enquiry => 'Enquiries',
        Stage.applied => 'Papers coming in',
        Stage.verified => 'Interviews',
        Stage.offered => 'Offers out',
        Stage.enrolled => 'Enrolled',
      };
}

extension ApplicantWords on Applicant {
  String get first => name.split(' ').first;

  /// Papers that have not come in, in the order of the list.
  List<String> get missing => [for (final MapEntry(:key, :value) in papers.entries) if (!value) key];

  /// What pulling the plant up means in the office.
  String get moveOn => switch (stage) {
        Stage.enquiry => 'Take the application',
        Stage.applied => 'Verify the papers',
        Stage.verified => 'Write the offer',
        Stage.offered => 'Enrol $first',
        Stage.enrolled => 'Enrolled',
      };

  /// Said when it is done.
  String get movedOn => switch (stage) {
        Stage.applied => '$first has applied',
        Stage.verified => '$first’s papers are in order',
        Stage.enrolled => '$first is one of us',
        _ => '',
      };

  /// What the desk has to get before the file can move on, short enough for a
  /// tag: `Needs the photo ID`.
  String? get need => switch (stage) {
        Stage.applied when missing.length == 1 => 'Needs the ${Fmt.inside(missing.first)}',
        Stage.applied when missing.isNotEmpty => 'Needs ${missing.length} papers',
        Stage.verified when interviewAt == null => 'Needs an interview time',
        _ => null,
      };

  /// Why the file cannot move on right now, or null when it can. Something is
  /// missing, or the interview is still to come.
  String? holds(DateTime now) => need ?? (atRegistrar ? 'Waits for the seal' : (talksLater(now) ? 'Interview ${Fmt.dayTimeIn(interviewAt!, now)}' : null));

  /// Nothing is missing, the applicant only has to come.
  bool talksLater(DateTime now) => stage == Stage.verified && (interviewAt?.isAfter(now) ?? false);

  /// One line on where the file stands.
  String line(DateTime now) => switch (stage) {
        Stage.offered when withdrawn => 'Declined the offer.',
        _ when withdrawn => 'Withdrew the application.',
        Stage.enquiry => 'Asked ${Fmt.ago(since, now)}, from $city.',
        Stage.applied when missing.isEmpty => 'All five papers are in.',
        Stage.applied when missing.length == 1 => 'Only the ${Fmt.inside(missing.first)} is missing.',
        Stage.applied => '$papersIn of 5 papers are in.',
        Stage.verified when interviewAt == null => 'Papers in order. No interview yet.',
        Stage.verified when interviewAt!.isAfter(now) => 'Interview ${Fmt.dayTimeIn(interviewAt!, now)}.',
        Stage.verified when atRegistrar => 'The offer is with the registrar.',
        Stage.verified when cameBack => notes.first.text,
        Stage.verified => 'Interviewed ${Fmt.dayIn(interviewAt!, now)}.',
        Stage.offered => 'The offer is out. No answer yet.',
        Stage.enrolled => admissionNo ?? 'Enrolled.',
      };

  /// The registrar has asked something about the offer, and nobody has written
  /// an answer into the file yet.
  bool get cameBack => stage == Stage.verified && signedAt == null && (notes.firstOrNull?.text.contains('sent the offer back') ?? false);

  /// Somebody wrote or called about the missing things today.
  bool remindedToday(DateTime now) => notes.any((n) => n.text.startsWith('Reminded') && sameDay(n.at, now));
}

/// The interview took place sooner than planned.
void talked(BuildContext context, Applicant a) {
  context.campus.admissions.interviewed(a.id);
  Buzz.tap(context);
  say(context, 'Noted. ${a.first} can have an offer now.', icon: Icons.forum_rounded, paper: Paper.buff);
}

/// Writes to somebody about what is missing, and keeps a note of it. Nothing
/// leaves this phone.
void remind(BuildContext context, Applicant a) {
  final about = a.stage == Stage.verified ? 'an interview time' : (a.missing.length == 1 ? 'the ${Fmt.inside(a.missing.first)}' : '${a.missing.length} papers');
  context.campus.admissions.note(a.id, 'Reminded about $about.');
}
