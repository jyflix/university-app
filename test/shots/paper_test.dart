import 'package:campus/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';

/// Pictures of the faces and of everything made of paper.
void main() {
  testWidgets('faces and paper', (tester) async {
    await loadFonts();
    usePhone(tester, size: const Size(1180, 1080), inset: EdgeInsets.zero);
    final campus = Campus(clock: CampusClock.fixed(DateTime(2026, 7, 14, 10, 20)), persist: false)
      ..reset();
    final people = [...campus.people.staff, ...campus.people.students].take(38).toList();
    await tester.pumpWidget(
      RepaintBoundary(
        key: shotKey,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: campusTheme(Role.student, Brightness.light),
          home: Builder(
            builder: (context) => ColoredBox(
              color: context.hues.ground,
              child: DefaultTextStyle(
                style: T.body.tint(context.hues.ink),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          for (final p in people)
                            SizedBox(
                              width: 80,
                              child: Column(
                                children: [
                                  FaceAvatar.of(p, size: 72),
                                  Text(p.first, style: T.tiny, maxLines: 1),
                                ],
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 340,
                            child: Stamped(
                              down: true,
                              at: const Alignment(.9, .15),
                              stamp: const RubberStamp.round(
                                'APPROVED',
                                rim: 'GULMOHAR UNIVERSITY HOSTELS',
                                sub: '24 DEC',
                              ),
                              child: Slip(
                                paper: Paper.canary,
                                bottom: SlipEdge.cut,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const SlipHead(
                                      title: 'Outpass',
                                      number: 'GP-4821',
                                      issuer: 'Kaveri House',
                                    ),
                                    const SizedBox(height: 14),
                                    const SlipField('Name', 'Ira Sen, room 206', strong: true),
                                    const SizedBox(height: 8),
                                    const SlipField(
                                      'Going to',
                                      'Railway station, to pick up my cousin',
                                    ),
                                    const SizedBox(height: 14),
                                    Row(
                                      children: [
                                        Punch(
                                          label: 'Out',
                                          time: '4:20 pm',
                                          through: context.hues.ground,
                                        ),
                                        const SizedBox(width: 20),
                                        Punch(
                                          label: 'In',
                                          time: null,
                                          through: context.hues.ground,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    const Signature('Sunil Sen'),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 24),
                          SizedBox(
                            width: 260,
                            child: Slip(
                              paper: Paper.pink,
                              top: SlipEdge.cut,
                              bottom: SlipEdge.zigzag,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const SlipHead(
                                    title: 'Token',
                                    number: '042',
                                    issuer: 'The Banyan Canteen',
                                  ),
                                  Text('42', style: T.figureLarge.size(92)),
                                  const DottedRule(),
                                  const SizedBox(height: 10),
                                  const Text('2 × Masala dosa'),
                                  const Text('1 × Filter coffee'),
                                  const SizedBox(height: 12),
                                  const BarStrip('TK-042'),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 24),
                          const SizedBox(
                            width: 250,
                            child: Slip(
                              paper: Paper.white,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  CodeSquare('GU-S-14-IRA', size: 170),
                                  SizedBox(height: 18),
                                  RubberStamp(
                                    'PAID',
                                    sub: 'ACCOUNTS OFFICE',
                                    color: Hues.stampRed,
                                    size: 34,
                                  ),
                                  SizedBox(height: 18),
                                  Signature('Kavya Raman'),
                                  Signature('Meera Pillai'),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 24),
                          const Column(
                            children: [
                              RubberStamp('ISSUED', size: 26),
                              SizedBox(height: 26),
                              RubberStamp('SENT BACK', color: Hues.stampRed, size: 22),
                              SizedBox(height: 26),
                              RubberStamp.round('VERIFIED', rim: 'ADMISSIONS OFFICE', size: 100),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await shoot(tester, 'paper', dpr: 1.4);
  });
}
