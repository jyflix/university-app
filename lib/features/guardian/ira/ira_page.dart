import '../../../core/core.dart';
import '../../shared/requests/visitors/guests.dart';
import '../../shared/requests/visitors/visitor_form.dart';
import '../kite/kite_scene.dart';
import '../kite/ward_day.dart';
import '../records/doctor_page.dart';
import 'day_line.dart';
import 'people_to_ask.dart';
import 'tug.dart';

/// The guardian's first tab: how the student's day is going, without calling.
class IraPage extends StatefulWidget {
  const IraPage({super.key});

  @override
  State<IraPage> createState() => _IraPageState();
}

class _IraPageState extends State<IraPage> {
  final _string = KiteString();

  /// The picture is taller than on most pages, so that the kite's tail has room.
  static const _height = 470.0, _share = .575, _sky = 196.0;

  void _tug() {
    final campus = context.campus;
    final day = WardDay.read(campus, context.ward, campus.clock.now);
    final tug = Tug.read(context, day);
    if (!tug.ready) {
      return say(
        context,
        '${day.ward.first} had one ${Fmt.ago(tug.last!, campus.clock.now)}. Let the string rest.',
        icon: Icons.air_rounded,
      );
    }
    final me = context.me;
    _string.send(() => tug.send(campus, me, day.ward));
  }

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final day = WardDay.watch(context);
    final tug = Tug.watch(context, day);
    final hour = now.hour + now.minute / 60;
    final sky = SkyTone.at(hour, dim: context.hues.dark ? .22 : 0);
    final title = SceneTitle(
      day.line,
      above: '${Fmt.greeting(hour)}, ${context.me.first}',
      below: day.below,
      ink: sky.ink,
      size: MediaQuery.sizeOf(context).height < 740 ? 28 : 34,
    );
    return SceneHome(
      title: day.ward.first,
      height: _height,
      share: _share,
      picture: _sky,
      ink: sky.barInk,
      edge: SceneEdge.flat,
      scene: KiteScene(
        height: SceneHome.heightOf(
          context,
          height: _height,
          share: _share,
          picture: _sky,
          headline: title,
        ),
        day: day,
        hour: hour,
        string: _string,
        headline: title,
        hint: tug.ready,
        onTug: _tug,
      ),
      headline: title,
      children: [
        const _Ride(),
        const _ToSign(),
        const _Visit(),
        _TugLine(day: day, tug: tug, onTug: _tug),
        SectionHead('${day.ward.first}’s day', top: 22),
        DayLine(day.marks),
        const _Health(),
        const SectionHead('Write to'),
        const PeopleToAsk(),
        const SizedBox(height: 18),
        Builder(
          builder: (button) => CampusButton(
            'Visit ${day.ward.first}',
            tone: Tone.quiet,
            icon: Icons.directions_car_filled_rounded,
            onTap: () => button.pushPaper(const VisitorForm(), paper: Paper.lilac),
          ),
        ),
      ],
    );
  }
}

/// The bus the student sits in. It can be followed from here.
class _Ride extends StatelessWidget {
  const _Ride();

  @override
  Widget build(BuildContext context) {
    final trip = context.watch<TransitStore>().rideOf(context.ward.id);
    if (trip == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHead('On the way', top: 22),
        Press(
          onTap: () => context.openLink(AppLink(LinkKind.trip, trip.routeId)),
          give: .98,
          child: RideSlip(trip),
        ),
      ],
    );
  }
}

/// The outpasses that are still open, those that need a signature first.
class _ToSign extends StatelessWidget {
  const _ToSign();

