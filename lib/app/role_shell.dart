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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final link = context.session.takePending();
      if (link != null) context.openLink(link);
    });
  }

  void _go(int i) {
    if (i == _index) return;
    setState(() {
      _index = i;
      _seen.add(i);
    });
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: _index == 0,
        onPopInvokedWithResult: (popped, _) {
          if (!popped) _go(0);
        },
        child: Scaffold(
          body: Stack(fit: StackFit.expand, children: [
            for (final (i, tab) in _tabs.indexed)
              if (_seen.contains(i)) _TabStage(key: ValueKey(i), on: i == _index, child: Builder(builder: tab.builder)),
          ]),
          bottomNavigationBar: Builder(
            builder: (context) => BloomNavBar(
              index: _index,
              onTap: _go,
              flower: RoleLook.of(widget.role).flower,
              items: [for (final t in _tabs) NavItem(t.label, t.icon, t.activeIcon, badge: t.badge?.call(context) ?? 0)],
            ),
          ),
        ),
      );
}

/// Shows or hides a tab. The one arriving rises a little; hidden ones stop
/// their animations.
class _TabStage extends StatefulWidget {
  const _TabStage({super.key, required this.on, required this.child});
  final bool on;
  final Widget child;

  @override
  State<_TabStage> createState() => _TabStageState();
}

class _TabStageState extends State<_TabStage> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
  bool _begun = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_begun) return;
    _begun = true;
    context.calm ? _c.value = 1 : _c.forward();
  }

  @override
  void didUpdateWidget(_TabStage old) {
    super.didUpdateWidget(old);
    if (widget.on && !old.on) context.calm ? _c.value = 1 : _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Offstage(
        offstage: !widget.on,
        child: TickerMode(
          enabled: widget.on,
          child: AnimatedBuilder(
            animation: _c,
            child: RepaintBoundary(child: widget.child),
            builder: (context, child) {
              final t = Moves.calm.transform(_c.value);
              return Opacity(opacity: Curves.easeOut.transform((_c.value * 2).clamp(0, 1)), child: Transform.translate(offset: Offset(0, 16 * (1 - t)), child: child));
            },
          ),
        ),
      );
}
