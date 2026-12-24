import '../core/core.dart';
import '../features/accounts/accounts_module.dart';
import '../features/admin/admin_module.dart';
import '../features/admissions/admissions_module.dart';
import '../features/cafeteria/cafeteria_module.dart';
import '../features/facilities/facilities_module.dart';
import '../features/guardian/guardian_module.dart';
import '../features/health/health_module.dart';
import '../features/librarian/librarian_module.dart';
import '../features/security/security_module.dart';
import '../features/student/student_module.dart';
import '../features/teacher/teacher_module.dart';
import '../features/transport/transport_module.dart';
import '../features/warden/warden_module.dart';

/// Every role and the module that draws it.
RoleModule moduleFor(Role role) => switch (role) {
      Role.student => studentModule,
      Role.teacher => teacherModule,
      Role.guardian => guardianModule,
      Role.cafeteria => cafeteriaModule,
      Role.security => securityModule,
      Role.warden => wardenModule,
      Role.admin => adminModule,
      Role.admissions => admissionsModule,
      Role.librarian => librarianModule,
      Role.transport => transportModule,
      Role.accounts => accountsModule,
      Role.health => healthModule,
      Role.facilities => facilitiesModule,
    };
