import '../../../core/core.dart';

const _night = Color(0xFF14101B);

/// The background for a page or a band in the colour of [role]: its field
/// colour in light mode, a very dark shade of its bloom in dark mode. For the
/// text on it, pass the result to `Hues.on`.
Color roleField(BuildContext context, Role role) {
  final look = RoleLook.of(role);
  return context.hues.dark ? Color.lerp(look.bloom, _night, .6)! : look.field;
}

/// A stronger background than [roleField], for a whole wall in the colour of
/// [role].
Color roleWall(BuildContext context, Role role) {
  final look = RoleLook.of(role);
  return context.hues.dark ? Color.lerp(look.onField, _night, .76)! : look.onField;
}
