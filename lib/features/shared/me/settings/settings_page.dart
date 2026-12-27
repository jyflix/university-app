import 'package:flutter/services.dart';

import '../../../../core/core.dart';
import '../ground_edge.dart';
import '../roles/switch_page.dart';
import 'clock_scene.dart';
import 'look_sky.dart';

/// How the campus looks and feels, what time it is there, and who you are.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _scroll = PageScroll();
  final _clock = GlobalKey<ClockSceneState>();
  final _carried = ValueNotifier<double?>(null);

  @override
  void dispose() {
    _scroll.dispose();
    _carried.dispose();
    super.dispose();
  }

  Future<void> _reset() async {
    final sure = await confirm(
      context,
      title: 'Start the day again?',
      line:
          'Every slip, order, message and mark goes back to how the day began. You stay ${context.me.first}.',
      yes: 'Start again',
      no: 'Keep today',
    );
    if (!sure || !mounted) return;
    context.campus.reset();
    say(context, 'A fresh day. Nobody remembers a thing.', icon: Icons.wb_twilight_rounded);
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final media = MediaQuery.of(context);
    final height = (media.size.height * .665).clamp(440.0, 570.0);
    return Scaffold(
      body: Stack(
        children: [
          CustomScrollView(
            controller: _scroll,
            physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
            slivers: [
              SliverToBoxAdapter(
                child: SizedBox(
                  height: height,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: ClipRect(
                          child: ClockScene(key: _clock, height: height, carried: _carried),
                        ),
                      ),
                      const GroundEdge(),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(child: _Hours(onPick: (hour) => _clock.currentState?.goTo(hour))),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(Gap.page, 18, Gap.page, media.padding.bottom + 32),
                sliver: SliverList.list(
                  children: [
                    const _You(),
                    const _Preferences(),
                    const SectionHead('This campus'),
                    CampusRow(
                      leading: const GlyphDisc(Icons.wb_twilight_rounded),
                      title: 'Start the day again',
                      sub: 'Everything goes back to how the day began',
                      onTap: _reset,
                    ),
                    CampusRow(
                      leading: const GlyphDisc(Icons.sos_rounded),
                      title: 'Get help',
                      sub: 'Alert the gate and the warden',
                      onTap: () => context.openLink(const AppLink(LinkKind.sos)),
                      rule: false,
                    ),
                    const SizedBox(height: 18),
                    Text(
                      '${University.name} is made up, and so is everyone in it. Nothing you do here leaves this phone, and every new day starts afresh.',
                      style: T.body.tint(h.inkSoft),
                    ),
                  ],
                ),
              ),
            ],
          ),
          _Bar(scroll: _scroll, height: height, carried: _carried),
        ],
      ),
    );
  }
}

/// The bar at the top: the way back, and the name of the page once the scene
/// has scrolled away.
class _Bar extends StatelessWidget {
  const _Bar({required this.scroll, required this.height, required this.carried});
  final ScrollController scroll;
  final double height;

  /// The hour in the scene while it is not yet the hour of the campus, otherwise
  /// null.
  final ValueNotifier<double?> carried;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final pad = MediaQuery.paddingOf(context).top;
    final now = context.watchNow();
    return AnimatedBuilder(
      animation: Listenable.merge([scroll, carried]),
      builder: (context, _) {
        final sky = SkyTone.at(carried.value ?? now.hour + now.minute / 60, dim: h.dark ? .22 : 0);
        final t = (((scroll.hasClients ? scroll.offset : 0) - (height - pad - 90)) / 26).clamp(
          0.0,
          1.0,
        );
        final ink = Color.lerp(sky.barInk, h.ink, t)!;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: overlayFor(onDark: ink.computeLuminance() > .5),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: h.ground.withValues(alpha: t),
              border: Border(
                bottom: BorderSide(color: h.line.withValues(alpha: t)),
              ),
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(14, pad + 6, 14, 6),
              child: Row(
                children: [
                  RoundButton(
                    Icons.arrow_back_rounded,
                    label: 'Back',
                    onTap: () => Navigator.of(context).maybePop(),
                    fill: Color.lerp(sky.barInk.withValues(alpha: .14), Colors.transparent, t),
                    ink: ink,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Opacity(
                      opacity: t,
                      child: Text('Settings', style: T.heading.tint(h.ink)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A few hours worth seeing, one tap away, and the way back to real time.
class _Hours extends StatelessWidget {
  const _Hours({required this.onPick});
  final ValueChanged<double?> onPick;

  static const _picks = [
    ('Sunrise', 6.2),
    ('Lunch', 13.0),
    ('Sunset', 18.3),
    ('Curfew', 21.0),
    ('Midnight', .1),
  ];

  @override
  Widget build(BuildContext context) {
    final home = context.watch<CampusClock>().followsDevice
        ? const SizedBox(height: 46)
        : Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoicePill(
              'Back to phone time',
              icon: Icons.history_rounded,
              on: true,
              onTap: () => onPick(null),
            ),
          );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(Gap.page, 6, Gap.page, 0),
      child: Row(
        children: [
          Resize(alignment: Alignment.center, child: home),
          for (final (name, hour) in _picks)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoicePill(name, on: false, onTap: () => onPick(hour)),
            ),
        ],
      ),
    );
  }
}

class _You extends StatelessWidget {
  const _You();

  @override
  Widget build(BuildContext context) {
    final me = context.me;
    return Column(
      children: [
        CampusRow(
          leading: FaceAvatar.of(me, size: 54),
          title: 'You are ${me.styled}',
          sub: me.title,
          trailing: Icon(Icons.badge_rounded, color: context.hues.bloomText),
          onTap: () => context.openLink(const AppLink(LinkKind.card)),
        ),
        CampusRow(
          leading: const GlyphDisc(Icons.switch_account_rounded),
          title: 'Switch role',
          sub: 'Use the app as somebody else',
          onTap: () => context.push(const SwitchPage()),
        ),
        CampusRow(
          leading: const GlyphDisc(Icons.logout_rounded),
          title: 'Sign out',
          sub: 'Back to the first page',
          onTap: context.signOut,
          rule: false,
        ),
      ],
    );
  }
}

class _Preferences extends StatelessWidget {
  const _Preferences();

  @override
  Widget build(BuildContext context) {
    final s = context.watch<Session>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHead('Day or night'),
        LookSky(value: s.look, onChanged: (v) => s.look = v),
        const SectionHead('Feel', top: 20),
        SwitchRow(
          title: 'Calm motion',
          sub: 'Things change without moving about',
          value: s.calm,
          onChanged: (v) => s.calm = v,
        ),
        SwitchRow(
          title: 'Vibration',
          sub: 'Stamps and punches you can feel',
          value: s.haptics,
          onChanged: (v) => s.haptics = v,
        ),
        SwitchRow(
          title: 'Living campus',
          sub: 'Others cook, drive and write back on their own',
          value: s.live,
          onChanged: (v) => s.live = v,
          rule: false,
        ),
      ],
    );
  }
}
