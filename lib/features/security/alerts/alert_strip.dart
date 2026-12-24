import '../../../core/core.dart';

/// Somebody needs help. Lies on top of whatever the gate is doing.
class AlertStrip extends StatelessWidget {
  const AlertStrip({super.key});

  @override
  Widget build(BuildContext context) {
    final open = context.watch<SafetyStore>().openAlerts;
    final now = context.watchNow();
    final h = context.hues;
    return Resize(
      child: Column(children: [
        for (final a in open)
          if (context.campus.people.byId(a.personId) case final who)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Press(
                onTap: () => context.openLink(AppLink(LinkKind.alert, a.id)),
                give: .985,
                child: DecoratedBox(
                  decoration: ShapeDecoration(color: h.bad, shape: Corners.soft(20)),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 11, 14, 11),
                    child: Row(children: [
                      FaceAvatar.of(who, size: 46),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('SOS from ${who.name}', maxLines: 1, overflow: TextOverflow.ellipsis, style: T.lead.weight(700).tint(Hues.on(h.bad))),
                          Text('${a.place}, ${Fmt.ago(a.at, now)}${a.status == AlertStatus.responding ? '. Help is on the way' : ''}', style: T.small.weight(560).tint(Hues.on(h.bad))),
                        ]),
                      ),
                      Icon(Icons.chevron_right_rounded, color: Hues.on(h.bad)),
                    ]),
                  ),
                ),
              ),
            ),
      ]),
    );
  }
}
