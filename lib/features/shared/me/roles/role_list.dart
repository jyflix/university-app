import 'dart:async';
import 'dart:math' as math;

import '../../../../core/core.dart';
import 'role_badge.dart';

/// Every role, one below the other: what it is called, what it does, and whose
/// face it has. One tap is enough to be that person.
class RoleList extends StatefulWidget {
  const RoleList({super.key, this.here, this.arrival, this.carried = false});

  /// The role that is signed in, or null. Its row is ticked, and a tap on it goes
  /// back.
  final Role? here;

  /// Brings the rows in, from 0 to 1. When it is null, the list does that by
  /// itself.
  final Animation<double>? arrival;

  /// Whether flowers from another page are flying to the rows. Each one turns
  /// into the badge of its row when it lands.
  final bool carried;

  static const groups = [
    ('Class and home', [Role.student, Role.teacher, Role.guardian]),
    (
      'Around campus',
      [
        Role.cafeteria,
        Role.security,
        Role.warden,
        Role.librarian,
        Role.transport,
        Role.health,
        Role.facilities,
      ],
    ),
    ('In the office', [Role.admin, Role.admissions, Role.accounts]),
  ];

  /// All roles in the order of the list, from top to bottom.
  static final order = [for (final (_, roles) in groups) ...roles];

  static const badge = 52.0, _face = 40.0;

  /// How long each row waits for the one above it, as a share of the whole.
  static const step = .05;

  /// How far row [i] has come in, from 0 to 1, when the whole list is at [t].
  /// From the tenth row on they all come together, as those are mostly below the
  /// edge of the screen.
  static double _turn(int i, double t) =>
      ((t - math.min(i, 9) * step) / (1 - 9 * step)).clamp(0.0, 1.0);

  @override
  State<RoleList> createState() => RoleListState();
}

/// Public, so that the welcome page can ask for the [spotOf] a role, where its
/// flower has to land.
class RoleListState extends State<RoleList> with SingleTickerProviderStateMixin {
  late final _own = AnimationController(vsync: this, duration: const Duration(milliseconds: 760));
  final _badges = {for (final role in Role.values) role: GlobalKey()};
  final _faces = {for (final role in Role.values) role: GlobalKey()};
  bool _begun = false;

  /// The role that was picked, or null. Its face is on the way to the middle of
  /// the screen.
  Role? _picked;

