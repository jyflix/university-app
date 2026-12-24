import 'package:material_ui/material_ui.dart';

import '../campus/inbox.dart';
import '../slips/slip.dart';

/// The picture and paper colour of each kind of message.
extension InboxGlyphLook on InboxGlyph {
  IconData get icon => switch (this) {
        InboxGlyph.pass => Icons.confirmation_number_rounded,
        InboxGlyph.food => Icons.ramen_dining_rounded,
        InboxGlyph.classes => Icons.school_rounded,
        InboxGlyph.work => Icons.assignment_rounded,
        InboxGlyph.money => Icons.currency_rupee_rounded,
        InboxGlyph.visitor => Icons.badge_rounded,
        InboxGlyph.parcel => Icons.inventory_2_rounded,
        InboxGlyph.alert => Icons.sos_rounded,
        InboxGlyph.job => Icons.build_rounded,
        InboxGlyph.book => Icons.menu_book_rounded,
        InboxGlyph.bus => Icons.directions_bus_rounded,
        InboxGlyph.health => Icons.medical_services_rounded,
        InboxGlyph.notice => Icons.campaign_rounded,
        InboxGlyph.event => Icons.celebration_rounded,
        InboxGlyph.leave => Icons.event_busy_rounded,
        InboxGlyph.paper => Icons.workspace_premium_rounded,
        InboxGlyph.hostel => Icons.night_shelter_rounded,
        InboxGlyph.admission => Icons.how_to_reg_rounded,
      };

  Paper get paper => switch (this) {
        InboxGlyph.pass => Paper.canary,
        InboxGlyph.food => Paper.pink,
        InboxGlyph.book || InboxGlyph.health => Paper.mint,
        InboxGlyph.money => Paper.sky,
        InboxGlyph.job || InboxGlyph.admission || InboxGlyph.leave => Paper.buff,
        InboxGlyph.visitor || InboxGlyph.event || InboxGlyph.parcel => Paper.lilac,
        InboxGlyph.alert => Paper.pink,
        _ => Paper.white,
      };
}
