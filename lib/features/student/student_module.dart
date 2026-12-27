import '../../core/core.dart';
import '../shared/requests/beds/bed_form.dart';
import 'errands/errands.dart';
import 'errands/library/library_page.dart';
import 'errands/library/wish_form.dart';
import 'living/living.dart';
import 'living/mess/mess_page.dart';
import 'outpass/outpass_form.dart';
import 'outpass/outpass_page.dart';
import 'study/class/blackboards_page.dart';
import 'study/focus/focus_page.dart';
import 'study/home/exams.dart';
import 'study/study.dart';
import 'today/today_page.dart';

/// Everything the student role adds to the app: the tabs Today, Study and
/// Living, the student's own page for each kind of link, and the actions that
/// the search in the Campus tab can find.
final studentModule = RoleModule(
  tabs: [
    RoleTab(
      label: 'Today',
      icon: Icons.wb_sunny_outlined,
      activeIcon: Icons.wb_sunny_rounded,
      builder: (_) => const TodayPage(),
    ),
    RoleTab(
      label: 'Study',
      icon: Icons.menu_book_outlined,
      activeIcon: Icons.menu_book_rounded,
      builder: (_) => const StudyTab(),
    ),
    RoleTab(
      label: 'Living',
      icon: Icons.bed_outlined,
      activeIcon: Icons.bed_rounded,
      builder: (_) => const LivingTab(),
    ),
  ],
  pageFor: (context, link) => switch (link) {
    AppLink(kind: LinkKind.outpass, :final id?) => OutpassPage(id),
    AppLink(kind: LinkKind.outpass) => const OutpassForm(),
    _ => studyPage(context, link) ?? livingPage(context, link) ?? errandsPage(context, link),
  },
  deeds: [
    Deed(
      'Ask for an outpass',
      icon: Icons.directions_walk_rounded,
      words: 'leave go going out outside home gate pass outing weekend night travel town campus',
      go: (row) => row.pushPaper(const OutpassForm(), paper: Paper.canary),
    ),
    Deed(
      'Order food',
      icon: Icons.lunch_dining_rounded,
      words:
          'hungry eat eating canteen snack lunch breakfast dinner tea chai coffee dosa token menu',
      go: (row) => row.openLink(const AppLink(LinkKind.order)),
    ),
    Deed(
      'See what the mess cooks',
      icon: Icons.rice_bowl_rounded,
      words: 'mess food breakfast lunch tea dinner eat skip meal today',
      go: (row) => row.push(const MessPage()),
    ),
    Deed(
      'Find my bus',
      icon: Icons.directions_bus_rounded,
      words: 'bus shuttle ride town station route driver seat late',
      go: (row) => row.openLink(const AppLink(LinkKind.trip)),
    ),
    Deed(
      'Grow a tree while I study',
      icon: Icons.park_rounded,
      words: 'focus timer study concentrate quiet grove phone pomodoro',
      go: (row) => row.push(const FocusPage()),
    ),
    Deed(
      'See my week',
      icon: Icons.calendar_view_week_rounded,
      words: 'timetable schedule class classes lecture lab room when next attendance',
      go: (row) => row.openLink(const AppLink(LinkKind.register)),
    ),
    Deed(
      'Look at the blackboards',
      icon: Icons.gesture_rounded,
      words: 'board notes missed absent class lecture slides copy chalk what was taught',
      go: (row) => row.push(const BlackboardsPage()),
    ),
    Deed(
      'Hand in work',
      icon: Icons.assignment_turned_in_rounded,
      words: 'assignment homework submit due deadline upload late',
      go: (row) => row.openLink(const AppLink(LinkKind.work)),
    ),
    Deed(
      'Look at my grades',
      icon: Icons.school_rounded,
      words: 'marks results result grade cgpa sgpa exam score',
      go: (row) => row.openLink(const AppLink(LinkKind.result)),
    ),
    Deed(
      'Show my hall ticket',
      icon: Icons.confirmation_number_rounded,
      words: 'exam exams seat admit card hall',
      go: (row) => row.pushPaper(const HallTicketPage(), paper: Paper.white),
    ),
    Deed(
      'Find a book',
      icon: Icons.menu_book_rounded,
      words: 'library borrow read renew return due shelf reserve seat fine',
      go: (row) => row.openLink(const AppLink(LinkKind.loan)),
    ),
    Deed(
      'Ask the library for a book',
      icon: Icons.library_add_rounded,
      words: 'wish buy get missing order novel title',
      go: (row) => row.pushPaper(const WishForm(then: LibraryPage()), paper: Paper.mint),
    ),
    Deed(
      'Ask for a certificate',
      icon: Icons.workspace_premium_rounded,
      words: 'bonafide transcript paper document letter id card new name correction visa bank loan job',
      go: (row) => row.openLink(const AppLink(LinkKind.paper)),
    ),
    Deed(
      'Ask for another room',
      icon: Icons.bed_rounded,
      words: 'change move roommate hostel bed loud noise swap warden',
      go: (row) => row.pushPaper(const BedForm(), paper: Paper.canary),
    ),
    Deed(
      'Look into my pot',
      icon: Icons.savings_rounded,
      words: 'money wallet balance coins spent spend cash limit',
      go: (row) => row.openLink(const AppLink(LinkKind.wallet)),
    ),
    Deed(
      'See my bills',
      icon: Icons.receipt_long_rounded,
      words: 'fee fees pay payment tuition due bill receipt',
      go: (row) => row.openLink(const AppLink(LinkKind.invoice)),
    ),
  ],
);
