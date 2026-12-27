import '../../../core/core.dart';
import '../kitchen/kitchen_light.dart';
import 'customer_scene.dart';
import 'token_paper.dart';

/// Somebody has paid at the counter. Their token prints, they get the number,
/// and the rest of the paper goes on the rail.
class TokenPage extends StatefulWidget {
  const TokenPage(this.id, {super.key});
  final String id;

  @override
  State<TokenPage> createState() => _TokenPageState();
}

class _TokenPageState extends State<TokenPage> {
  final _scene = GlobalKey<CustomerSceneState>();
  final _paper = GlobalKey<TokenPaperState>();
  bool _out = false, _loose = false, _given = false, _leaving = false;

  /// Hands the number over first, if that has not been done.
  Future<void> _clip() async {
    if (_leaving) return;
    _leaving = true;
    await _paper.currentState!.give();
    await _paper.currentState?.lift();
    // Whoever went back in the meantime is on the rail already.
    if (mounted && ModalRoute.of(context)!.isCurrent) Navigator.of(context).pop();
  }

  /// What the customer wants to know once they have their number.
  static String _turn(int before, String? name) => switch (before) {
    0 => '${name == null ? 'Theirs' : '$name’s'} is next.',
    1 => 'There is one order before ${name == null ? 'theirs' : '$name’s'}.',
    _ => 'There are $before orders before ${name == null ? 'theirs' : '$name’s'}.',
  };

  @override
  Widget build(BuildContext context) {
    final canteen = context.watch<CanteenStore>();
    final now = context.watchNow();
    final o = canteen.order(widget.id);
    final who = context.campus.people.find(o.personId);
    final light = KitchenLight(now.hour + now.minute / 60, dark: context.hues.dark);
    final before = canteen.rail
        .where(
          (r) => r.status != OrderStatus.ready && r.id != o.id && !r.placedAt.isAfter(o.placedAt),
        )
        .length;
    // On a short screen the paper needs the room more than the words do.
    final short =
        MediaQuery.sizeOf(context).height < 720 || MediaQuery.textScalerOf(context).scale(10) > 12;
    final headline = SceneTitle(
      'Token ${o.token}',
      above: short ? null : '${Fmt.rupees(o.total)} paid',
      below: switch ((_given, _out)) {
        (true, _) => _turn(before, who?.first),
        (_, true) => 'Pull the stub off for ${who?.first ?? 'them'}.',
        _ => 'It is still printing.',
      },
      ink: light.ink,
      oneLine: true,
    );
    return ScenePage(
      title: 'Token ${o.token}',
      height: 420,
      share: .5,
      picture: short ? 150 : 190,
      ink: light.ink,
      edge: SceneEdge.flat,
      headline: headline,
      scene: (context, clear) => CustomerScene(
        key: _scene,
        clear: clear,
        light: light,
        face: who?.face ?? Face.seeded(o.token * 13),
        name: who?.name ?? 'The customer',
        token: o.token,
        reaching: _loose,
        given: _given,
        printing: !_out,
      ),
      footer: CampusButton(
        'Clip it on the rail',
        icon: Icons.attach_file_rounded,
        busy: !_out,
        onTap: _clip,
      ),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 372),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TokenPaper(
                o,
                key: _paper,
                short: short,
                hand: () => _scene.currentState!.hand,
                onPrinted: () => setState(() => _out = true),
                onLoose: () => setState(() => _loose = true),
                onGiven: () => setState(() => _given = true),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