  Animation<double> get _arrival => widget.arrival ?? _own;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_begun) return;
    _begun = true;
    context.calm || widget.arrival != null ? _own.value = 1 : _own.forward();
    afterFrame(this, _look);
  }

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  /// Brings the row of whoever holds the phone, or held it last, into sight.
  void _look() {
    final role = widget.here ?? context.session.last;
    if (role != null && spotOf(role).bottom + 28 > MediaQuery.sizeOf(context).height) {
      unawaited(Scrollable.ensureVisible(_badges[role]!.currentContext!, alignment: .5));
    }
  }

  /// Where the badge of [role] is on the screen.
  Rect spotOf(Role role) => placeOnScreen(_badges[role]!);

  void _pick(Role role) {
    if (role == widget.here) return unawaited(Navigator.of(context).maybePop());
    final from = (flower: spotOf(role), face: placeOnScreen(_faces[role]!));
    setState(() => _picked = role);
    context.switchTo(role, from: from);
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    var i = 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (name, roles) in RoleList.groups) ...[
          _come(
            i,
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 12 : 22, bottom: 5),
              child: Semantics(header: true, child: Text(name, style: T.label.tint(h.inkSoft))),
            ),
            _slide,
          ),
          for (final role in roles) _row(context, i++, role),
        ],
      ],
    );
  }

  /// Brings in one part of row [i].
  Widget _come(int i, Widget part, Widget Function(double t, Widget part) draw) => AnimatedBuilder(
    animation: _arrival,
    child: part,
    builder: (_, part) => draw(RoleList._turn(i, _arrival.value), part!),
  );

  static Widget _slide(double t, Widget part) => Opacity(
    opacity: Curves.easeOut.transform(math.min(1, t * 2)),
    child: Transform.translate(
      offset: Offset(26 * (1 - Moves.spring.transform(t)), 0),
      child: part,
    ),
  );

  Widget _row(BuildContext context, int i, Role role) {
    final h = context.hues, person = context.campus.people.persona(role);
    final here = role == widget.here, tone = Hues.of(role, Theme.brightnessOf(context)).bloom;
    final list = Scrollable.maybeOf(context)?.position, calm = context.calm;
    // The petals sway a little, and roll as the list is scrolled.
    double petals(double time) => calm
        ? 0
        : math.sin(time * .9 + i * 1.7) * .07 +
              (list != null && list.hasPixels ? list.pixels * .006 : 0);

    final words = _come(
      i,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(role.label, style: T.lead.size(18).weight(700).tint(h.ink)),
          const SizedBox(height: 1),
          EvenText(role.line, style: T.small.size(14).tint(h.inkSoft)),
        ],
      ),
      _slide,
    );
    final face = SizedBox.square(
      key: _faces[role],
      dimension: RoleList._face,
      child: role == _picked
          ? null
          : _come(
              i,
              Stack(
                clipBehavior: Clip.none,
                children: [
                  FaceAvatar.of(person, size: RoleList._face),
                  if (here) const Positioned(right: -5, bottom: -4, child: _Tick()),
                ],
              ),
              (t, face) => Transform.scale(
                scale: Moves.bouncy.transform(((t - .2) / .8).clamp(0, 1)),
                child: face,
              ),
            ),
    );
    return Press.builder(
      onTap: () => _pick(role),
      give: .985,
      selected: widget.here == null ? null : here,
      label: '${role.label}, ${person.styled}. ${role.line}',
      builder: (context, pressed) => ExcludeSemantics(
        child: CustomPaint(
          painter: _Warmth(tone, here ? 1 : pressed, h.dark ? .22 : .13),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                SizedBox.square(
                  key: _badges[role],
                  dimension: RoleList.badge,
                  child: _come(
                    i,
                    Transform.rotate(
                      angle: pressed * -.5,
                      child: RoleBadge(role, size: RoleList.badge, turn: petals, also: list),
                    ),
                    widget.carried
                        ? (t, badge) => Opacity(opacity: t > .3 ? 1 : 0, child: badge)
                        : (t, badge) => Transform.scale(
                            scale: Moves.bouncy.transform(t),
                            child: Transform.rotate(angle: 1.6 * (t - 1), child: badge),
                          ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(child: words),
                const SizedBox(width: 12),
                face,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The colour of a role, spreading over its row from the flower.
class _Warmth extends CustomPainter {
  _Warmth(this.color, this.t, this.strength);
  final Color color;
  final double t;
  final double strength;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0) return;
    // A little wider than the row, so that its contents keep their distance
    // from the edge of the colour.
    final room = Rect.fromLTRB(-10, 0, size.width + 10, size.height);
    canvas
      ..save()
      ..clipPath(Corners.soft(20).getOuterPath(room))
      ..drawCircle(
        Offset(RoleList.badge / 2, size.height / 2),
        (size.width + 20) * t,
        Paint()..color = color.withValues(alpha: strength),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_Warmth old) => old.t != t || old.color != color || old.strength != strength;
}

/// The check mark on the row of the role that is signed in.
class _Tick extends StatelessWidget {
  const _Tick();

  @override
  Widget build(BuildContext context) => Container(
    width: 20,
    height: 20,
    decoration: BoxDecoration(
      color: context.hues.good,
      shape: BoxShape.circle,
      border: Border.all(color: context.hues.ground, width: 2),
    ),
    child: Icon(
      Icons.check_rounded,
      size: 13,
      color: context.hues.dark ? context.hues.ground : Colors.white,
    ),
  );
}
