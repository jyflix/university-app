import 'dart:math' as math;

import '../../../core/core.dart';
import '../../shared/applicants/plant_brush.dart';
import '../../shared/applicants/plant_look.dart';
import '../../shared/applicants/words.dart';
import '../pulse/clock/room_light.dart';
import '../pulse/clock/room_paint.dart';
import '../pulse/clock/train.dart';

/// One applicant's file, for the registrar to read. At the top, a plant on the
/// sill of the clock room shows how far the application has come.
class ApplicantPage extends StatelessWidget {
  const ApplicantPage(this.id, {super.key});
  final String id;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AdmissionStore>();
    final now = context.watchNow();
    final a = store.all.where((x) => x.id == id).firstOrNull;
    if (a == null) {
      return const GonePage(
        title: 'Applicant',
        line: 'This file is not in the drawer any more.',
        action: 'See all files',
        link: AppLink(LinkKind.applicant),
      );
    }
    final programme = store.programme(a.programmeId);
    const ink = Color(0xFFFFF4E2);
    return ScenePage(
      title: a.name,
      ink: ink,
      edge: SceneEdge.flat,
      height: 380,
      share: .46,
      headline: SceneTitle(
        a.name,
        above: programme.name,
        below: a.stage == Stage.enrolled ? 'Enrolled as ${a.admissionNo}.' : a.line(now),
        ink: ink,
      ),
      scene: (context, clear) => _Sill(a, clear: clear, hour: now.hour + now.minute / 60),
      children: [
        const SizedBox(height: 22),
        Slip(
          paper: Paper.buff,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SlipHead(title: 'Applicant file', number: a.fileNo, issuer: 'Admissions office'),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FaceAvatar(a.face, seed: stableHash(a.id), size: 72, radius: 6),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SlipField('Programme', programme.name, strong: true),
                        const SizedBox(height: 8),
                        SlipField('From', a.city),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: SlipField(
                      'Entrance score',
                      a.score == 0 ? 'Not known yet' : '${a.score} of 100',
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(child: SlipField('Found us through', a.source)),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'Papers, ${a.papersIn} of ${a.papers.length}',
                style: T.label.tint(Hues.slipInk),
              ),
              const SizedBox(height: 4),
              for (final MapEntry(key: paper, value: there) in a.papers.entries)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Icon(
                        there ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                        size: 20,
                        color: there ? const Color(0xFF1C6B3A) : Hues.slipInkSoft,
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          paper,
                          style: T.body.tint(there ? Hues.slipInk : Hues.slipInkSoft),
                        ),
                      ),
                      if (!there) Text('Missing', style: T.small.tint(Hues.slipInkSoft)),
                    ],
                  ),
                ),
              for (final n in a.notes)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: SlipField(Fmt.dayMonth(n.at), n.text, maxLines: 4),
                ),
            ],
          ),
        ),
        const SectionHead('Where it stands'),
        Trail(_steps(context, store, a, now)),
        if (!a.withdrawn && a.stage != Stage.enrolled) ...[
          const SizedBox(height: 20),
          Handoff(
            to: Role.admissions,
            doing: 'to move the file on',
            link: AppLink(LinkKind.applicant, a.id),
          ),
        ],
      ],
    );
  }

  static List<TrailStep> _steps(
    BuildContext context,
    AdmissionStore store,
    Applicant a,
    DateTime now,
  ) {
    final tashi = context.campus.people.persona(Role.admissions);
    final sit = a.interviewAt;
    bool past(Stage s) => a.stage.index >= s.index;
    return [
      TrailStep(
        'Asked about ${store.programme(a.programmeId).short}',
        sub: '${Fmt.day(a.since, now)}, ${Fmt.inside(a.source)}',
        done: true,
        icon: Icons.waving_hand_rounded,
      ),
      TrailStep(
        'Applied',
        sub: past(Stage.applied)
            ? '${a.papersIn} of ${a.papers.length} papers are in'
            : 'Has not sent the form yet',
        done: past(Stage.applied),
        icon: Icons.edit_document,
      ),
      TrailStep(
        'Papers checked',
        sub: past(Stage.verified)
            ? 'All of them are in order'
            : (store.blocker(a) ?? 'The counter looks at them next'),
        done: past(Stage.verified),
        who: tashi,
      ),
      TrailStep(
        'Interview',
        sub: sit == null ? 'No time yet' : Fmt.dayTimeIn(sit, now),
        done: sit != null && !sit.isAfter(now),
        icon: Icons.forum_rounded,
      ),
      TrailStep(
        'Offer',
        sub: past(Stage.offered)
            ? 'Signed by ${tashi.first}, sealed by you'
            : (a.atRegistrar
                  ? 'Signed by ${tashi.first}. It needs your seal'
                  : '${tashi.first} signs it, you seal it'),
        done: past(Stage.offered),
        who: past(Stage.offered) || a.atRegistrar
            ? context.campus.people.persona(Role.admin)
            : tashi,
      ),
      a.withdrawn
          ? TrailStep(
              past(Stage.offered) ? 'Declined' : 'Withdrawn',
              sub: 'They will not join this year',
              done: true,
              stopped: true,
              icon: Icons.close_rounded,
            )
          : TrailStep(
              'Enrolled',
              sub: a.admissionNo ?? 'Gets a number and a card',
              done: past(Stage.enrolled),
              icon: Icons.school_rounded,
            ),
    ];
  }
}

