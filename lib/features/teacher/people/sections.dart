import '../../../core/core.dart';

/// The sections one person teaches, with the course they get.
Map<String, Course> taughtBy(TimetableStore table, String teacherId) => {
      for (final s in TimetableStore.slots)
        if (table.course(s.code).teacherId == teacherId) s.section: table.course(s.code),
    };

/// `Must come to the next 5 classes`, `Can miss 2 more`.
String attendanceLine(Tally t) => switch (t) {
      Tally(held: 0) => 'No classes held yet',
      Tally(:final mustAttend) when mustAttend > 0 => 'Must come to the next\u00A0${mustAttend == 1 ? '' : '$mustAttend\u00A0'}class${mustAttend == 1 ? '' : 'es'}',
      Tally(canMiss: 0) => 'Cannot miss one more',
      Tally(:final canMiss) => 'Can miss $canMiss more',
    };