  @override
  Widget build(BuildContext context) {
    final open = context.watch<OutpassStore>().openOf(context.ward.id);
    final sign = [
          for (final p in open)
            if (p.status == PassStatus.requested) p,
        ],
        rest = [
          for (final p in open)
            if (p.status != PassStatus.requested) p,
        ];
    void read(Outpass p) => context.openLink(AppLink(LinkKind.outpass, p.id));
    return GlideColumn(
      children: [
        for (final (part, passes) in [
          if (sign.isNotEmpty) ('Needs your signature', sign),
          if (rest.isNotEmpty) ('Outpass', rest),
        ]) ...[
          SectionHead(
            part,
            top: 22,
            action: passes == sign || sign.isEmpty ? 'All passes' : null,
            onAction: () => context.openLink(const AppLink(LinkKind.outpass)),
          ),
          for (final (i, p) in passes.indexed) ...[
            if (i > 0) const SizedBox(height: 14),
            Press(
              key: ValueKey(p.id),
              onTap: () => read(p),
              give: .98,
              child: SlipHero(
                id: '${LinkKind.outpass}-${p.id}',
                child: OutpassSlip(p, compact: true),
              ),
            ),
            if (i == 0 && passes == sign) ...[
              const SizedBox(height: 12),
              CampusButton('Read and sign', icon: Icons.draw_rounded, onTap: () => read(p)),
            ],
          ],
        ],
      ],
    );
  }
}

/// The pass for a visit that is booked, with the code to show at the gate.
class _Visit extends StatelessWidget {
  const _Visit();

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final me = context.me;
    final v = context
        .watch<GateStore>()
        .visitors
        .where(
          (v) =>
              v.isOf(me) &&
              (v.status == VisitorStatus.expected || v.status == VisitorStatus.inside),
        )
        .firstOrNull;
    if (v == null) return const SizedBox.shrink();
    final link = AppLink(LinkKind.visitor, v.id);
    final inside = v.status == VisitorStatus.inside;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHead('Your visit', top: 22),
        Press(
          onTap: () => context.openLink(link),
          give: .98,
          child: SlipHero(
            id: '${LinkKind.visitor}-${v.id}',
            child: SlipNote(
              paper: Paper.lilac,
              icon: Icons.directions_car_filled_rounded,
              title: inside ? 'You are on campus' : Fmt.dayTime(v.expectedAt, now),
              line: inside
                  ? 'Since ${Fmt.time(v.inAt!)}'
                  : 'Show ${v.code} at ${University.mainGate}',
            ),
          ),
        ),
      ],
    );
  }
}

/// A button that does the same as pulling the kite: it sends the student a
/// short greeting. Beside it stands when the last one arrived.
class _TugLine extends StatelessWidget {
  const _TugLine({required this.day, required this.tug, required this.onTug});
  final WardDay day;
  final Tug tug;
  final VoidCallback onTug;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final name = day.ward.first;
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Row(
        children: [
          Expanded(
            child: Swap(
              child: Text(
                key: ValueKey(tug.ready),
                !tug.ready
                    ? '“${tug.text.replaceAll('.', '')}” reached $name at ${Fmt.time(tug.last!)}.'
                    : tug.night
                    ? 'The kite is down. The lamp on the hill is $name’s.'
                    : 'Pull the kite and let go. $name feels it, no need to answer.',
                style: T.body.tint(h.inkSoft),
              ),
            ),
          ),
          const SizedBox(width: 14),
          CampusButton(
            tug.night ? 'Say good night' : 'Tug the string',
            small: true,
            wide: false,
            tone: Tone.quiet,
            onTap: tug.ready ? onTug : null,
          ),
        ],
      ),
    );
  }
}

/// One line from the health centre.
class _Health extends StatelessWidget {
  const _Health();

  @override
  Widget build(BuildContext context) {
    final h = context.hues, ward = context.ward;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHead('Health'),
        CampusRow(
          leading: SizedBox(
            width: 46,
            child: Center(child: Text(ward.blood ?? '', style: T.figure.size(26).tint(h.ink))),
          ),
          title: healthLine(context.watch<HealthStore>(), ward, context.watchNow()),
          sub: ward.allergies.isEmpty
              ? 'No allergies on file'
              : 'Allergic to ${Fmt.list([for (final a in ward.allergies) a.toLowerCase()])}',
          trailing: Icon(Icons.chevron_right_rounded, color: h.inkFaint),
          onTap: () => context.openLink(const AppLink(LinkKind.visit)),
          rule: false,
        ),
      ],
    );
  }
}