/// A row of pots, one for each stage. Those still ahead are pale and empty.
class _Sill extends StatelessWidget {
  const _Sill(this.a, {required this.clear, required this.hour});
  final Applicant a;
  final double clear;
  final double hour;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final light = RoomLight(hour, dark: context.hues.dark), look = PlantLook.of(a);
      final plan = TrainPlan(box.biggest, clear, clear);
      return Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(child: CustomPaint(painter: RoomPainter(plan, light, bare: true))),
          LivePaint((canvas, size, time) {
            final shelf = size.height - math.max(34, (size.height - clear) * .16);
            final p = Paint();
            canvas
              ..drawRect(Rect.fromLTRB(0, shelf, size.width, shelf + 12), p..color = light.wood)
              ..drawRect(
                Rect.fromLTRB(0, shelf + 9, size.width, shelf + 12),
                p..color = light.woodDark,
              )
              ..drawRect(
                Rect.fromLTRB(0, shelf + 12, size.width, shelf + 18),
                p..color = const Color(0x33150A1E),
              );
            final step = (size.width - 40) / Stage.values.length, room = shelf - clear;
            // Every plant has to fit under the headline.
            double fits(Stage s, double wide) => math.min(
              step * wide / potWide,
              room / (stemAt(s.level) * look.tall + potTall + 26),
            );
            for (final s in Stage.values) {
              final ahead = s.index > a.stage.index,
                  unit = s == a.stage ? fits(s, .98) : fits(Stage.enrolled, .74);
              canvas
                ..save()
                ..translate(20 + step * (s.index + .5), shelf - potTall * unit)
                ..drawOval(
                  Rect.fromCenter(
                    center: Offset(2, potTall * unit),
                    width: potWide * unit * .8,
                    height: unit * 5,
                  ),
                  p..color = const Color(0x3D150A1E),
                );
              if (!ahead) {
                paintPlant(
                  canvas,
                  look,
                  s.level,
                  unit: unit,
                  droop: a.withdrawn ? 1 : 0,
                  bend: math.sin(time * .9 + s.index) * .05,
                  light: light.on,
                );
              }
              paintPot(
                canvas,
                look,
                unit: unit,
                light: ahead ? (c) => light.on(c).withValues(alpha: .3) : light.on,
              );
              canvas.restore();
            }
          }, of: (a.id, a.stage, a.withdrawn, light, clear, box.biggest)),
        ],
      );
    },
  );
}
