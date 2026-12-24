import '../../../core/core.dart';

/// Whoever pays a bill: the guardian, or the student when there is none.
Person payerOf(Campus campus, Invoice bill) {
  final student = campus.people.byId(bill.studentId);
  return campus.people.find(student.guardianId) ?? student;
}

/// Whether the reminder for [bill] went out today.
bool remindedToday(Invoice bill, DateTime now) => bill.remindedAt != null && sameDay(bill.remindedAt!, now);

/// `6 days late`, `due today`, `due in 4 days`.
String dueLine(Invoice bill, DateTime now) {
  final days = dateOnly(bill.due).difference(dateOnly(now)).inDays;
  return switch (days) {
    < 0 => '${Fmt.plural(-days, 'day')} late',
    0 => 'due today',
    1 => 'due tomorrow',
    _ => 'due in $days days',
  };
}

/// [line] as the beginning of a sentence.
String sentence(String line) => line[0].toUpperCase() + line.substring(1);
