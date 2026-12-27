import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../campus/store.dart';
import '../design/theme.dart';
import '../design/type.dart';
import '../fmt.dart';
import '../motion/motion.dart';
import '../motion/press.dart';
import '../motion/rolling.dart';

/// A text field with its label above.
class CampusField extends StatelessWidget {
  const CampusField({
    super.key,
    required this.label,
    this.controller,
    this.hint,
    this.help,
    this.lines = 1,
    this.maxLength,
    this.keyboard,
    this.onChanged,
    this.onSubmitted,
    this.autofocus = false,
    this.capitals = TextCapitalization.sentences,
    this.icon,
    this.formatters,
  });
  final String label;
  final TextEditingController? controller;
  final String? hint;

  /// One line below the field.
  final String? help;
  final int lines;
  final int? maxLength;
  final TextInputType? keyboard;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;
  final TextCapitalization capitals;
  final IconData? icon;
  final List<TextInputFormatter>? formatters;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(child: Text(label, style: T.label.tint(h.inkSoft))),
        const SizedBox(height: 7),
        Semantics(
          container: true,
          label: label,
          child: TextFormField(
            controller: controller,
            minLines: lines,
            maxLines: lines == 1 ? 1 : lines + 3,
            maxLength: maxLength,
            keyboardType: keyboard,
            onChanged: onChanged,
            onFieldSubmitted: onSubmitted,
            autofocus: autofocus,
            textCapitalization: capitals,
            inputFormatters: formatters,
            style: T.body.size(16.5).weight(500).tint(h.ink),
            decoration: InputDecoration(
              hintText: hint,
              helperText: help,
              helperStyle: T.small.tint(h.inkSoft),
              helperMaxLines: 2,
              prefixIcon: icon == null ? null : Icon(icon, color: h.inkSoft),
            ),
          ),
        ),
      ],
    );
  }
}

/// A search box.
class SearchField extends StatelessWidget {
  const SearchField({
    super.key,
    required this.hint,
    required this.onChanged,
    this.controller,
    this.autofocus = false,
  });
  final String hint;
  final ValueChanged<String> onChanged;
  final TextEditingController? controller;
  final bool autofocus;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    onChanged: onChanged,
    autofocus: autofocus,
    textInputAction: TextInputAction.search,
    style: T.body.size(16.5).weight(500).tint(context.hues.ink),
    decoration: InputDecoration(
      hintText: hint,
      prefixIcon: Icon(Icons.search_rounded, color: context.hues.inkSoft),
    ),
  );
}

/// Picks a number with a minus and a plus button. The figure between them rolls.
class Counter extends StatelessWidget {
  const Counter({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max = 99,
    this.small = false,
    this.what = 'count',
  });
  final int value;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;
  final bool small;

  /// What is being counted, for screen readers.
  final String what;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final size = small ? 38.0 : 46.0;
    Widget key(IconData icon, String label, bool enabled, int by) => Press(
      onTap: enabled ? () => onChanged(value + by) : null,
      give: .84,
      label: label,
      child: Container(
        width: size,
        height: size,
        decoration: ShapeDecoration(
          color: enabled ? h.bloomWash : h.well,
          shape: Corners.soft(size * .36),
        ),
        child: Icon(icon, size: size * .52, color: enabled ? h.bloomText : h.inkFaint),
      ),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        key(Icons.remove_rounded, 'One less $what', value > min, -1),
        ConstrainedBox(
          constraints: BoxConstraints(minWidth: small ? 36 : 48),
          child: Center(
            child: RollingNumber(
              value,
              style: small ? T.figure.size(19) : T.figure.size(24),
              duration: const Duration(milliseconds: 260),
            ),
          ),
        ),
        key(Icons.add_rounded, 'One more $what', value < max, 1),
      ],
    );
  }
}

/// A row of days to pick from, starting at [first]. [value] is null while none
/// is picked.
class DayStrip extends StatelessWidget {
  const DayStrip({
    super.key,
    required this.first,
    required this.value,
    required this.onChanged,
    this.count = 14,
    this.marks = const {},
    this.enabled,
  });
  final DateTime first;
  final DateTime? value;
  final ValueChanged<DateTime> onChanged;
  final int count;

