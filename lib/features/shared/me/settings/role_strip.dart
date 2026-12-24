import '../../../../core/core.dart';

/// The thirteen flowers in a row. Tap one and it grows until it covers the
/// screen, and you are that person.
class RoleStrip extends StatefulWidget {
  const RoleStrip({super.key});

  @override
  State<RoleStrip> createState() => _RoleStripState();
}

class _RoleStripState extends State<RoleStrip> {
  static const _wide = 88.0;
  late final _scroll = ScrollController(initialScrollOffset: (context.me.role.index * _wide - 130).clamp(0, Role.values.length * _wide));

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _go(BuildContext flower, Role role) {
    final travel = LinkScope.maybeOf(context)?.travel;
    if (travel == null) return context.switchTo(role);
    final box = flower.findRenderObject()! as RenderBox;
    travel(role, from: box.localToGlobal(box.size.center(Offset.zero)), radius: box.size.width / 2);
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final me = context.me.role;
    final people = context.campus.people;
    return SingleChildScrollView(
      controller: _scroll,
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final role in Role.values)
          Builder(
            builder: (context) {
              final mine = role == me;
              final spot = GlobalObjectKey((this, role));
              return Press(
                onTap: mine ? null : () => _go(spot.currentContext!, role),
                give: .9,
                selected: mine,
                hint: mine ? null : 'Become ${people.persona(role).first}',
                child: SizedBox(
                  width: _wide,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(children: [
                      SizedBox(height: 70, child: Center(child: Blossom(RoleLook.of(role).flower, key: spot, size: mine ? 70 : 58, sway: mine))),
                      const SizedBox(height: 6),
                      FittedBox(fit: BoxFit.scaleDown, child: Text(role.label, style: T.label.weight(mine ? 740 : 600).tint(mine ? h.bloomText : h.ink))),
                      const SizedBox(height: 1),
                      Text(mine ? 'You' : people.persona(role).first, style: T.tiny.tint(h.inkSoft)),
                    ]),
                  ),
                ),
              );
            },
          ),
      ]),
    );
  }
}
