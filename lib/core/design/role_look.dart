import 'dart:ui';

import 'package:material_ui/material_ui.dart' show IconData, Icons;

import '../blossom/blossom_spec.dart';
import '../campus/people.dart';

/// How a role looks: its flower, its colours, and a line about the tree.
class RoleLook {
  const RoleLook({
    required this.flower,
    required this.flowerName,
    required this.why,
    required this.icon,
    required this.bloom,
    required this.bloomText,
    required this.bloomNight,
    required this.field,
    required this.pollen,
    this.darkOnBloom = false,
  });

  final BlossomSpec flower;
  final String flowerName;

  /// Why this flower stands for this role.
  final String why;
  final IconData icon;

  /// Filled controls and anything selected.
  final Color bloom;

  /// The same hue, dark enough to read as text on white.
  final Color bloomText;

  /// The same hue, light enough to read on the night theme.
  final Color bloomNight;

  /// Full-screen background behind the flower in the role picker.
  final Color field;

  /// Second colour for small accents.
  final Color pollen;

  /// True when text on [bloom] must be dark.
  final bool darkOnBloom;

  bool get _nightField => field.computeLuminance() < .3;

  /// Button colour on top of [field].
  Color get onField => _nightField ? bloomNight : bloom;

  /// True when text on [onField] must be dark.
  bool get darkOnField => _nightField || darkOnBloom;

  static RoleLook of(Role role) => _all[role]!;

  static const _all = {
    Role.student: RoleLook(
      flower: Flowers.gulmohar,
      flowerName: 'Gulmohar',
      why: 'Flowers in exam season',
      icon: Icons.backpack_rounded,
      bloom: Color(0xFFDB3515),
      bloomText: Color(0xFFB3260C),
      bloomNight: Color(0xFFFF7A5C),
      field: Color(0xFFFFD9C4),
      pollen: Color(0xFFFFC42E),
    ),
    Role.teacher: RoleLook(
      flower: Flowers.jacaranda,
      flowerName: 'Jacaranda',
      why: 'Carpets the path to every classroom',
      icon: Icons.co_present_rounded,
      bloom: Color(0xFF5B4BC4),
      bloomText: Color(0xFF5242BB),
      bloomNight: Color(0xFFA99CFF),
      field: Color(0xFFDED8FF),
      pollen: Color(0xFFE9A9F0),
    ),
    Role.guardian: RoleLook(
      flower: Flowers.amaltas,
      flowerName: 'Amaltas',
      why: 'Hangs low, always within reach',
      icon: Icons.family_restroom_rounded,
      bloom: Color(0xFFF5B400),
      bloomText: Color(0xFF855600),
      bloomNight: Color(0xFFFFC93C),
      field: Color(0xFF7A4E00),
      pollen: Color(0xFF2E9CCB),
      darkOnBloom: true,
    ),
    Role.cafeteria: RoleLook(
      flower: Flowers.genda,
      flowerName: 'Genda',
      why: 'Never misses a feast',
      icon: Icons.soup_kitchen_rounded,
      bloom: Color(0xFFF2800F),
      bloomText: Color(0xFFA14900),
      bloomNight: Color(0xFFFF9A3D),
      field: Color(0xFFFFE9B8),
      pollen: Color(0xFFC92F2F),
      darkOnBloom: true,
    ),
    Role.security: RoleLook(
      flower: Flowers.aparajita,
      flowerName: 'Aparajita',
      why: 'Its name means undefeated',
      icon: Icons.shield_rounded,
      bloom: Color(0xFF2448C8),
      bloomText: Color(0xFF2245C0),
      bloomNight: Color(0xFF8AA4FF),
      field: Color(0xFFD3DEFF),
      pollen: Color(0xFFF5D94A),
    ),
    Role.warden: RoleLook(
      flower: Flowers.parijat,
      flowerName: 'Parijat',
      why: 'Opens at night, when everyone is in',
      icon: Icons.night_shelter_rounded,
      bloom: Color(0xFF0F6B6B),
      bloomText: Color(0xFF0F6666),
      bloomNight: Color(0xFF5CC9C4),
      field: Color(0xFF0F4F52),
      pollen: Color(0xFFFF8A3D),
    ),
    Role.admin: RoleLook(
      flower: Flowers.kamal,
      flowerName: 'Kamal',
      why: 'Calm on top, roots everywhere',
      icon: Icons.account_balance_rounded,
      bloom: Color(0xFFCB2F6F),
      bloomText: Color(0xFFB2235D),
      bloomNight: Color(0xFFFF85B5),
      field: Color(0xFFFFD9E7),
      pollen: Color(0xFFF2B21E),
    ),
    Role.admissions: RoleLook(
      flower: Flowers.bougainvillea,
      flowerName: 'Bougainvillea',
      why: 'Climbs over every gate',
      icon: Icons.how_to_reg_rounded,
      bloom: Color(0xFFA8178F),
      bloomText: Color(0xFF9C1485),
      bloomNight: Color(0xFFF08ADF),
      field: Color(0xFFDDF2C2),
      pollen: Color(0xFF6FB53A),
    ),
    Role.librarian: RoleLook(
      flower: Flowers.champa,
      flowerName: 'Champa',
      why: 'Still pressed between old pages',
      icon: Icons.local_library_rounded,
      bloom: Color(0xFF2C6E49),
      bloomText: Color(0xFF2A6945),
      bloomNight: Color(0xFF7FCB9D),
      field: Color(0xFF1F5236),
      pollen: Color(0xFFFFC52B),
    ),
    Role.transport: RoleLook(
      flower: Flowers.morningGlory,
      flowerName: 'Morning glory',
      why: 'Opens with the first bus',
      icon: Icons.directions_bus_rounded,
      bloom: Color(0xFF0A79AB),
      bloomText: Color(0xFF086A96),
      bloomNight: Color(0xFF5CC4F0),
      field: Color(0xFF07476B),
      pollen: Color(0xFFFFB627),
    ),
    Role.accounts: RoleLook(
      flower: Flowers.kadamba,
      flowerName: 'Kadamba',
      why: 'Round as a coin',
      icon: Icons.receipt_long_rounded,
      bloom: Color(0xFF93640E),
      bloomText: Color(0xFF7F560B),
      bloomNight: Color(0xFFE3B04B),
      field: Color(0xFF4B3205),
      pollen: Color(0xFFE9A72B),
    ),
    Role.health: RoleLook(
      flower: Flowers.neem,
      flowerName: 'Neem',
      why: 'Bitter, and good for you',
      icon: Icons.medical_services_rounded,
      bloom: Color(0xFF128156),
      bloomText: Color(0xFF0F7049),
      bloomNight: Color(0xFF5FD3A0),
      field: Color(0xFF0F5F3E),
      pollen: Color(0xFFD9C92F),
    ),
    Role.facilities: RoleLook(
      flower: Flowers.nagphani,
      flowerName: 'Nagphani',
      why: 'Thrives where nothing else will',
      icon: Icons.handyman_rounded,
      bloom: Color(0xFF627B1C),
      bloomText: Color(0xFF546B14),
      bloomNight: Color(0xFFB5D05A),
      field: Color(0xFF3D4E10),
      pollen: Color(0xFFFF7A59),
    ),
  };
}
