import 'package:campus/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

class _Forms extends StatelessWidget {
  const _Forms(this.half);
  final int half;
  @override
  Widget build(BuildContext context) {
    final c = context.campus;
    final passes = context.watch<OutpassStore>().all;
    return CampusPage(
      title: 'Forms',
      children: half == 0
          ? [
              OutpassSlip(
                passes.firstWhere(
                  (p) => p.status == PassStatus.returned,
                  orElse: () => passes.first,
                ),
              ),
              const SizedBox(height: 14),
              Hands.outpass(
                context,
                passes.firstWhere(
                  (p) => p.status == PassStatus.consented,
                  orElse: () => passes.first,
                ),
              ),
              const SizedBox(height: 14),
              OutpassSlip(passes.last, compact: true),
              const SizedBox(height: 14),
              Handoff(
                to: Role.guardian,
                doing: 'to sign',
                link: AppLink(LinkKind.outpass, passes.first.id),
              ),
              const SizedBox(height: 14),
              TokenSlip(c.canteen.orders.first),
              const SizedBox(height: 14),
              TokenSlip(c.canteen.rail.last, compact: true, showName: true),
              const SizedBox(height: 14),
              InvoiceSlip(
                c.finance
                    .of(Cast.student)
                    .firstWhere(
                      (i) => i.status == InvoiceStatus.paid,
                      orElse: () => c.finance.all.first,
                    ),
              ),
              const SizedBox(height: 14),
              InvoiceSlip(c.finance.outstanding.first, compact: true, showName: true),
            ]
          : [
              LoanSlip(c.library.openLoansOf(Cast.student).first),
              const SizedBox(height: 14),
              JobSlip(c.jobs.all.first),
              const SizedBox(height: 14),
              JobSlip(
                c.jobs.all.firstWhere((j) => j.doneAt != null, orElse: () => c.jobs.all.last),
                compact: true,
              ),
              const SizedBox(height: 14),
              VisitorSlip(
                c.gate.visitors.firstWhere(
                  (v) => v.status == VisitorStatus.inside,
                  orElse: () => c.gate.visitors.first,
                ),
              ),
              const SizedBox(height: 14),
              VisitorSlip(c.gate.visitors.last, compact: true),
              const SizedBox(height: 14),
              ParcelSlip(c.gate.parcels.first, showCode: true),
              const SizedBox(height: 14),
              LeaveSlip(c.leave.all.first),
              const SizedBox(height: 14),
              PaperSlip(c.papers.all.first),
              const SizedBox(height: 14),
              EventTicket(c.board.events.first, c.people.byId(Cast.student)),
            ],
    );
  }
}

class _Controls extends StatefulWidget {
  const _Controls();
  @override
  State<_Controls> createState() => _ControlsState();
}

