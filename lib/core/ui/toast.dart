import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../campus/inbox.dart';
import '../campus/link.dart';
import '../campus/people.dart';
import '../design/theme.dart';
import '../design/type.dart';
import '../motion/motion.dart';
import '../motion/press.dart';
import '../slips/slip.dart';
import 'inbox_glyphs.dart';
import 'links.dart';

/// One message on its way to the screen. Without a [body] it is a short
/// confirmation, which makes way as soon as the next one comes.
class _Note {
  _Note({required this.title, this.body, this.icon, this.link, this.tone});
  final String title;
  final String? body;
  final IconData? icon;
  final AppLink? link;
  final Paper? tone;
}

/// Shows short messages as a slip that drops in from the top: whatever arrives
/// in the inbox of [person], and whatever a widget below announces with [say].
class ToastHost extends StatefulWidget {
  const ToastHost({super.key, required this.person, this.onScreen, required this.child});

  /// Whose inbox to listen to. Null while nobody is signed in.
  final Person? person;

  /// Whether a link is what the person is looking at. News about it is marked
  /// as read instead of dropping in.
  final bool Function(AppLink link)? onScreen;
  final Widget child;

  @override
  State<ToastHost> createState() => _ToastHostState();
}

/// Confirms something that just happened: `Sent to Meera Kurup`.
void say(
  BuildContext context,
  String text, {
  IconData icon = Icons.check_rounded,
  Paper paper = Paper.white,
}) => context.findAncestorStateOfType<_ToastHostState>()?._show(
  _Note(title: text, icon: icon, tone: paper),
);

class _ToastHostState extends State<ToastHost> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 640),
    reverseDuration: const Duration(milliseconds: 200),
  );
  final _waiting = <_Note>[];
  StreamSubscription<InboxItem>? _sub;
  _Note? _now;
  Timer? _timer;

  /// Whether the slip is on its way out. A second call must not send it away
  /// again, or it would take the next slip along.
  bool _leaves = false;

  /// How far a finger has moved the slip, and whether it still holds it.
  double _drag = 0;
  bool _held = false;

  @override
  void initState() {
    super.initState();
    _listen();
  }

  @override
  void didUpdateWidget(ToastHost old) {
    super.didUpdateWidget(old);
    if (old.person?.id != widget.person?.id) {
      _sub?.cancel();
      _waiting.clear();
      _hide();
      _listen();
    }
  }

  void _listen() {
    final inbox = context.campus.inbox;
    _sub = inbox.arrivals.where((i) => i.to == widget.person?.id).listen((i) {
      final link = i.link;
      if (link != null && (widget.onScreen?.call(link) ?? false)) {
        inbox.markRead(i.id);
      } else {
        _show(
          _Note(title: i.title, body: i.body, icon: i.glyph.icon, link: link, tone: i.glyph.paper),
        );
      }
    });
  }

  void _show(_Note note) {
    if (!mounted) return;
    if (_now != null) {
      // Never more than two wait. The rest can be read in the inbox.
      if (_waiting.length < 2) _waiting.add(note);
      if (_now!.body == null) _hide();
      return;
    }
    setState(() {
      _now = note;
      _drag = 0;
      _held = false;
    });
    Buzz.tap(context);
    context.calm ? _c.value = 1 : _c.forward(from: 0);
    _timer?.cancel();
    _timer = Timer(Duration(milliseconds: note.body == null ? 2200 : 4200), _hide);
  }

  Future<void> _hide() async {
    _timer?.cancel();
    if (_now == null || _leaves) return;
    _leaves = true;
    context.calm ? _c.value = 0 : await _c.reverse().orCancel.catchError((_) {});
    if (!mounted) return;
    _leaves = false;
    setState(() => _now = null);
    if (_waiting.isNotEmpty) _show(_waiting.removeAt(0));
  }

  @override
  void dispose() {
    _sub?.cancel();
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  void _letGo(double speed) {
    // The slip has left by itself while the finger was still on it.
    if (_now == null) return;
    if (_drag < -18 || speed < -300) {
      _hide();
    } else {
      setState(() => (_drag = 0, _held = false));
    }
  }

  @override
  Widget build(BuildContext context) {
    final note = _now;
    final top = MediaQuery.paddingOf(context).top + 8;
    return Stack(
      children: [
        widget.child,
        if (note != null)
          Positioned(
            top: top,
            left: 14,
            right: 14,
            child: AnimatedBuilder(
              animation: _c,
              builder: (context, child) {
                final t = _c.status == AnimationStatus.reverse
                    ? Curves.easeIn.flipped.transform(_c.value)
                    : const SpringCurve(bounce: .3).transform(_c.value);
                // It starts just above the edge of the screen, however tall it is.
                return Transform.translate(
                  offset: Offset(0, -(top + 10) * (1 - t)),
                  child: FractionalTranslation(
                    translation: Offset(0, t - 1),
                    child: Transform.rotate(
                      angle: math.sin((1 - _c.value) * 9) * .03 * (1 - _c.value),
                      alignment: Alignment.topCenter,
                      child: child,
                    ),
                  ),
                );
              },
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: _drag),
                duration: _held ? Duration.zero : context.motion(Moves.quick),
                curve: Moves.ease,
                builder: (_, by, child) => Transform.translate(offset: Offset(0, by), child: child),
                child: GestureDetector(
                  onVerticalDragUpdate: (d) =>
                      setState(() => (_drag = math.min(6, _drag + d.delta.dy), _held = true)),
                  onVerticalDragEnd: (d) => _letGo(d.primaryVelocity ?? 0),
                  onVerticalDragCancel: () => _letGo(0),
                  child: Semantics(liveRegion: true, child: _slip(context, note)),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _slip(BuildContext context, _Note note) => Press(
    onTap: () {
      _hide();
      if (note.link != null) context.openLink(note.link!);
    },
    child: Slip(
      paper: note.tone ?? Paper.white,
      lift: 1.6,
      padding: const EdgeInsets.fromLTRB(14, 12, 16, 13),
      child: Row(
        children: [
          if (note.icon != null) ...[
            Icon(note.icon, size: 24, color: const Color(0xFF241C30)),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(note.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.lead),
                if (note.body != null)
                  Text(
                    note.body!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: T.small.tint(const Color(0xFF5A4F68)),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
