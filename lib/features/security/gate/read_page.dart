import 'dart:math' as math;

import '../../../core/core.dart';
import '../keypad.dart';
import '../visitors/guest_page.dart';
import 'callers.dart';
import 'pass_page.dart';
import 'scan_view.dart';

/// Finds the pass of whoever stands there: four digits on large keys, or the
/// scanner.
class ReadPage extends StatefulWidget {
  const ReadPage({super.key, this.scan = false});
  final bool scan;

  @override
  State<ReadPage> createState() => _ReadPageState();
}

class _ReadPageState extends State<ReadPage> {
  late bool _scan = widget.scan;
  final _digits = GlobalKey<DigitBoxesState>();
  String _typed = '';
  String? _miss;

  void _key(String d) {
    if (_typed.length == 4) return;
    setState(() {
      _typed += d;
      _miss = null;
    });
    if (_typed.length == 4) _look();
  }

  void _look() {
    final campus = context.campus;
    final pass = campus.outpass.byCode('GP-$_typed');
    final guest = campus.gate.visitors.where((v) => v.code == 'VP-$_typed').firstOrNull;
    if (pass == null && guest == null) {
      Buzz.thud(context);
      _digits.currentState?.shake();
      setState(() {
        _miss = 'No pass has $_typed. Ask them to read it out again.';
        _typed = '';
      });
      return;
    }
    _open(pass != null ? AppLink(LinkKind.outpass, pass.id) : AppLink(LinkKind.visitor, guest!.id));
  }

  void _open(AppLink link) {
    Buzz.tap(context);
    context.goOn(
      link,
      link.kind == LinkKind.outpass ? PassPage(link.id!, here: true) : GuestPage(link.id!),
    );
  }

  @override
  Widget build(BuildContext context) => CampusPage(
    title: _scan ? 'Scan a pass' : 'Type a code',
    // The keys stay under the thumb, on every phone.
    footer: _scan
        ? null
        : Appear(
            from: const Offset(0, 60),
            child: Keypad(
              onDigit: _key,
              onDelete: _typed.isEmpty
                  ? null
                  : () => setState(() => _typed = _typed.substring(0, _typed.length - 1)),
            ),
          ),
    children: [
      ChoiceBar<bool>(
        options: const {false: 'Type it', true: 'Scan it'},
        value: _scan,
        onChanged: (v) => setState(() => _scan = v),
      ),
      const SizedBox(height: 18),
      Swap(
        alignment: Alignment.topCenter,
        child: KeyedSubtree(
          key: ValueKey(_scan),
          child: _scan ? ScanView(callers: _nearby(context), onRead: _open) : _boxes(context),
        ),
      ),
    ],
  );

  Widget _boxes(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      DigitBoxes(_typed, key: _digits),
      const SizedBox(height: 12),
      Swap(
        child: Row(
          key: ValueKey(_miss),
          children: [
            if (_miss != null) ...[
              Icon(Icons.error_rounded, size: 19, color: context.hues.bad),
              const SizedBox(width: 7),
            ],
            Expanded(
              child: Text(
                _miss ?? 'The four digits after GP on an outpass, or after VP on a visitor pass.',
                style: T.body.tint(_miss == null ? context.hues.inkSoft : context.hues.bad),
              ),
            ),
          ],
        ),
      ),
    ],
  );

  /// Whoever could hold a pass up to the camera now, late people included.
  List<Caller> _nearby(BuildContext context) {
    final campus = context.campus;
    final known = callersNow(campus);
    final more = [
      for (final p in campus.outpass.all)
        if (p.status == PassStatus.out || p.status == PassStatus.approved)
          Caller.pass(p, campus.people.byId(p.studentId)),
      for (final v in campus.gate.visitorsWith(VisitorStatus.expected)) Caller.guest(v),
    ];
    return [
      ...known,
      for (final c in more)
        if (!known.any((k) => k.key == c.key)) c,
    ].take(math.min(8, known.length + more.length)).toList();
  }
}
