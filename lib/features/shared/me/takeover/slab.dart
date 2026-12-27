import 'dart:math' as math;

import '../../../../core/core.dart';
import '../solid_button.dart';
import 'bell.dart';
import 'fit_words.dart';
import 'safe_field.dart';

/// The colours of the slab, the sheet that covers the app in an emergency: two
/// reds, and the green for when it is over. They are the same by day and by
/// night.
const slabRed = Color(0xFFC4231A);
const slabDeep = Color(0xFF6E0F0C);
const slabClear = Color(0xFF12613F);

/// What the slab shows before you have answered: the message, who sent it, and
/// the two answers.
class AlarmFace extends StatelessWidget {
  const AlarmFace({super.key, required this.emergency, required this.onSafe, required this.onHelp});
  final Emergency emergency;
  final VoidCallback onSafe;
  final VoidCallback onHelp;

  @override
  Widget build(BuildContext context) {
    final by = context.campus.people.byId(emergency.byId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: AlarmBell(
            size: MediaQuery.sizeOf(context).height < 740 ? 84 : 124,
            ink: Colors.white,
            shade: slabDeep,
          ),
        ),
        const SizedBox(height: 14),
        Expanded(
          child: Semantics(header: true, child: FitWords(emergency.message, ink: Colors.white)),
        ),
        const SizedBox(height: 14),
        _From(by, emergency),
        const SizedBox(height: 18),
        // The slab is the same red by day and by night, so its slider is too.
        Theme(
          data: campusTheme(context.me.role, Brightness.light),
          child: SlideToAct(
            label: 'I am safe',
            color: slabDeep,
            ink: Colors.white,
            onDone: onSafe,
            reset: false,
          ),
        ),
        const SizedBox(height: 8),
        Press(
          onTap: onHelp,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            alignment: Alignment.center,
            child: Text('I need help', style: T.label.size(16.5).tint(Colors.white)),
          ),
        ),
      ],
    );
  }
}

class _From extends StatelessWidget {
  const _From(this.by, this.emergency);
  final Person by;
  final Emergency emergency;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Row(
      children: [
        FaceAvatar.of(by, size: 48),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(by.styled, style: T.lead.tint(Colors.white)),
              const SizedBox(height: 1),
              Text('${by.title}, ${Fmt.time(emergency.at)}', style: T.small.tint(Colors.white)),
            ],
          ),
        ),
      ],
    ),
  );
}

/// What the slab shows after you have answered: how many are safe, with a
/// flower for everybody. Whoever sent the message ends the emergency here.
class SafeFace extends StatelessWidget {
  const SafeFace({
    super.key,
    required this.emergency,
    required this.count,
    required this.onAside,
    required this.onStandDown,
  });
  final Emergency emergency;
  final int count;
  final VoidCallback onAside;

  /// Ends the emergency. Null for everybody but the sender.
  final VoidCallback? onStandDown;

  @override
  Widget build(BuildContext context) {
    final people = context.campus.people, all = people.all.length;
    final ward = people.find(context.me.wardId);
    final own = switch (ward) {
      _ when onStandDown != null => '',
      final w? =>
        emergency.safe.contains(w.id)
            ? '. ${w.first} is one of them'
            : '. ${w.first} has not answered yet',
      _ => ', and you are one of them',
    };
    final short = MediaQuery.sizeOf(context).height < 740;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          label: '$count of $all people are safe$own',
          child: ExcludeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.1,
                  child: RollingNumber(
                    count,
                    fromZero: true,
                    style: T
                        .style(
                          short ? 96 : 132,
                          780,
                          width: 84,
                          height: .9,
                          track: -3,
                          tabular: true,
                        )
                        .tint(Colors.white),
                  ),
                ),
                const SizedBox(height: 4),
                Text('of $all people are safe$own', style: T.title.tint(Colors.white)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        Expanded(
          child: SafeField(safe: emergency.safe, me: context.me.id),
        ),
        const SizedBox(height: 18),
        Text(
          emergency.message,
          maxLines: 5,
          overflow: TextOverflow.ellipsis,
          style: T.body.size(short ? 15 : 16).tint(Colors.white),
        ),
        const SizedBox(height: 16),
        if (onStandDown case final end?) ...[
          HoldButton(
            label: 'Tell everyone it is over',
            color: Colors.white,
            ink: slabDeep,
            onDone: end,
          ),
          const SizedBox(height: 8),
          Press(
            onTap: onAside,
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              alignment: Alignment.center,
              child: Text('Put it aside', style: T.label.size(16.5).tint(Colors.white)),
            ),
          ),
        ] else
          SolidButton(
            'Put it aside',
            icon: Icons.vertical_align_top_rounded,
            fill: Colors.white,
            ink: slabDeep,
            onTap: onAside,
          ),
      ],
    );
  }
}

/// What the slab shows when the emergency is over, just before it leaves.
class ClearFace extends StatelessWidget {
  const ClearFace({super.key, required this.small});

  /// Whether only the bar is on the screen, which has room for a single line.
  final bool small;

  @override
  Widget build(BuildContext context) {
    const line = 'You can go back to what you were doing.';
    if (small) return const _Said('All clear. $line');
    return Semantics(
      liveRegion: true,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Blossom(
            RoleLook.of(context.me.role).flower,
            size: math.min(190, MediaQuery.sizeOf(context).width * .46),
            sway: true,
          ),
          const SizedBox(height: 26),
          StretchText('All clear', style: T.display.tint(Colors.white)),
          const SizedBox(height: 8),
          Text(line, style: T.title.size(21).tint(Colors.white)),
        ],
      ),
    );
  }
}

class _Said extends StatelessWidget {
  const _Said(this.line);
  final String line;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.1,
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          line,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: T.label.size(15).tint(Colors.white),
        ),
      ),
    ),
  );
}
