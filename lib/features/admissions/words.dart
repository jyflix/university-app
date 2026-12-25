import '../../core/core.dart';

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
        Stage.verified => 'Send the offer',
        Stage.offered => 'Enrol $first',
        Stage.enrolled => 'Enrolled',
      };

  /// Said when it is done.
  String get movedOn => switch (stage) {
        Stage.enquiry => '',
        Stage.applied => '$first has applied',
        Stage.verified => '$first’s papers are in order',
        Stage.offered => 'The offer is on its way to $first',
        Stage.enrolled => '$first is one of us',
      };

  /// What the desk has to get before the file can move on, short enough for a
  /// tag: `Needs the photo ID`.
  String? get need => switch (stage) {
        Stage.applied when missing.length == 1 => 'Needs the ${inSentence(missing.first)}',
        Stage.applied when missing.isNotEmpty => 'Needs ${missing.length} papers',
        Stage.verified when interviewAt == null => 'Needs an interview time',
        _ => null,
      };

  /// Why the file cannot move on right now, or null when it can. Something is
  /// missing, or the interview is still to come.
  String? holds(DateTime now) => need ?? (talksLater(now) ? 'Interview ${Fmt.dayTimeIn(interviewAt!, now)}' : null);

  /// Nothing is missing, the applicant only has to come.
  bool talksLater(DateTime now) => stage == Stage.verified && (interviewAt?.isAfter(now) ?? false);

  /// One line on where the file stands.
  String line(DateTime now) => switch (stage) {
        _ when withdrawn => 'Withdrew the application.',
        Stage.enquiry => 'Asked ${Fmt.ago(since, now)}, from $city.',
        Stage.applied when missing.isEmpty => 'All five papers are in.',
        Stage.applied when missing.length == 1 => 'Only the ${inSentence(missing.first)} is missing.',
        Stage.applied => '$papersIn of 5 papers are in.',
        Stage.verified when interviewAt == null => 'Papers in order. No interview yet.',
        Stage.verified when interviewAt!.isAfter(now) => 'Interview ${Fmt.dayTimeIn(interviewAt!, now)}.',
        Stage.verified => 'Interviewed ${Fmt.dayIn(interviewAt!, now)}.',
        Stage.offered => 'The offer is out. No answer yet.',
        Stage.enrolled => admissionNo ?? 'Enrolled.',
      };

  /// Somebody wrote or called about the missing things today.
  bool remindedToday(DateTime now) => notes.any((n) => n.startsWith('Reminded') && n.endsWith('${Fmt.dayMonth(now)}.'));
}

/// A line for the file. It says when it was written: `14 Jul: Plays the tabla`,
/// `Called on 14 Jul: did not pick up.`
String dated(DateTime now, String text, {String? did}) => '${did == null ? '' : '$did on '}${Fmt.dayMonth(now)}: $text';

/// Takes such a line apart again, so that the day can stand in the margin. What
/// came with the enquiry has none.
({String? day, String text}) readNote(String line) {
  final m = RegExp(r'^(?:(\w+) on )?(\d{1,2} \w{3,4}): (.+)$', dotAll: true).firstMatch(line);
  if (m != null) return (day: m[2], text: m[1] == null ? m[3]! : '${m[1]}, ${m[3]}');
  final r = RegExp(r'^(Reminded about .+) on (\d{1,2} \w{3,4})\.$').firstMatch(line);
  return r == null ? (day: null, text: line) : (day: r[2], text: '${r[1]}.');
}

/// `Photo ID` becomes `photo ID`.
String inSentence(String paper) => paper[0].toLowerCase() + paper.substring(1);

/// The interview took place sooner than planned.
void talked(BuildContext context, Applicant a) {
  context.campus.admissions.interviewed(a.id);
  Buzz.tap(context);
  say(context, 'Noted. ${a.first} can have an offer now.', icon: Icons.forum_rounded, paper: Paper.buff);
}

/// Writes to somebody about what is missing, and keeps a note of it. Nothing
/// leaves this phone.
void remind(BuildContext context, Applicant a) {
  final now = context.campus.clock.now;
  final about = a.stage == Stage.verified ? 'an interview time' : (a.missing.length == 1 ? 'the ${inSentence(a.missing.first)}' : '${a.missing.length} papers');
  context.campus.admissions.note(a.id, 'Reminded about $about on ${Fmt.dayMonth(now)}.');
}
