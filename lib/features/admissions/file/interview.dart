import '../../../core/core.dart';
import '../../shared/applicants/words.dart';

/// When the applicant comes to talk. The day and the hour are picked right on
/// the page, next to who else is coming that day.
class InterviewPart extends StatefulWidget {
  const InterviewPart(this.a, {super.key, this.startOpen = false});
  final Applicant a;
  final bool startOpen;

  @override
  State<InterviewPart> createState() => _InterviewPartState();
}

class _InterviewPartState extends State<InterviewPart> {
  late bool _open = widget.startOpen && widget.a.interviewAt == null;
  late DateTime _day;
  late int _minutes;

  static const _from = 9 * 60, _to = 17 * 60;

  @override
  void initState() {
    super.initState();
    final now = context.campus.clock.now;
    final at = widget.a.interviewAt;
    if (at != null && at.isAfter(now)) {
      _day = dateOnly(at);
      _minutes = at.hour * 60 + at.minute;
    } else {
      _day = dayPlus(now, 1);
      if (_day.weekday == DateTime.sunday) _day = dayPlus(_day, 1);
      _minutes = _free(_day);
    }
  }

  DateTime get _at => dayPlus(_day, 0, _minutes);

  /// Everybody else who comes on [day].
  List<Applicant> _others(DateTime day) => [
    for (final a in context.campus.admissions.all)
      if (a.id != widget.a.id &&
          !a.withdrawn &&
          a.interviewAt != null &&
          sameDay(a.interviewAt!, day))
        a,
  ]..sort((a, b) => a.interviewAt!.compareTo(b.interviewAt!));

  /// The first full hour of [day] from ten o'clock on that nobody has, in
  /// minutes since midnight. When all are taken it is ten again.
  int _free(DateTime day) {
    final taken = {for (final a in _others(day)) a.interviewAt!.hour * 60 + a.interviewAt!.minute};
    for (var m = 10 * 60; m <= _to; m += 60) {
      if (!taken.contains(m)) return m;
    }
    return 10 * 60;
  }

  void _set() {
    context.campus.admissions.schedule(widget.a.id, _at);
    Buzz.thud(context);
    say(
      context,
      '${widget.a.first} comes ${Fmt.dayTimeIn(_at, context.campus.clock.now)}',
      icon: Icons.event_available_rounded,
      paper: Paper.buff,
    );
    setState(() => _open = false);
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final now = context.watchNow();
    final a = widget.a;
    final at = a.interviewAt;
    final over = at != null && at.isBefore(now);
    final editable = !a.withdrawn && a.stage.index < Stage.offered.index;
    final others = _others(_day);
    final clash = others.where((o) => o.interviewAt == _at).firstOrNull;
    final past = !_at.isAfter(now);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHead(
          'Interview',
          action: editable && !_open ? (at == null ? 'Find a time' : 'Move it') : null,
          onAction: () => setState(() => _open = true),
        ),
        Swap(
          child: at == null
              ? SizedBox(
                  key: const ValueKey('none'),
                  width: double.infinity,
                  child: Text(
                    _open ? 'Pick a day, then turn the clock.' : 'Nothing agreed yet.',
                    style: T.body.tint(h.inkSoft),
                  ),
                )
              : Row(
                  key: ValueKey(at),
                  children: [
                    ExcludeSemantics(child: _DayLeaf(at)),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            over ? 'We have talked' : Fmt.time(at),
                            style: T.figure.size(26).tint(h.ink),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${Fmt.day(at, now)}, in the Clock Tower',
                            style: T.body.tint(h.inkSoft),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
        ),
        Fold(
          open: _open && editable,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 16),
              DayStrip(
                first: dateOnly(now),
                value: _day,
                marks: {
                  for (final o in context.campus.admissions.all)
                    if (o.id != a.id && o.interviewAt != null && !o.withdrawn)
                      dateOnly(o.interviewAt!),
                },
                enabled: (d) => d.weekday != DateTime.sunday,
                onChanged: (d) => setState(() => _day = d),
              ),
              const SizedBox(height: 14),
              TimeWheel(
                minutes: _minutes,
                from: _from,
                to: _to,
                step: 30,
                label: 'Time of the interview',
                onChanged: (m) => setState(() => _minutes = m),
              ),
              const SizedBox(height: 12),
              Text(
                past
                    ? 'That time has passed.'
                    : clash != null
                    ? '${clash.name} already has this time.'
                    : others.isEmpty
                    ? 'Nobody else comes that day.'
                    : 'Also that day: ${[for (final o in others) '${o.first} at ${Fmt.timeShort(o.interviewAt!)}'].join(', ')}.',
                style: T.body.tint(clash != null || past ? h.bad : h.inkSoft),
              ),
              const SizedBox(height: 14),
              CampusButton(
                'Set it for ${Fmt.dayTimeIn(_at, now)}',
                tone: Tone.quiet,
                icon: Icons.event_available_rounded,
                onTap: clash != null || past ? null : _set,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// A leaf from a desk calendar.
class _DayLeaf extends StatelessWidget {
  const _DayLeaf(this.at);
  final DateTime at;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.15,
    child: Container(
      width: 62,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Paper.white.of(context),
        borderRadius: BorderRadius.circular(7),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1C1030).withValues(alpha: .18),
            blurRadius: 9,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: double.infinity,
            color: Hues.stampRed,
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Text(
              Fmt.month(at),
              textAlign: TextAlign.center,
              style: T.printed.tint(Colors.white),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 6, 0, 3),
            child: Text('${at.day}', style: T.figure.size(29).tint(Hues.slipInk)),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(Fmt.weekdayShort(at), style: T.tiny.tint(Hues.slipInkSoft)),
          ),
        ],
      ),
    ),
  );
}
