import '../../../../core/core.dart';
import '../room/room_look.dart';
import '../room/room_scene.dart';
import 'food_part.dart';
import 'home_part.dart';
import 'room_news.dart';

/// The "Living" tab: the painted room on top, and below it the canteen, the mess,
/// the money and what concerns the room.
class LivingHome extends StatefulWidget {
  const LivingHome({super.key});

  @override
  State<LivingHome> createState() => _LivingHomeState();
}

class _LivingHomeState extends State<LivingHome> {
  static const _height = 455.0;
  final _room = GlobalKey<RoomSceneState>();
  final _scroll = PageScroll();
  bool _lamp = true;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _open(RoomThing thing) {
    final campus = context.campus;
    final id = context.me.id;
    final loans = campus.library.openLoansOf(id)..sort((a, b) => a.dueAt.compareTo(b.dueAt));
    context.openLink(switch (thing) {
      RoomThing.fan => AppLink(LinkKind.job, openRepair(campus.jobs, context.me)?.id),
      RoomThing.gullak => const AppLink(LinkKind.wallet),
      RoomThing.tiffin => AppLink(LinkKind.order, campus.canteen.liveOrderOf(id)?.id),
      RoomThing.books => AppLink(LinkKind.loan, loans.firstOrNull?.id),
      RoomThing.bill => AppLink(LinkKind.invoice, campus.finance.dueFor(id).firstOrNull?.id),
      RoomThing.parcel => AppLink(
        LinkKind.parcel,
        campus.gate.parcelsFor(id).where((p) => p.waiting).firstOrNull?.id,
      ),
      RoomThing.roommate => chatWith(context, roommateOf(context)!),
    });
  }

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final look = lookAtRoom(context, now);
    final news = newsOf(context, now);
    final ink = RoomLight(look.hour, dark: look.dark, lamp: _lamp && look.power ? 1 : 0).ink;
    final headline = SceneTitle(
      news.line,
      above: 'Room ${context.me.room}',
      below: news.below,
      ink: ink,
      oneLine: true,
    );
    final plan = RoomPlan(
      Size(
        MediaQuery.sizeOf(context).width,
        SceneHome.heightOf(context, height: _height, headline: headline),
      ),
      MediaQuery.paddingOf(context).top,
    );
    return Stack(
      children: [
        SceneHome(
          title: 'Living',
          height: _height,
          edge: SceneEdge.flat,
          ink: ink,
          controller: _scroll,
          // When the headline gets longer, the furniture moves down smoothly.
          scene: TweenAnimationBuilder<double>(
            tween: Tween(end: SceneTitle.clearOf(context, headline)),
            duration: context.motion(Moves.brisk),
            curve: Moves.ease,
            builder: (context, clear, _) => RoomScene(
              key: _room,
              look: look,
              clear: clear,
              lamp: _lamp && look.power,
              onLamp: (on) => setState(() => _lamp = on),
              onOpen: _open,
            ),
          ),
          headline: headline,
          children: _below,
        ),
        // The bar at the top takes every touch, so the touch area of the fan lies
        // over the bar for as long as the fan is in view.
        Positioned.fromRect(
          rect: Rect.fromCenter(center: plan.fan, width: plan.fanReach * 2, height: 52),
          child: ListenableBuilder(
            listenable: _scroll,
            builder: (context, child) =>
                _scroll.hasClients && _scroll.offset > 30 ? const SizedBox.shrink() : child!,
            child: Press(
              label: look.fanAiling ? 'Ceiling fan: ${look.tags[RoomThing.fan]}' : 'Ceiling fan',
              hint: look.fanAiling ? 'Opens the repair' : 'Reports a repair',
              onTap: () {
                _room.currentState?.poke(RoomThing.fan);
                _open(RoomThing.fan);
              },
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ],
    );
  }

  /// The parts below the room. The list is constant, so they are not built again
  /// when the lamp is switched.
  static const _below = <Widget>[CanteenPart(), MessPart(), MoneyPart(), RoomPart()];
}
