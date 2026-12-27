import 'dart:async';

import '../../../../core/core.dart';
import 'bell.dart';
import 'slab.dart' show slabDeep;

/// The bar that stays at the top of every screen while the emergency goes on. A
/// long message is shown in turns, two lines at a time. With motion turned down
/// the bar is as tall as the whole message instead.
class SlabBar extends StatefulWidget {
  const SlabBar({super.key, required this.emergency, required this.count, required this.onOpen});
  final Emergency emergency;
  final int count;
  final VoidCallback onOpen;

  /// The space left free at both ends of the bar.
  static const side = 16.0;

  static final _words = T.label.size(15).tint(Colors.white),
      _number = T.figure.size(18).tint(Colors.white);
  static const _bell = 26.0, _gap = 12.0, _most = 1.15;

  /// [message] cut into what the bar shows at a time, and how tall that is.
  static ({List<String> parts, double height}) _cut(BuildContext context, String message) {
    final paint = TextPainter(
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: _most),
    );
    paint
      ..text = TextSpan(text: '888 safe', style: _number)
      ..layout();
    final room = MediaQuery.sizeOf(context).width - 2 * side - _bell - 2 * _gap - paint.width;
    int lines(String s) {
      paint
        ..text = TextSpan(text: s, style: _words)
        ..layout(maxWidth: room);
      return paint.computeLineMetrics().length;
    }

    final parts = context.calm ? [message] : split(message, (s) => lines(s) <= 2);
    var tall = 0.0;
    for (final p in parts) {
      lines(p);
      if (paint.height > tall) tall = paint.height;
    }
    paint.dispose();
    return (parts: parts, height: tall + 18 < 48 ? 48 : tall + 18);
  }

  /// How tall the bar is on this screen, without the status bar.
  static double heightOf(BuildContext context, String message) => _cut(context, message).height;

  /// Cuts [message] into parts that fit. Whole sentences stay together as long as
  /// there is room, and only one that is too long by itself is broken.
  static List<String> split(String message, bool Function(String) fits) {
    final parts = <String>[];
    var now = '';
    void add(String more) {
      final longer = now.isEmpty ? more : '$now $more';
      if (now.isEmpty || fits(longer)) {
        now = longer;
      } else {
        parts.add(now);
        now = more;
      }
    }

    void cut() {
      if (now.isNotEmpty) parts.add(now);
      now = '';
    }

    for (final sentence in message.trim().split(RegExp(r'(?<=[.!?])\s+'))) {
      if (fits(sentence)) {
        add(sentence);
      } else {
        cut();
        sentence.split(RegExp(r'\s+')).forEach(add);
        cut();
      }
    }
    cut();
    return parts;
  }

  @override
  State<SlabBar> createState() => _SlabBarState();
}

class _SlabBarState extends State<SlabBar> {
  late List<String> _parts;
  Timer? _next;
  int _at = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _begin();
  }

  @override
  void didUpdateWidget(SlabBar old) {
    super.didUpdateWidget(old);
    if (old.emergency != widget.emergency) _begin();
  }

  @override
  void dispose() {
    _next?.cancel();
    super.dispose();
  }

  void _begin() {
    _parts = SlabBar._cut(context, widget.emergency.message).parts;
    _at = 0;
    _wait();
  }

  /// Moves on to the next part after the time it takes to read this one out loud.
  void _wait() {
    _next?.cancel();
    if (_parts.length < 2) return;
    _next = Timer(Duration(milliseconds: 1500 + _parts[_at].length * 46), () {
      setState(() => _at = (_at + 1) % _parts.length);
      _wait();
    });
  }

  @override
  Widget build(BuildContext context) => Press(
    onTap: widget.onOpen,
    give: .99,
    label:
        'Emergency. ${widget.emergency.message} ${Fmt.plural(widget.count, 'person is', 'people are')} safe',
    hint: 'Opens the message',
    child: MediaQuery.withClampedTextScaling(
      maxScaleFactor: SlabBar._most,
      child: Row(
        children: [
          const AlarmBell(size: SlabBar._bell, ink: Colors.white, shade: slabDeep),
          const SizedBox(width: SlabBar._gap),
          Expanded(
            child: ClipRect(
              child: Swap(
                up: 22,
                alignment: Alignment.centerLeft,
                child: Text(_parts[_at], key: ValueKey(_at), style: SlabBar._words),
              ),
            ),
          ),
          const SizedBox(width: SlabBar._gap),
          RollingNumber(widget.count, style: SlabBar._number, suffix: ' safe'),
        ],
      ),
    ),
  );
}
