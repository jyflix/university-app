import 'dart:async';
import 'dart:math' as math;

import '../../../../core/core.dart';

/// Students' and guardians' numbers are only for people who work here.
bool mayReachStudents(Person me) => me.role != Role.student && me.role != Role.guardian;

/// Whom [me] can look up. Guardians are private people, so only staff find
/// them, and a guardian finds no students but their own.
bool mayFind(Person me, Person p) => p.active && p.id != me.id && (p.role != Role.guardian || mayReachStudents(me)) && (p.role != Role.student || me.role != Role.guardian || p.id == me.wardId);

/// Slides up everything there is to know about somebody.
Future<void> showPerson(BuildContext context, Person person) => showCampusSheet(context, title: person.styled, lead: person.title, builder: (_) => _PersonSheet(person));

/// Where somebody can be found at this hour, and the place on the map.
({String line, String? place}) whereabouts(Campus c, Person p) {
  final now = c.clock.now;
  switch (p.role) {
    case Role.teacher:
      final s = c.timetable.teacherNowOrNext(p.id, now);
      if (s == null) return (line: 'No classes this week', place: 'banyan');
      if (s.phase(now) == SessionPhase.live) return (line: 'Teaching in ${s.room} until ${Fmt.time(s.end)}', place: 'banyan');
      return (line: 'Next class ${Fmt.dayTimeIn(s.start, now)}, ${s.room}', place: 'banyan');
    case Role.student:
      final s = c.timetable.nowOrNext(p.section ?? '', now);
      if (s == null || s.phase(now) != SessionPhase.live) return (line: 'Between classes', place: null);
      return (line: 'In class until ${Fmt.time(s.end)}', place: null);
    case Role.guardian:
      return (line: 'Not on campus', place: null);
    case Role.cafeteria:
      return (line: University.canteen, place: 'canteen');
    case Role.security:
      return p.title.contains(University.sideGate) ? (line: University.sideGate, place: null) : (line: University.mainGate, place: 'gate');
    case Role.warden:
      return p.title.contains('Narmada') ? (line: 'Narmada House', place: 'narmada') : (line: University.hostel, place: 'kaveri');
    case Role.librarian:
      return (line: University.library, place: 'library');
    case Role.transport:
      return (line: 'Bus Bay, or on the road', place: 'bus');
    case Role.health:
      return (line: University.clinic, place: 'clinic');
    case Role.facilities:
      return (line: 'Wherever something is broken', place: null);
    case Role.admin || Role.admissions || Role.accounts:
      return (line: 'Clock Tower', place: 'admin');
  }
}

class _PersonSheet extends StatefulWidget {
  const _PersonSheet(this.person);
  final Person person;

  @override
  State<_PersonSheet> createState() => _PersonSheetState();
}

class _PersonSheetState extends State<_PersonSheet> {
  Timer? _ring;

  /// Seconds the call has been up. Null when there is none, 0 while it rings.
  int? _call;

  @override
  void dispose() {
    _ring?.cancel();
    super.dispose();
  }

  void _dial() {
    Buzz.tap(context);
    setState(() => _call = 0);
    _ring = Timer(const Duration(seconds: 3), () {
      if (!mounted) return;
      Buzz.tap(context);
      setState(() => _call = 1);
      _ring = Timer.periodic(const Duration(seconds: 1), (_) => setState(() => _call = _call! + 1));
    });
  }

  void _hangUp() {
    _ring?.cancel();
    Buzz.thud(context);
    setState(() => _call = null);
  }

  void _write() {
    final thread = context.campus.chat.between(context.me.id, widget.person.id);
    final page = Navigator.of(context).context;
    Navigator.of(context).pop();
    page.openLink(AppLink(LinkKind.thread, thread.id));
  }

  void _show(String place) {
    final page = Navigator.of(context).context;
    Navigator.of(context).pop();
    page.openLink(AppLink(LinkKind.map, place));
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final p = widget.person;
    context.watchNow();
    final at = whereabouts(context.campus, p);
    final number = (p.role != Role.student && p.role != Role.guardian) || mayReachStudents(context.me);
    final ringing = _call != null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(
        height: 172,
        child: Stack(alignment: Alignment.center, children: [
          Positioned.fill(child: CustomPaint(painter: _RipplePainter(Ambient.of(context), RoleLook.of(p.role), on: ringing && _call == 0))),
          Blossom(RoleLook.of(p.role).flower, size: 136, bloomIn: true, sway: true),
          FaceAvatar.of(p, size: 86, ring: h.paper),
        ]),
      ),
      const SizedBox(height: 12),
      Swap(
        child: ringing
            ? Column(key: const ValueKey('call'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(_call == 0 ? 'Ringing' : 'Connected, ${_call! ~/ 60}:${(_call! % 60).toString().padLeft(2, '0')}', style: T.lead.size(18)),
                const SizedBox(height: 3),
                Text('This is a pretend call. Nobody’s phone rings.', style: T.body.tint(h.inkSoft)),
                const SizedBox(height: 18),
                CampusButton('Hang up', icon: Icons.call_end_rounded, tone: Tone.bad, onTap: _hangUp),
              ])
            : Column(key: const ValueKey('card'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                CampusRow(
                  leading: SizedBox(width: 30, child: Icon(Icons.place_rounded, color: h.bloomText)),
                  title: at.line,
                  sub: at.place == null ? null : 'Show it on the map',
                  trailing: at.place == null ? null : Icon(Icons.chevron_right_rounded, color: h.inkFaint),
                  onTap: at.place == null ? null : () => _show(at.place!),
                ),
                CampusRow(
                  leading: SizedBox(width: 30, child: Icon(number ? Icons.call_rounded : Icons.lock_rounded, color: h.bloomText)),
                  title: number ? p.phone : 'Number not shown',
                  sub: number ? null : 'Students’ numbers are only for staff. Write instead.',
                  rule: false,
                ),
                const SizedBox(height: 16),
                Row(children: [
                  Expanded(child: CampusButton('Write', icon: Icons.chat_rounded, onTap: _write)),
                  if (number) ...[const SizedBox(width: 10), Expanded(child: CampusButton('Call', icon: Icons.call_rounded, tone: Tone.quiet, onTap: _dial))],
                ]),
              ]),
      ),
    ]);
  }
}

/// Rings spreading out while the phone rings.
class _RipplePainter extends CustomPainter {
  _RipplePainter(this.time, this.look, {required this.on}) : super(repaint: on ? time : null);
  final ValueNotifier<double> time;
  final RoleLook look;
  final bool on;

  @override
  void paint(Canvas canvas, Size size) {
    if (!on) return;
    for (var i = 0; i < 3; i++) {
      final t = (time.value * .55 + i / 3) % 1;
      canvas.drawCircle(
          size.center(Offset.zero),
          60 + t * 26,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1, 5 * (1 - t))
            ..color = look.bloom.withValues(alpha: .5 * (1 - t)));
    }
  }

  @override
  bool shouldRepaint(_RipplePainter old) => old.on != on || old.look != look;
}
