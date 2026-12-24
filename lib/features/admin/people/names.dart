import '../../../core/core.dart';

/// What a group of people of one role is called.
String groupOf(Role r) => switch (r) {
      Role.student => 'Students',
      Role.teacher => 'Teachers',
      Role.guardian => 'Guardians',
      Role.warden => 'Wardens',
      Role.librarian => 'Librarians',
      Role.admin => 'Registrar',
      Role.health => 'Health',
      _ => r.label,
    };
