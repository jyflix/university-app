import 'dart:math' as math;

import '../../../core/core.dart';

/// The alarm for the whole campus: sends one message to every phone at once,
/// shows who has answered, and takes the message back when it is over.
class BroadcastPage extends StatefulWidget {
  const BroadcastPage({super.key});

  @override
  State<BroadcastPage> createState() => _BroadcastPageState();
}

class _BroadcastPageState extends State<BroadcastPage> {
  final _own = TextEditingController();
  String _message = _ready.first.$3;

  static const _ready = [
    (
      Icons.local_fire_department_rounded,
      'Fire',
      'Fire. Leave the buildings now and gather at Palash Grounds.',
    ),
    (Icons.lock_rounded, 'Stay inside', 'Stay inside, lock the door and keep away from windows.'),
    (Icons.thunderstorm_rounded, 'Storm', 'Storm coming. Go indoors and stay away from the trees.'),
    (
      Icons.no_transfer_rounded,
      'Gate closed',
      'Banyan Gate is closed. Use Palash Gate until we say so.',
    ),
  ];

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  void _send() {
    if (_message.trim().length < 5) {
      say(context, 'Write a few words first', icon: Icons.edit_rounded);
      return;
    }
    context.campus.safety.broadcast(_message.trim(), context.me.id);
  }

  @override
  Widget build(BuildContext context) {
    final live = context.watch<SafetyStore>().emergency;
    final h = context.hues;
    if (live != null) return _Running(live);
    return CampusPage(
      title: 'Ring the alarm',
      lead: 'This covers every screen on campus until you stand down.',
      footer: HoldButton(
        label: 'Hold to ring the alarm',
        icon: Icons.campaign_rounded,
        color: h.bad,
        ink: Hues.on(h.bad),
        hold: const Duration(milliseconds: 1500),
        onDone: _send,
      ),
      children: [
        const SizedBox(height: 4),
        _Preview(_message),
        const SizedBox(height: 22),
        ChoiceWrap<String>(
          options: {for (final (_, name, text) in _ready) text: name},
          icons: {for (final (icon, _, text) in _ready) text: icon},
          isOn: (t) => t == _message,
          onTap: (t) => setState(() {
            _message = t;
            _own.clear();
          }),
        ),
        const SizedBox(height: 18),
        CampusField(
          label: 'Or in your own words',
          controller: _own,
          hint: 'What happened, and what to do',
          lines: 2,
          maxLength: 90,
          onChanged: (v) => setState(() => _message = v.trim().isEmpty ? _ready.first.$3 : v),
        ),
      ],
    );
  }
}

/// How the message will look on people's phones.
class _Preview extends StatelessWidget {
  const _Preview(this.message);
  final String message;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Preview: $message',
    excludeSemantics: true,
    child: SizedBox(
      height: 236,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          for (final s in const [-1.0, 1.0])
            Transform.translate(
              offset: Offset(s * 104, 16),
              child: Transform.rotate(angle: s * .16, child: const _Phone(null, tall: 178)),
            ),
          _Phone(message, tall: 230),
        ],
      ),
    ),
  );
}

class _Phone extends StatelessWidget {
  const _Phone(this.message, {required this.tall});
  final String? message;
  final double tall;

  @override
  Widget build(BuildContext context) => Container(
    width: tall * .62,
    height: tall,
    padding: const EdgeInsets.all(6),
    // On a dark page a black phone would have no edge.
    decoration: ShapeDecoration(
      color: context.hues.dark ? const Color(0xFF514A66) : const Color(0xFF17131F),
      shape: Corners.soft(24),
    ),
    child: Container(
      decoration: ShapeDecoration(
        color: message == null ? const Color(0xFF8E1F18) : const Color(0xFFC4281C),
        shape: Corners.soft(19),
      ),
      padding: const EdgeInsets.fromLTRB(12, 13, 10, 11),
      child: message == null
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.campaign_rounded, color: Color(0xFFFFFFFF), size: 25),
                const SizedBox(height: 7),
                Expanded(
                  child: Text(
                    message!,
                    maxLines: 8,
                    overflow: TextOverflow.ellipsis,
                    textScaler: TextScaler.noScaling,
                    style: T.heading
                        .size(16.5)
                        .copyWith(height: 1.14)
                        .tint(const Color(0xFFFFFFFF)),
                  ),
                ),
                Container(
                  height: 21,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFFFF),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    'I am safe',
                    textScaler: TextScaler.noScaling,
                    style: T.tiny.size(11.5).weight(700).tint(const Color(0xFF8E1F18)),
                  ),
                ),
              ],
            ),
    ),
  );
}

/// Everyone on campus as a dot that turns green once they say they are safe.
class _Running extends StatelessWidget {
  const _Running(this.live);
  final Emergency live;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final people = context.campus.people.all;
    final now = context.watchNow();
    final left = people.length - live.safe.length;
    return CampusPage(
      title: left <= 0 ? 'Everyone is safe' : '${live.safe.length} are safe',
      lead: left <= 0
          ? 'Every phone has answered.'
          : '${Fmt.plural(left, 'phone has', 'phones have')} not answered yet.',
      footer: CampusButton(
        'Stand down',
        icon: Icons.notifications_off_rounded,
        tone: Tone.bad,
        onTap: () async {
          final yes = await confirm(
            context,
            title: 'Is it over?',
            line: 'The message goes away on every phone.',
            yes: 'Stand down',
            no: 'Not yet',
            danger: false,
          );
          if (yes && context.mounted) context.campus.safety.standDown();
        },
      ),
      children: [
        const SizedBox(height: 6),
        Semantics(
          label: '${live.safe.length} of ${people.length} people are safe',
          child: Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              for (final p in people)
                AnimatedContainer(
                  key: ValueKey(p.id),
                  duration: context.motion(Moves.brisk),
                  width: math.max(15, (MediaQuery.sizeOf(context).width - 2 * Gap.page) / 15 - 7),
                  height: 17,
                  decoration: ShapeDecoration(
                    color: live.safe.contains(p.id) ? h.good : h.badWash,
                    shape: Corners.soft(
                      6,
                      BorderSide(color: live.safe.contains(p.id) ? h.good : h.bad, width: 1.4),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Text(live.message, style: T.heading),
        const SizedBox(height: 5),
        Text(
          'On every phone since ${Fmt.time(live.at)}, ${Fmt.ago(live.at, now)}.',
          style: T.body.tint(h.inkSoft),
        ),
      ],
    );
  }
}
