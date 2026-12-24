import '../../../core/core.dart';

/// Everybody who gets a note about [patient], and why they do.
List<({Person who, String why})> receiversOf(Campus campus, Person patient, {required int restDays}) {
  final people = campus.people;
  return [
    (who: patient, why: 'gets the note'),
    if (people.find(patient.guardianId) case final guardian?) (who: guardian, why: 'looks after ${patient.first}'),
    if (restDays > 0) ...[
      if (patient.section == people.byId(Cast.student).section) (who: people.byId(Cast.teacher), why: 'has ${patient.first} in class'),
      if (patient.room case final room?) (who: people.byId(Cast.warden), why: 'looks in on room $room'),
    ],
  ];
}

/// Signs the note. The warden hears about rest days in the hostel from here,
/// the health store tells everybody else.
void signNote(Campus campus, Visit visit, {required String note, required List<String> medicines, required int restDays, required double? temperature}) {
  final patient = campus.people.byId(visit.personId);
  campus.health.finish(visit.id, note: note, medicines: medicines, restDays: restDays, temperature: temperature);
  if (restDays == 0 || patient.room == null) return;
  campus.inbox.send(
    to: Cast.warden,
    glyph: InboxGlyph.health,
    title: '${patient.name} rests for ${Fmt.plural(restDays, 'day')}',
    body: 'Room ${patient.room}. Signed by ${campus.people.persona(Role.health).styled}.',
    link: AppLink(LinkKind.visit, visit.id),
  );
}
