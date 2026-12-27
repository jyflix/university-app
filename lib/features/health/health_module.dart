import '../../core/core.dart';
import 'files/files_page.dart';
import 'medicines/medicines_page.dart';
import 'queue/queue_page.dart';
import 'visit/visit_page.dart';

/// The doctor's part of the app. Neem House is the campus clinic: a room with
/// a queue outside, the notes, and the medicine shelf.
final healthModule = RoleModule(
  tabs: [
    RoleTab(
      label: 'Queue',
      icon: Icons.event_seat_outlined,
      activeIcon: Icons.event_seat_rounded,
      builder: (_) => const QueuePage(),
      badge: (context) => context.watch<HealthStore>().queue.length,
    ),
    RoleTab(
      label: 'Medicines',
      icon: Icons.medication_outlined,
      activeIcon: Icons.medication_rounded,
      builder: (_) => const MedicinesPage(),
    ),
  ],
  pageFor: (context, link) => switch (link) {
    AppLink(kind: LinkKind.visit, :final id?) => VisitPage(id),
    AppLink(kind: LinkKind.visit) => const QueuePage(),
    _ => null,
  },
  deeds: [
    Deed(
      'Call the next person in',
      icon: Icons.meeting_room_rounded,
      words: 'queue patient token door waiting',
      go: (row) => row.openLink(const AppLink(LinkKind.visit)),
    ),
    Deed(
      'Find someone’s file',
      icon: Icons.folder_shared_rounded,
      words: 'patient record allergy allergic blood group history search walk in emergency fainted take in token',
      go: (row) => row.push(const FilesPage()),
    ),
    Deed(
      'Fill up the medicine shelf',
      icon: Icons.medication_rounded,
      words: 'stock restock low strips tablets jar count',
      go: (row) => row.push(const MedicinesPage()),
    ),
    const Deed(
      'Put a new medicine on the shelf',
      icon: Icons.add_rounded,
      words: 'add stock tablets syrup drops',
      go: addMedicine,
    ),
  ],
);
