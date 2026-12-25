import 'dart:async';

import '../../../core/core.dart';

/// Makes the marks that others put on a pass while the student was looking
/// elsewhere, one after the other, the way they would have seen them made.
/// [builder] gets the pass as far as it has been told.
class NewMarks extends StatefulWidget {
  const NewMarks(this.pass, {super.key, required this.builder, this.onMark});
  final Outpass pass;
  final Widget Function(BuildContext context, Outpass shown) builder;

  /// A mark was made in front of the student, now or as news. Called while the
  /// page is being built.
  final ValueChanged<PassStatus>? onMark;

  @override
  State<NewMarks> createState() => _NewMarksState();
}

class _NewMarksState extends State<NewMarks> {
  /// How far the student had followed each pass when they last closed it.
  static final _known = Expando<int>();

  /// A pass that was never opened before only tells what is this new.
  static const _news = Duration(minutes: 10);

  static const _way = [PassStatus.requested, PassStatus.consented, PassStatus.approved, PassStatus.out, PassStatus.returned];

  /// The step being shown, while the story catches up. Then null.
  int? _at;
  int _told = 0;
  Timer? _next;
  bool _begun = false;

  /// How many steps a pass has behind it. A no is a step as well.
  static int _steps(Outpass p) => switch (p.status) {
        PassStatus.declined => p.consentAt == null ? 1 : 2,
        PassStatus.cancelled => p.approvedAt != null ? 2 : (p.consentAt == null ? 0 : 1),
        final s => _way.indexOf(s),
      };

  static int _old(Outpass p, DateTime now) {
    if (p.status == PassStatus.declined || p.status == PassStatus.cancelled) return _steps(p);
    var n = 0;
    for (final (i, at) in [p.consentAt, p.approvedAt, p.outAt, p.inAt].indexed) {
      if (at != null && now.difference(at) > _news) n = i + 1;
    }
    return n;
  }

  static Outpass _after(Outpass p, int steps) => Outpass(
        id: p.id,
        studentId: p.studentId,
        kind: p.kind,
        reason: p.reason,
        destination: p.destination,
        leaveAt: p.leaveAt,
        backBy: p.backBy,
        requestedAt: p.requestedAt,
        status: _way[steps],
        consentAt: steps < 1 ? null : p.consentAt,
        ink: p.ink,
        approvedAt: steps < 2 ? null : p.approvedAt,
        stamp: p.stamp,
        outAt: steps < 3 ? null : p.outAt,
      );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_begun) return;
    _begun = true;
    final pass = widget.pass, all = _steps(pass);
    final from = context.calm ? all : _known[pass] ?? _old(pass, context.campus.clock.now);
    _told = from;
    if (from >= all) return;
    _at = from;
    // Once the page has opened.
    _next = Timer(const Duration(milliseconds: 700), _tell);
  }

  void _tell() {
    if (!mounted) return;
    var to = _at! + 1;
    // Residents without a guardian on file have no signature to wait for.
    if (to == 1 && widget.pass.consentAt == null) to++;
    setState(() => _at = to >= _steps(widget.pass) ? null : to);
    _report();
    if (_at != null) _next = Timer(Duration(milliseconds: to == 1 ? 1200 : 900), _tell);
  }

  void _report() {
    final at = _at ?? _steps(widget.pass);
    if (at <= _told) return;
    _told = at;
    widget.onMark?.call(_at == null ? widget.pass.status : _way[at]);
  }

  @override
  void didUpdateWidget(NewMarks old) {
    super.didUpdateWidget(old);
    _report();
  }

  @override
  void dispose() {
    _next?.cancel();
    _known[widget.pass] = _told;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _at == null ? widget.pass : _after(widget.pass, _at!));
}
