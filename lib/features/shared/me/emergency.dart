import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/services.dart';

import '../../../core/core.dart';
import 'takeover/slab.dart';
import 'takeover/slab_bar.dart';

/// Covers the whole app while there is an emergency on campus. It falls in
/// with a bang, can be put aside as a slim bar once it is answered, and draws
/// back softly when somebody ends it.
class EmergencyHost extends StatefulWidget {
  const EmergencyHost({super.key, required this.child});
  final Widget child;

  @override
  State<EmergencyHost> createState() => EmergencyHostState();
}

/// Public, so that the app can offer a press of the back button to [back].
class EmergencyHostState extends State<EmergencyHost> with TickerProviderStateMixin {
  /// The message coming down: 0 above the screen, 1 all the way down.
  late final _fall = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 340),
    reverseDuration: const Duration(milliseconds: 760),
  );

  /// The shaking after the message has landed, from 0 to 1 when it is still.
  late final _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
    value: 1,
  );

  /// How far the message is put aside: 0 covers the whole screen, 1 leaves only
  /// the bar.
  late final _aside = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));

  Emergency? _shown;
  bool _small = false;
  bool _over = false;
  String? _who;
  Timer? _leave;

  @override
  void dispose() {
    _leave?.cancel();
    _fall.dispose();
    _shake.dispose();
    _aside.dispose();
    super.dispose();
  }

  bool get _covers => _shown != null && !_small && !_over;

  /// Takes a press of the back button while the message covers the screen, and
  /// returns whether it did. The message shrinks to the bar for whoever sent it
  /// or has answered it, and stays for everybody else.
  bool back() {
    if (!_covers) return false;
    if (_shown!.safe.contains(_who) || _shown!.byId == _who) _putAside(true);
    return true;
  }

  /// Whether the pages below have a page to go back to, and whether Android was
  /// last told that the message covers them.
  bool _wayBack = false, _covered = false;

  /// Android wants to know ahead of time who takes the next press of the back
  /// button, and leaves the app without asking when nobody does.
  void _claimBack() {
    if (_covered == _covers) return;
    _covered = _covers;
    afterFrame(
      this,
      () => NavigationNotification(canHandlePop: _covered || _wayBack).dispatch(context),
    );
  }

  /// Brings what is on the screen in line with the campus.
  void _follow(Emergency? live, String? who) {
    if (live != null && who != null && live != _shown) {
      _shown = live;
      _over = _small = false;
      _aside.value = 0;
      _who = who;
      _leave?.cancel();
      _arrive();
    } else if (live != null && who != null && who != _who) {
      // Somebody else has signed in, and has to see the whole message first.
      _who = who;
      _small = false;
      _aside.value = 0;
      if (_fall.value == 0) _arrive();
    } else if (_shown != null && !_over && (live == null || who == null)) {
      _who = null;
      _over = true;
      if (who == null) {
        // While nobody is signed in there is nobody to tell.
        _fall.value = 0;
        _shown = null;
        return;
      }
      _leave = Timer(const Duration(milliseconds: 1900), () async {
        if (!mounted) return;
        context.calm ? _fall.value = 0 : await _fall.reverse().orCancel.catchError((_) {});
        if (mounted && _over) setState(() => _shown = null);
      });
    }
  }

  void _arrive() {
    if (MediaQuery.of(context).disableAnimations) {
      _fall.value = 1;
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      FocusManager.instance.primaryFocus?.unfocus();
      await _fall.forward(from: 0).orCancel.catchError((_) {});
      if (!mounted) return;
      unawaited(_shake.forward(from: 0));
      for (var i = 0; i < 3; i++) {
        if (!mounted) return;
        Buzz.thud(context);
        await Future<void>.delayed(const Duration(milliseconds: 130));
      }
    });
  }

  void _putAside(bool small) {
    setState(() => _small = small);
    _aside.animateTo(
      small ? 1 : 0,
      duration: context.motion(Duration(milliseconds: small ? 460 : 380)),
      curve: Curves.easeInOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final live = context.select<SafetyStore, Emergency?>((s) => s.emergency);
    final count = context.select<SafetyStore, int>((s) => s.emergency?.safe.length ?? 0);
    final who = context.select<Session, String?>((s) => s.role == null ? null : s.me.id);
    _follow(live, who);
    _claimBack();
    final media = MediaQuery.of(context);
    final shown = _shown;
    final bar = media.padding.top + (shown == null ? 0 : SlabBar.heightOf(context, shown.message));
    final pushed = shown != null && _small && !_over;
    return Stack(
      fit: StackFit.expand,
      children: [
        AnimatedPadding(
          padding: EdgeInsets.only(top: pushed ? bar : 0),
          duration: _over ? context.motion(const Duration(milliseconds: 500)) : Duration.zero,
          curve: Moves.ease,
          child: MediaQuery(
            data: pushed
                ? media.copyWith(
                    padding: media.padding.copyWith(top: 0),
                    viewPadding: media.viewPadding.copyWith(top: 0),
                    size: Size(media.size.width, media.size.height - bar),
                  )
                : media,
            child: NotificationListener<NavigationNotification>(
              onNotification: (n) {
                _wayBack = n.canHandlePop;
                return _covered;
              },
              child: widget.child,
            ),
          ),
        ),
        if (shown != null && who != null) _slab(context, shown, count, who, bar),
      ],
    );
  }

  Widget _slab(BuildContext context, Emergency e, int count, String who, double bar) {
    final safety = context.campus.safety;
    final sender = e.byId == who;
    final safe = e.safe.contains(who);
    final color = _over
        ? slabClear
        : _small || !(safe || sender)
        ? slabRed
        : slabDeep;
    final media = MediaQuery.of(context);
    final Widget face;
    if (_over) {
      face = ClearFace(key: const ValueKey('clear'), small: _small);
    } else if (_small) {
      face = SlabBar(
        key: const ValueKey('bar'),
        emergency: e,
        count: count,
        onOpen: () => _putAside(false),
      );
    } else if (safe || sender) {
      face = SafeFace(
        key: const ValueKey('safe'),
        emergency: e,
        count: count,
        onAside: () => _putAside(true),
        onStandDown: sender ? safety.standDown : null,
      );
    } else {
      face = AlarmFace(
        key: const ValueKey('alarm'),
        emergency: e,
        onSafe: () => safety.markSafe(who),
        onHelp: () {
          _putAside(true);
          context.openLink(const AppLink(LinkKind.sos));
        },
      );
    }
    final body = AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayFor(onDark: true),
      child: TweenAnimationBuilder<Color?>(
        tween: ColorTween(end: color),
        duration: context.motion(const Duration(milliseconds: 520)),
        builder: (context, fill, child) => ColoredBox(color: fill!, child: child),
        child: AnimatedSwitcher(
          duration: context.motion(const Duration(milliseconds: 360)),
          switchInCurve: const Interval(.4, 1),
          switchOutCurve: const Interval(.6, 1),
          layoutBuilder: (now, before) => Stack(fit: StackFit.expand, children: [...before, ?now]),
          child: _small
              ? Align(
                  key: face.key,
                  alignment: Alignment.topCenter,
                  child: Container(
                    height: bar,
                    padding: EdgeInsets.fromLTRB(SlabBar.side, media.padding.top, SlabBar.side, 0),
                    child: face,
                  ),
                )
              // Laid out for the whole screen, however tall the slab is at the
              // moment.
              : OverflowBox(
                  key: face.key,
                  alignment: Alignment.topCenter,
                  minHeight: media.size.height,
                  maxHeight: media.size.height,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      24,
                      media.padding.top + 26,
                      24,
                      math.max(22, media.padding.bottom + 10),
                    ),
                    child: face,
                  ),
                ),
        ),
      ),
    );
    return AnimatedBuilder(
      animation: Listenable.merge([_fall, _shake, _aside]),
      child: body,
      builder: (context, child) {
        final full = media.size.height;
        final height = lerpDouble(full, bar, _aside.value)!;
        final down = _over
            ? Curves.easeInOutCubic.transform(_fall.value)
            : Curves.easeInQuad.transform(_fall.value);
        final left = 1 - _shake.value;
        final jolt = -22 * left * left * math.sin(_shake.value * math.pi * 5).abs();
        final covers = !_small && !_over;
        return Positioned(
          left: 0,
          right: 0,
          top: -height * (1 - down) + jolt,
          height: height,
          child: covers ? BlockSemantics(child: ClipRect(child: child)) : ClipRect(child: child),
        );
      },
    );
  }
}
