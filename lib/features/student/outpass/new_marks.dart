import 'dart:async';

import '../../../core/core.dart';

/// Replays what happened to an outpass since the student last looked at it. The
/// signature, the stamp and the punches then appear one after the other instead
/// of all at once.
///
/// While that goes on, [builder] gets a copy of the pass as it was at the step
/// being shown. Afterwards, and when motion is turned down, it gets the pass
/// itself.
class NewMarks extends StatefulWidget {
  const NewMarks(this.pass, {super.key, required this.builder, this.onMark});
  final Outpass pass;
  final Widget Function(BuildContext context, Outpass shown) builder;

  /// Called with every step that is shown for the first time, whether it is
  /// replayed or has just happened. This may be in the middle of a build, so it
  /// must not call `setState`.
  final ValueChanged<PassStatus>? onMark;

  @override
  State<NewMarks> createState() => _NewMarksState();
}

class _NewMarksState extends State<NewMarks> {
  /// How many steps of each pass the student has seen. It is kept until the app
  /// is closed.
  static final _known = Expando<int>();

  /// On the first visit to a pass, only steps younger than this are replayed.
  static const _news = Duration(minutes: 10);

  /// The steps of a pass that nobody declines, in their order.
  static const _way = [
    PassStatus.requested,
    PassStatus.consented,
    PassStatus.approved,
    PassStatus.out,
    PassStatus.returned,
  ];

  /// The step that is shown during the replay, as an index into [_way]. Null
  /// shows the pass as it is.
  int? _at;

  /// How many steps have been shown so far.
  int _told = 0;
  Timer? _next;
  bool _begun = false;

  /// How many steps [p] has behind it. Being declined counts as one.
  static int _steps(Outpass p) => switch (p.status) {
    PassStatus.declined => p.consentAt == null ? 1 : 2,
    PassStatus.cancelled => p.approvedAt != null ? 2 : (p.consentAt == null ? 0 : 1),
    final s => _way.indexOf(s),
  };

  /// How many steps of [p] are too old to be replayed on a first visit.
  static int _old(Outpass p, DateTime now) {
    if (p.status == PassStatus.declined || p.status == PassStatus.cancelled) return _steps(p);
    var n = 0;
    for (final (i, at) in [p.consentAt, p.approvedAt, p.outAt, p.inAt].indexed) {
      if (at != null && now.difference(at) > _news) n = i + 1;
    }
    return n;
  }

  /// A copy of [p] as it was when it had [steps] steps behind it.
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

  /// Shows the next step, and the one after it a little later.
  void _tell() {
    if (!mounted) return;
    var to = _at! + 1;
    // An urgent pass may be stamped before anybody has signed it.
    if (to == 1 && widget.pass.consentAt == null) to++;
    setState(() => _at = to >= _steps(widget.pass) ? null : to);
    _report();
    if (_at != null) _next = Timer(Duration(milliseconds: to == 1 ? 1200 : 900), _tell);
  }

  /// Calls [NewMarks.onMark] if the step on the screen is a new one.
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
  Widget build(BuildContext context) =>
      widget.builder(context, _at == null ? widget.pass : _after(widget.pass, _at!));
}
