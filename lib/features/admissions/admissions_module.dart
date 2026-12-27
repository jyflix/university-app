import '../../core/core.dart';
import 'counter/counter_page.dart';
import 'counter/enquiry_form.dart';
import 'file/file_page.dart';
import 'files/files_page.dart';
import 'garden/garden_page.dart';

/// The admission desk: a greenhouse where every applicant is a plant, the
/// drawer with their files, and the counter where people wait with a token.
final admissionsModule = RoleModule(
  tabs: [
    RoleTab(
      label: 'Garden',
      icon: Icons.local_florist_outlined,
      activeIcon: Icons.local_florist_rounded,
      builder: (_) => const GardenPage(),
    ),
    RoleTab(
      label: 'Files',
      icon: Icons.folder_outlined,
      activeIcon: Icons.folder_rounded,
      builder: (_) => const FilesPage(),
    ),
    RoleTab(
      label: 'Counter',
      icon: Icons.confirmation_number_outlined,
      activeIcon: Icons.confirmation_number_rounded,
      badge: (context) => context.watch<AdmissionStore>().counter.length,
      builder: (_) => const CounterPage(),
    ),
  ],
  deeds: [
    Deed(
      'Write down a new enquiry',
      icon: Icons.edit_note_rounded,
      words: 'new enquiry applicant seed plant add student ask interested name',
      go: (row) => row.pushPaper(const EnquiryForm(), paper: Paper.buff),
    ),
    Deed(
      'Find an applicant',
      icon: Icons.folder_rounded,
      words:
          'file files folder applicant application name search papers offer enrol admission number',
      go: (row) => row.push(const FilesPage()),
    ),
    Deed(
      'See what is stuck',
      icon: Icons.push_pin_rounded,
      words: 'missing papers interview waiting remind late blocked stuck',
      go: (row) => row.push(const FilesPage(stuck: true)),
    ),
  ],
  pageFor: (context, link) => link.kind != LinkKind.applicant
      ? null
      : (link.id == null ? const FilesPage() : FilePage(link.id!)),
);
