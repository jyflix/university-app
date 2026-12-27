import 'package:material_ui/material_ui.dart';

import '../campus/board.dart';
import '../campus/exams.dart';
import '../campus/people.dart';
import '../campus/university.dart';
import '../design/hues.dart';
import '../design/theme.dart';
import '../design/type.dart';
import '../face/face_avatar.dart';
import '../fmt.dart';
import '../motion/appear.dart';
import 'codes.dart';
import 'signature.dart';
import 'slip.dart';
import 'stamps.dart';

/// The lilac ticket of [person] for an event. The code on it gives way to a
/// stamp once they are inside.
class EventTicket extends StatelessWidget {
  const EventTicket(this.event, this.person, {super.key, this.lift = 1});
  final CampusEvent event;
  final Person person;
  final double lift;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    return Slip(
      paper: Paper.lilac,
      lift: lift,
      bottom: SlipEdge.cut,
      top: SlipEdge.cut,
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(event.title, style: T.title),
          Text('Hosted by ${event.host}', style: T.small.tint(Hues.slipInkSoft)),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SlipField('When', Fmt.dayTime(event.start, now)),
                    const SizedBox(height: 8),
                    SlipField('Where', event.place),
                    const SizedBox(height: 8),
                    SlipField('Admit', person.name),
                  ],
                ),
              ),
              const SizedBox(width: 18),
              // Once somebody is inside, a stamp replaces the code.
              if (event.inside.contains(person.id))
                const SizedBox.square(
                  dimension: 104,
                  child: Center(child: RubberStamp('INSIDE', size: 21)),
                )
              else
                CodeSquare('GU-EV-${event.id}-${person.id}', size: 104),
            ],
          ),
        ],
      ),
    );
  }
}

/// The white hall ticket, which admits a student to the exams. It has their face
/// and every exam with its seat. A course in which they missed too many classes
/// has a lock instead of a seat.
class HallTicketSlip extends StatelessWidget {
  const HallTicketSlip(this.exams, this.person, {super.key, this.lift = 1});
  final List<Exam> exams;
  final Person person;
  final double lift;

  @override
  Widget build(BuildContext context) {
    final courses = context.campus.timetable;
    final marks = context.campus.attendance;
    return Slip(
      paper: Paper.white,
      lift: lift,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SlipHead(
            title: 'Hall ticket',
            number: person.cardNo,
            issuer: '${University.name}, mid-semester',
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              FaceAvatar.of(person, size: 72, radius: 6),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(person.name, style: T.lead.weight(720)),
                    Text(person.title, style: T.small.tint(Hues.slipInkSoft)),
                    Text(
                      'Section ${person.section}, roll ${person.roll}',
                      style: T.small.tint(Hues.slipInkSoft),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          for (final e in exams) ...[
            const DottedRule(),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 52,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${e.start.day}', style: T.figure.size(24)),
                        Text(Fmt.month(e.start), style: T.tiny.tint(Hues.slipInkSoft)),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(courses.course(e.code).name, style: T.body.weight(620)),
                        Text(
                          marks.maySit(person.id, e.code)
                              ? '${Fmt.time(e.start)}, ${e.hall}'
                              : 'Came to ${Fmt.percent(marks.tally(person.id, e.code).rate)}, it takes ${Fmt.percent(University.attendanceBar)}',
                          style: T.small.tint(Hues.slipInkSoft),
                        ),
                      ],
                    ),
                  ),
                  Swap(
                    alignment: Alignment.centerRight,
                    child: marks.maySit(person.id, e.code)
                        ? Text(
                            e.seat,
                            key: const ValueKey('seat'),
                            style: T.figure.tint(Hues.stampRed),
                          )
                        : const Icon(
                            Icons.lock_rounded,
                            key: ValueKey('lock'),
                            size: 24,
                            color: Hues.slipInkSoft,
                            semanticLabel: 'Not yet',
                          ),
                  ),
                ],
              ),
            ),
          ],
          const DottedRule(),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: BarStrip(person.cardNo, height: 40)),
              const SizedBox(width: 18),
              Column(
                children: [
                  Signature(
                    context.campus.people.persona(Role.admin).name,
                    size: const Size(100, 34),
                  ),
                  Text('Controller of exams', style: T.tiny.tint(Hues.slipInkSoft)),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
