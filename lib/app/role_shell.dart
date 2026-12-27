import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import '../core/core.dart';
import '../features/shared/shared_module.dart';
import 'registry.dart';

/// Holds the tabs of the role signed in. Tabs are built when first opened and
/// kept, so scroll positions survive.
class RoleShell extends StatefulWidget {
  const RoleShell({super.key, required this.role});
  final Role role;

  @override
  State<RoleShell> createState() => _RoleShellState();
}

class _RoleShellState extends State<RoleShell> {
  late final RoleModule _module = moduleFor(widget.role);
  late final List<RoleTab> _tabs = [..._module.tabs, campusTab];
  final _seen = {0};
  int _index = 0;

  /// The tabs on the screen, the one on top last. There is more than one while
  /// the last of them opens over the others, or closes again.
  List<int> _stack = [0];

  /// The tabs that are open all the way.
  final _whole = {0};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final link = context.session.takePending();
      if (link != null) context.openLink(link);
    });
  }

  /// Goes to tab [i]. If it is still on the screen, the tabs above it close.
  /// Otherwise it opens on top.
  void _go(int i) {
    if (i == _index) return;
    setState(() {
      _index = i;
      _seen.add(i);
      if (context.calm) {
        _stack = [i];
        _whole.add(i);
      } else if (!_stack.contains(i)) {
        _stack.add(i);
        _whole.remove(i);
      }
    });
  }

  /// Called when tab [i] is open all the way, or closed again. Whatever a fully
  /// open tab covers is taken off the screen.
  void _settled(int i, bool open) => setState(() {
    open ? _whole.add(i) : _stack.remove(i);
    if (_whole.contains(_stack.last)) _stack = [_stack.last];
  });

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _index == 0,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) _go(0);
    },
    child: Scaffold(
      body: FocusTraversalGroup(
        child: Stack(
          fit: StackFit.expand,
          children: [
            for (final i in [..._seen.where((i) => !_stack.contains(i)), ..._stack])
              _TabStage(
                key: ValueKey(i),
                on: i == _index,
                shown: _stack.contains(i),
                alone: _stack.length == 1,
                open: _stack.indexOf(i) <= _stack.indexOf(_index),
                flower: RoleLook.of(widget.role).flower,
                from: (i + .5) / _tabs.length,
                onSettled: (open) => _settled(i, open),
                child: CampusScope(
                  campus: context.campus,
                  session: context.session,
                  child: Builder(builder: _tabs[i].builder),
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: FocusTraversalGroup(
        child: Builder(
          builder: (context) => BloomNavBar(
            index: _index,
            onTap: _go,
            flower: RoleLook.of(widget.role).flower,
            items: [
              for (final t in _tabs)
                NavItem(t.label, t.icon, t.activeIcon, badge: t.badge?.call(context) ?? 0),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Shows or hides a tab. The one arriving opens out of the flower on its
/// button. All others stand still, take neither touches nor keys, and keep
/// their slips out of the way.
class _TabStage extends StatefulWidget {
  const _TabStage({
    super.key,
    required this.on,
    required this.shown,
    required this.alone,
    required this.open,
    required this.flower,
    required this.from,
    required this.onSettled,
    required this.child,
  });
  final bool on;

  /// Whether it is on the screen, if only until another tab covers it.
  final bool shown;

  /// Whether no other tab is on the screen. Then it is there at once, because
  /// there is nothing to open over.
  final bool alone;

  /// Whether it is open or opening. Otherwise it closes.
  final bool open;
  final BlossomSpec flower;

  /// Where its button is in the tab bar, from 0 at the left edge to 1 at the right.
  final double from;

  /// Called when it has opened all the way, or closed.
  final ValueChanged<bool> onSettled;
  final Widget child;

  @override
  State<_TabStage> createState() => _TabStageState();
}

class _TabStageState extends State<_TabStage> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 440),
    reverseDuration: const Duration(milliseconds: 280),
  )..addStatusListener(_heard);

  void _heard(AnimationStatus s) {
    if (!widget.alone && (widget.open ? s.isCompleted : s.isDismissed)) {
      widget.onSettled(widget.open);
    }
  }

  @override
  void initState() {
    super.initState();
    widget.alone ? _c.value = 1 : _c.forward();
  }

  @override
  void didUpdateWidget(_TabStage old) {
    super.didUpdateWidget(old);
    if (!widget.shown) return;
    if (!old.shown) {
      widget.alone ? _c.value = 1 : _c.forward(from: 0);
    } else if (widget.open != old.open) {
      widget.open ? _c.forward() : _c.reverse();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Offstage(
    offstage: !widget.shown,
    child: TickerMode(
      enabled: widget.on,
      child: HeroMode(
        enabled: widget.on,
        child: ExcludeFocus(
          excluding: !widget.on,
          child: IgnorePointer(
            ignoring: !widget.on,
            child: AnimatedBuilder(
              animation: _c,
              child: RepaintBoundary(child: widget.child),
              builder: (context, child) => ClipPath(
                clipper: _c.isCompleted ? null : _Opening(widget.flower, widget.from, _c.value),
                clipBehavior: _c.isCompleted ? Clip.none : Clip.antiAlias,
                child: child,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Cuts a tab to the shape of a flower that grows from its button in the tab bar
/// until it fills the page. [t] runs from 0 to 1.
class _Opening extends CustomClipper<Path> {
  const _Opening(this.flower, this.from, this.t);
  final BlossomSpec flower;
  final double from;
  final double t;

  /// The radius of the solid middle, compared with the whole flower.
  static const _heart = .66;

  @override
  Path getClip(Size size) {
    final button = Offset(size.width * from, size.height + 32);
    final far = math.max(button.distance, (button - Offset(size.width, 0)).distance);
    final open = Curves.easeOutQuad.transform(t);
    return blossomOutline(
      flower,
      lerpDouble(24, far / _heart, open)!,
      spin: (open - 1) * .1,
      heart: _heart,
    ).shift(button);
  }

  @override
  bool shouldReclip(_Opening old) => old.t != t || old.from != from || old.flower != flower;
}
