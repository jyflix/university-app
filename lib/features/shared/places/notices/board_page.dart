import 'dart:math' as math;

import '../../../../core/core.dart';
import 'notice_form.dart';
import 'notice_sheet.dart';

/// The notice board: a sheet of cork with everything pinned to it.
class BoardPage extends StatefulWidget {
  const BoardPage({super.key});

  @override
  State<BoardPage> createState() => _BoardPageState();
}

class _BoardPageState extends State<BoardPage> {
  /// Null shows every kind.
  NoticeKind? _kind;

  /// The id of the notice pinned a moment ago. It drops onto the board.
  String? _fresh;

  Future<void> _pin() async {
    final id = await context.push<String>(const NoticeForm());
    if (id == null || !mounted) return;
    setState(() => (_fresh = id, _kind = null));
    await Future<void>.delayed(context.motion(const Duration(milliseconds: 420)));
    if (mounted) Buzz.thud(context);
  }

  @override
  Widget build(BuildContext context) {
    final board = context.watch<BoardStore>();
    final me = context.me;
    final all = board.noticesFor(me);
    final shown = [
      for (final n in all)
        if (_kind == null || n.kind == _kind) n,
    ];
    final kinds = {for (final n in all) n.kind};
    final waiting = board.unreadNotices(me);
    final media = MediaQuery.of(context);
    // Two columns need room for a few words on a line.
    final wide = media.size.width / media.textScaler.scale(1) > 330;
    return CampusPage(
      title: 'Notice board',
      lead: waiting == 0
          ? 'You have read everything here.'
          : '${Fmt.plural(waiting, 'sheet')} you have not read yet.',
      footer: mayPin.contains(me.role)
          ? CampusButton('Pin a notice', icon: Icons.push_pin_rounded, onTap: _pin)
          : null,
      children: [
        ChoiceWrap<NoticeKind?>(
          scroll: true,
          options: {
            null: 'All',
            for (final k in NoticeKind.values)
              if (kinds.contains(k)) k: k.label,
          },
          icons: {for (final k in NoticeKind.values) k: k.icon},
          isOn: (k) => k == _kind,
          onTap: (k) => setState(() => _kind = k),
        ),
        const SizedBox(height: 16),
        CustomPaint(
          painter: _CorkPainter(night: context.hues.dark),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: math.max(320, media.size.height - 330)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 34, 20, 30),
              child: shown.isEmpty
                  ? Center(
                      child: Slip(
                        paper: Paper.white,
                        child: Text(
                          'Nothing pinned here. Notices for you go up as soon as someone writes one.',
                          style: T.body.tint(Hues.slipInk),
                        ),
                      ),
                    )
                  : AnimatedSwitcher(
                      duration: context.motion(Moves.brisk),
                      layoutBuilder: (now, before) =>
                          Stack(alignment: Alignment.topCenter, children: [...before, ?now]),
                      child: _Columns(
                        key: ValueKey(_kind),
                        notices: shown,
                        count: wide ? 2 : 1,
                        me: me,
                        fresh: _fresh,
                      ),
                    ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Sheets in one or two columns, always added to the shorter one.
class _Columns extends StatelessWidget {
  const _Columns({
    super.key,
    required this.notices,
    required this.count,
    required this.me,
    required this.fresh,
  });
  final List<Notice> notices;
  final int count;
  final Person me;
  final String? fresh;

  @override
  Widget build(BuildContext context) {
    final columns = List.generate(count, (_) => <Widget>[]);
    final long = List.filled(count, 0.0);
    for (final (i, n) in notices.indexed) {
      final to = long.indexOf(long.reduce(math.min));
      final sheet = NoticeSheet(n, unread: !n.readBy.contains(me.id), lines: count == 1 ? 3 : 4);
      columns[to].add(
        Padding(
          key: ValueKey(n.id),
          padding: EdgeInsets.only(bottom: 28, top: to == 1 && columns[to].isEmpty ? 16 : 0),
          child: n.id == fresh
              ? Appear(
                  from: const Offset(0, -60),
                  scale: 1.5,
                  turn: .03,
                  curve: Moves.bouncy,
                  child: sheet,
                )
              : Appear(
                  index: i,
                  from: const Offset(0, -14),
                  turn: i.isEven ? .012 : -.012,
                  curve: Moves.bouncy,
                  child: sheet,
                ),
        ),
      );
      long[to] += 96 + n.title.length * 1.2 + math.min(n.body.length, 90) * .5;
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, c) in columns.indexed) ...[
          if (i > 0) const SizedBox(width: 16),
          Expanded(child: Column(children: c)),
        ],
      ],
    );
  }
}

/// Cork in a wooden frame.
class _CorkPainter extends CustomPainter {
  _CorkPainter({required this.night});
  final bool night;

  @override
  void paint(Canvas canvas, Size size) {
    Color at(Color c) => night ? Color.lerp(c, const Color(0xFF16101F), .5)! : c;
    final frame = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(10));
    final cork = RRect.fromRectAndRadius((Offset.zero & size).deflate(9), const Radius.circular(3));
    final p = Paint();
    canvas
      ..drawRRect(frame.shift(const Offset(0, 7)), p..color = const Color(0x24160E22))
      ..drawRRect(frame, p..color = at(const Color(0xFF9A5B3B)))
      ..drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(0, 0, size.width, 5),
          topLeft: const Radius.circular(10),
          topRight: const Radius.circular(10),
        ),
        p..color = at(const Color(0xFFB97650)),
      )
      ..drawRRect(cork, p..color = at(const Color(0xFFDDAE74)))
      ..save()
      ..clipRRect(cork);
    final d = Dice(12);
    final n = (size.width * size.height / 420).round();
    final tints = [
      at(const Color(0xFFC79258)),
      at(const Color(0xFFEBC795)),
      at(const Color(0xFFB57F4B)),
    ];
    for (var i = 0; i < n; i++) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(d.unit() * size.width, d.unit() * size.height),
          width: 2 + d.unit() * 5,
          height: 1.4 + d.unit() * 2.4,
        ),
        p..color = tints[i % 3].withValues(alpha: .6),
      );
    }
    // The frame's shadow on the cork.
    canvas
      ..drawRect(Rect.fromLTWH(9, 9, size.width, 5), p..color = const Color(0x2E2A1A10))
      ..drawRect(Rect.fromLTWH(9, 9, 4, size.height), p..color = const Color(0x1F2A1A10))
      ..restore();
  }

  @override
  bool shouldRepaint(_CorkPainter old) => old.night != night;
}