class _ControlsState extends State<_Controls> {
  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final people = context.campus.people;
    return CampusPage(
      title: 'Controls',
      lead: 'One line that helps when the title alone is not enough.',
      actions: [RoundButton(Icons.search_rounded, label: 'Search', onTap: () {}, badge: 3)],
      footer: CampusButton('Send to the warden', icon: Icons.send_rounded, onTap: () {}),
      children: [
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: CampusButton('Quiet', tone: Tone.quiet, onTap: () {}),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: CampusButton('Good', tone: Tone.good, onTap: () {}),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: CampusButton('Busy', busy: true, onTap: () {})),
            const SizedBox(width: 10),
            const Expanded(child: CampusButton('Off', onTap: null)),
            const SizedBox(width: 10),
            CampusButton('Small', small: true, wide: false, tone: Tone.bad, onTap: () {}),
          ],
        ),
        const SizedBox(height: 16),
        ChoiceBar(
          options: const {0: 'Today', 1: 'Week', 2: 'Month'},
          value: 1,
          counts: const {0: 4},
          onChanged: (_) {},
        ),
        const SizedBox(height: 14),
        ChoiceWrap(
          options: const {0: 'Water', 1: 'Power', 2: 'Furniture', 3: 'Wi-Fi'},
          icons: const {0: Icons.water_drop_rounded},
          isOn: (i) => i == 1,
          onTap: (_) {},
        ),
        const SizedBox(height: 14),
        const Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            Pill('Plain'),
            Pill('Mine', tone: PillTone.bloom),
            Pill('On time', tone: PillTone.good, icon: Icons.check_rounded),
            Pill('Due today', tone: PillTone.warn),
            Pill('Late', tone: PillTone.bad),
          ],
        ),
        const SectionHead('People', action: 'See all'),
        CampusRow(
          leading: FaceAvatar.of(people.byId(Cast.teacher)),
          title: 'Dr. Kavya Raman',
          sub: 'Associate professor, Computer Science',
          trailing: const Pill('In class', tone: PillTone.bloom),
          onTap: () {},
        ),
        CampusRow(
          leading: const GlyphDisc(Icons.water_drop_rounded),
          title: 'Tap leaking in 304',
          sub: 'Raised 20 min ago',
          trailing: Counter(value: 2, onChanged: (_) {}, small: true),
        ),
        Row(
          children: [
            FaceStack(people.section('CS-2A'), edge: h.ground, more: 4),
            const Spacer(),
            Counter(value: 12, onChanged: (_) {}),
          ],
        ),
        const SizedBox(height: 16),
        const CampusField(label: 'Reason', hint: 'Where are you going, and why?', lines: 2),
        const SizedBox(height: 14),
        DayStrip(
          first: DateTime(2026, 7, 14),
          value: DateTime(2026, 7, 15),
          onChanged: (_) {},
          marks: {DateTime(2026, 7, 17)},
        ),
        TimeWheel(minutes: 16 * 60, onChanged: (_) {}),
        const SizedBox(height: 10),
        HoldButton(
          label: 'Hold to call for help',
          icon: Icons.sos_rounded,
          color: h.bad,
          ink: h.dark ? h.ground : Colors.white,
          onDone: () {},
        ),
        const SizedBox(height: 10),
        SlideToAct(label: 'Slide to open the gate', onDone: () {}),
        const EmptyState(
          title: 'Nothing on the rail',
          line: 'New orders drop in here as soon as they are paid.',
          action: 'Add a walk-in',
        ),
      ],
    );
  }
}

class _Charts extends StatelessWidget {
  const _Charts();
  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final c = context.campus;
    return CampusPage(
      title: 'Charts',
      children: [
        const MeterBar(.82, goal: .75, goalLabel: '75% needed'),
        const SizedBox(height: 14),
        Row(
          children: [
            Ring(.68, child: Text('68%', style: T.figure)),
            const SizedBox(width: 16),
            Ring(
              .42,
              color: h.warn,
              child: Text('42%', style: T.figure),
            ),
          ],
        ),
        const SectionHead('Food wasted this week'),
        Columns(
          values: c.canteen.waste,
          labels: const [
            'Mon',
            'Tue',
            'Wed',
            'Thu',
            'Fri',
            'Sat',
            'Sun',
          ].sublist(0, c.canteen.waste.length),
          format: (v) => '${v.toStringAsFixed(1)} kg',
          goal: 12,
          goalLabel: 'Target 12 kg',
        ),
        const SectionHead('Fees collected'),
        TrendLine(
          values: c.finance.daily,
          labels: [
            for (var i = 0; i < c.finance.daily.length; i++)
              i == 0 ? '1 Jul' : (i == c.finance.daily.length - 1 ? 'Today' : ''),
          ],
          format: (v) => Fmt.rupeesShort(v.round()),
        ),
        const SectionHead('Where everyone is'),
        SplitBar(
          parts: [
            ('In room', 52, h.tone(0)),
            ('On campus', 18, h.tone(1)),
            ('Out', 7, h.tone(2)),
            ('Late', 1, h.tone(3)),
          ],
        ),
        const SectionHead('Attendance, 12 weeks'),
        DayGrid(
          values: c.attendance.dayLog(Cast.student),
          end: DateTime(2026, 7, 14),
          legend: const ('Missed', 'All classes'),
        ),
      ],
    );
  }
}

/// Pictures of the shared widgets: slips and forms, controls, and charts.
void main() {
  const pages = <String, (Widget, double)>{
    'forms_a': (_Forms(0), 2300),
    'forms_b': (_Forms(1), 2500),
    'controls': (_Controls(), 1560),
    'charts': (_Charts(), 1150),
  };
  for (final e in pages.entries) {
    for (final b in Brightness.values) {
      testWidgets('${e.key} ${b.name}', (tester) async {
        await loadFonts();
        usePhone(tester, size: Size(390, e.value.$2));
        final t = testCampus(role: b == Brightness.light ? Role.student : Role.warden);
        await tester.pumpWidget(
          stage(campus: t.campus, session: t.session, brightness: b, child: e.value.$1),
        );
        await settle(tester);
        await shoot(tester, 'kit_${e.key}_${b.name}', dpr: 1.6);
      });
    }
  }
}
