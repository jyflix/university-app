import '../../../core/core.dart';
import '../house/house_look.dart';
import 'roll_call.dart';

/// The sheet for a room that has been counted. The warden can correct a mark
/// there, or reach somebody.
class RoomSheet extends StatelessWidget {
  const RoomSheet(this.no, {super.key});
  final String no;

  @override
  Widget build(BuildContext context) {
    context.watch<HostelStore>();
    final room = sightsOf(context.campus, HouseMood.round).firstWhere((r) => r.no == no);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (room.people.isEmpty)
          Text('Nobody lives here.', style: T.body.tint(context.hues.inkSoft)),
        for (final p in room.people) _Mark(p),
      ],
    );
  }
}

class _Mark extends StatelessWidget {
  const _Mark(this.person);
  final Person person;

  @override
  Widget build(BuildContext context) {
    final hostel = context.campus.hostel, p = person;
    final out = hostel.presenceOf(p.id) == Presence.out;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CampusRow(
            leading: FaceAvatar.of(p, size: 46),
            title: p.name,
            sub: whereIs(context.campus, p),
            trailing: RoundButton(
              Icons.call_rounded,
              label: 'Call ${p.first}',
              onTap: () => context.call(p),
            ),
            rule: false,
            pad: 6,
          ),
          const SizedBox(height: 4),
          if (out)
            Text('Excused tonight. The pass says so.', style: T.body.tint(context.hues.inkSoft))
          else
            ChoiceBar<bool?>(
              options: const {true: 'In the room', false: 'Not in'},
              value: hostel.rollOf(p.id),
              onChanged: (v) {
                if (v == null) return;
                Buzz.tap(context);
                hostel.tick(p.id, present: v);
              },
            ),
        ],
      ),
    );
  }
}