  /// Days that carry a dot.
  final Set<DateTime> marks;
  final bool Function(DateTime)? enabled;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          for (var i = 0; i < count; i++)
            Builder(
              builder: (context) {
                final d = DateTime(first.year, first.month, first.day + i);
                final on = value != null && sameDay(d, value!);
                final ok = enabled?.call(d) ?? true;
                final ink = on ? h.onBloom : (ok ? h.ink : h.inkFaint);
                return Padding(
                  padding: EdgeInsets.only(left: i == 0 ? 0 : 7),
                  child: Press(
                    onTap: ok ? () => onChanged(d) : null,
                    give: .9,
                    selected: on,
                    label: '${Fmt.weekday(d)} ${Fmt.dayMonth(d)}',
                    child: ExcludeSemantics(
                      child: AnimatedContainer(
                        duration: context.motion(Moves.brisk),
                        curve: Moves.ease,
                        constraints: const BoxConstraints(minWidth: 52),
                        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 8),
                        decoration: ShapeDecoration(
                          color: on ? h.bloom : h.well,
                          shape: Corners.soft(on ? 22 : 15),
                        ),
                        child: Column(
                          children: [
                            Text(
                              Fmt.weekdayShort(d),
                              style: T.tiny.tint(ink.withValues(alpha: on || !ok ? 1 : .8)),
                            ),
                            const SizedBox(height: 3),
                            Text('${d.day}', style: T.figure.tint(ink)),
                            const SizedBox(height: 4),
                            Container(
                              width: 5,
                              height: 5,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: marks.any((m) => sameDay(m, d)) ? ink : Colors.transparent,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

/// A wheel of times to roll with a finger, in steps of [step] minutes. [from]
/// and [to] are the first and the last one, in minutes after midnight.
class TimeWheel extends StatefulWidget {
  const TimeWheel({
    super.key,
    required this.minutes,
    required this.onChanged,
    this.from = 0,
    this.to = 24 * 60 - 1,
    this.step = 15,
    this.label = 'Time',
  });

  /// Minutes after midnight.
  final int minutes;
  final ValueChanged<int> onChanged;
  final int from;
  final int to;
  final int step;
  final String label;

  @override
  State<TimeWheel> createState() => _TimeWheelState();
}

class _TimeWheelState extends State<TimeWheel> {
  late final _wheel = FixedExtentScrollController(
    initialItem: ((widget.minutes - widget.from) / widget.step).round(),
  );

  int get _count => (widget.to - widget.from) ~/ widget.step + 1;
  int _minutesAt(int i) => widget.from + i * widget.step;
  String _text(int m) => Fmt.time(DateTime(2000, 1, 1, m ~/ 60, m % 60));

  @override
  void didUpdateWidget(TimeWheel old) {
    super.didUpdateWidget(old);
    final want = ((widget.minutes - widget.from) / widget.step).round().clamp(0, _count - 1);
    if (_wheel.hasClients && _wheel.selectedItem != want) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _wheel.hasClients && _wheel.selectedItem != want) _wheel.jumpToItem(want);
      });
    }
  }

  @override
  void dispose() {
    _wheel.dispose();
    super.dispose();
  }

  void _step(int by) => _wheel.animateToItem(
    (_wheel.selectedItem + by).clamp(0, _count - 1),
    duration: const Duration(milliseconds: 180),
    curve: Curves.easeOut,
  );

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final now = _text(widget.minutes);
    return Semantics(
      label: widget.label,
      value: now,
      increasedValue: _text((widget.minutes + widget.step).clamp(widget.from, widget.to)),
      decreasedValue: _text((widget.minutes - widget.step).clamp(widget.from, widget.to)),
      onIncrease: () => _step(1),
      onDecrease: () => _step(-1),
      child: ExcludeSemantics(
        child: SizedBox(
          // One time above and one below. Any taller and a third peeps in.
          height: 122,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                height: 46,
                decoration: ShapeDecoration(color: h.well, shape: Corners.soft(15)),
              ),
              ListWheelScrollView.useDelegate(
                controller: _wheel,
                itemExtent: 44,
                diameterRatio: 1.5,
                squeeze: 1.06,
                overAndUnderCenterOpacity: .38,
                physics: const FixedExtentScrollPhysics(),
                onSelectedItemChanged: (i) {
                  Buzz.tick(context);
                  widget.onChanged(_minutesAt(i));
                },
                childDelegate: ListWheelChildBuilderDelegate(
                  childCount: _count,
                  builder: (_, i) => Center(
                    child: Text(_text(_minutesAt(i)), style: T.figure.size(23).tint(h.ink)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A switch with a label and an explanation, as one row.
class SwitchRow extends StatelessWidget {
  const SwitchRow({
    super.key,
    required this.title,
    this.sub,
    required this.value,
    required this.onChanged,
    this.rule = true,
  });
  final String title;
  final String? sub;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final bool rule;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    return MergeSemantics(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onChanged == null ? null : () => onChanged!(!value),
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: rule ? Border(bottom: BorderSide(color: h.line)) : null,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: T.lead),
                      if (sub != null) Text(sub!, style: T.small.tint(h.inkSoft)),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Switch(
                  value: value,
                  onChanged: onChanged == null
                      ? null
                      : (v) {
                          Buzz.tap(context);
                          onChanged!(v);
                        },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
