import '../../../../core/core.dart';

/// The strip for an open call for help. It lies above everything else on the
/// home screen of those who were told, and of whoever called.
class AlertStrip extends StatelessWidget {
  const AlertStrip({super.key});

  @override
  Widget build(BuildContext context) {
    final safety = context.watch<SafetyStore>();
    final now = context.watchNow();
    final me = context.me, people = context.campus.people;
    final open = [
      for (final a in safety.openAlerts)
        if (a.personId == me.id || safety.helpersOf(a.personId).any((p) => p.id == me.id)) a,
    ];
    final ink = Hues.on(context.hues.bad);
    return GlideColumn(
      children: [
        for (final a in open)
          if ((people.byId(a.personId), people.find(a.responderId)) case (final who, final helper))
            Padding(
              key: ValueKey(a.id),
              padding: const EdgeInsets.only(top: 10),
              child: Press(
                onTap: () => context.openLink(AppLink(LinkKind.alert, a.id)),
                give: .985,
                child: DecoratedBox(
                  decoration: ShapeDecoration(color: context.hues.bad, shape: Corners.soft(20)),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 11, 14, 11),
                    child: Row(
                      children: [
                        FaceAvatar.of(who.id == me.id ? helper ?? who : who, size: 46),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                who.id != me.id
                                    ? 'SOS from ${who.name}'
                                    : (helper == null
                                          ? 'Help is called'
                                          : '${helper.first} is on the way'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: T.lead.weight(700).tint(ink),
                              ),
                              Text(
                                who.id == me.id || helper == null
                                    ? '${a.place}, ${Fmt.ago(a.at, now)}'
                                    : '${a.place}. ${helper.id == me.id ? 'You are' : '${helper.first} is'} on the way',
                                style: T.small.weight(560).tint(ink),
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right_rounded, color: ink),
                      ],
                    ),
                  ),
                ),
              ),
            ),
      ],
    );
  }
}
