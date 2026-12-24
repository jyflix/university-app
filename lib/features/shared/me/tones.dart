import '../../../core/core.dart';

const _night = Color(0xFF14101B);

/// A page or a band in the colour of [role]: its field by day, its bloom gone
/// deep at night. Text on it is `Hues.on` of the result.
Color roleField(BuildContext context, Role role) {
  final look = RoleLook.of(role);
  return context.hues.dark ? Color.lerp(look.bloom, _night, .6)! : look.field;
}

/// The loudest colour of [role], for a whole wall of it.
Color roleWall(BuildContext context, Role role) {
  final look = RoleLook.of(role);
  return context.hues.dark ? Color.lerp(look.onField, _night, .76)! : look.onField;
}
