import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../campus/admissions.dart';
import '../campus/board.dart';
import '../campus/campus.dart';
import '../campus/canteen.dart';
import '../campus/classroom.dart';
import '../campus/clock.dart';
import '../campus/gate.dart';
import '../campus/health.dart';
import '../campus/hostel.dart';
import '../campus/inbox.dart';
import '../campus/library.dart';
import '../campus/people.dart';
import '../campus/session.dart';
import '../campus/timetable.dart';
import '../campus/transit.dart';

/// Makes the campus and each of its stores available below. Watch the stores a
/// widget shows, for example `context.watch<OutpassStore>()`.
class CampusScope extends StatelessWidget {
  const CampusScope({super.key, required this.campus, required this.session, required this.child});
  final Campus campus;
  final Session session;
  final Widget child;

  @override
  Widget build(BuildContext context) => MultiProvider(
        providers: [
          Provider<Campus>.value(value: campus),
          ChangeNotifierProvider<Session>.value(value: session),
          ChangeNotifierProvider<CampusClock>.value(value: campus.clock),
          ChangeNotifierProvider<PeopleStore>.value(value: campus.people),
          ChangeNotifierProvider<InboxStore>.value(value: campus.inbox),
          ChangeNotifierProvider<TimetableStore>.value(value: campus.timetable),
          ChangeNotifierProvider<LeaveStore>.value(value: campus.leave),
          ChangeNotifierProvider<AttendanceStore>.value(value: campus.attendance),
          ChangeNotifierProvider<WorkStore>.value(value: campus.work),
          ChangeNotifierProvider<ExamStore>.value(value: campus.exams),
          ChangeNotifierProvider<PollStore>.value(value: campus.polls),
          ChangeNotifierProvider<OutpassStore>.value(value: campus.outpass),
          ChangeNotifierProvider<HostelStore>.value(value: campus.hostel),
          ChangeNotifierProvider<JobStore>.value(value: campus.jobs),
          ChangeNotifierProvider<GateStore>.value(value: campus.gate),
          ChangeNotifierProvider<SafetyStore>.value(value: campus.safety),
          ChangeNotifierProvider<CanteenStore>.value(value: campus.canteen),
          ChangeNotifierProvider<WalletStore>.value(value: campus.wallet),
          ChangeNotifierProvider<FinanceStore>.value(value: campus.finance),
          ChangeNotifierProvider<LibraryStore>.value(value: campus.library),
          ChangeNotifierProvider<TransitStore>.value(value: campus.transit),
          ChangeNotifierProvider<HealthStore>.value(value: campus.health),
          ChangeNotifierProvider<AdmissionStore>.value(value: campus.admissions),
          ChangeNotifierProvider<BoardStore>.value(value: campus.board),
          ChangeNotifierProvider<ChatStore>.value(value: campus.chat),
          ChangeNotifierProvider<PaperStore>.value(value: campus.papers),
          ChangeNotifierProvider<GroveStore>.value(value: campus.grove),
        ],
        child: child,
      );
}
