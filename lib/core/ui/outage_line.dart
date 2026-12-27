import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../campus/link.dart';
import '../campus/outages.dart';
import '../design/theme.dart';
import '../fmt.dart';
import 'links.dart';
import 'rows.dart';

extension SupplyIcon on Supply {
  IconData get icon => switch (this) {
    Supply.water => Icons.water_drop_rounded,
    Supply.power => Icons.bolt_rounded,
    Supply.wifi => Icons.wifi_rounded,
  };
}

/// What is switched off in a building, for whoever lives or works there. It is
/// nothing at all while everything runs.
class OutageLine extends StatelessWidget {
  const OutageLine(this.placeId, {super.key});
  final String placeId;

  @override
  Widget build(BuildContext context) {
    context.watchNow();
    final h = context.hues;
    final off = context.watch<OutageStore>().offAt(placeId).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final o in off)
          CampusRow(
            leading: GlyphDisc(o.supply.icon, fill: h.warnWash, ink: h.warn),
            title: '${o.supply.gone} until ${Fmt.time(o.until)}',
            sub: o.why,
            onTap: o.noticeId == null
                ? null
                : () => context.openLink(AppLink(LinkKind.notice, o.noticeId)),
            rule: o != off.last,
          ),
      ],
    );
  }
}
