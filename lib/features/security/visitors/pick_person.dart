import '../../../core/core.dart';

/// Finds one person on campus by name, room or section.
class PickPerson extends StatefulWidget {
  const PickPerson({
    super.key,
    required this.hint,
    required this.from,
    required this.picked,
    required this.onPick,
  });
  final String hint;
  final List<Person> from;
  final Person? picked;
  final ValueChanged<Person> onPick;

  @override
  State<PickPerson> createState() => _PickPersonState();
}

class _PickPersonState extends State<PickPerson> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final hits = [
      for (final p in widget.from)
        if (q.isEmpty
            ? p.id == widget.picked?.id || Cast.byRole.containsValue(p.id)
            : p.answersTo(q))
          p,
    ].take(5).toList();
    final h = context.hues;
    return GlideColumn(
      children: [
        SearchField(hint: widget.hint, onChanged: (v) => setState(() => _query = v)),
        const SizedBox(height: 6),
        if (hits.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Text('Nobody on campus fits “${_query.trim()}”.', style: T.body.tint(h.inkSoft)),
          ),
        for (final p in hits)
          CampusRow(
            key: ValueKey(p.id),
            leading: FaceAvatar.of(p, size: 40),
            title: p.styled,
            sub: p.room == null ? p.title : '${p.title}, room ${p.room}',
            subLines: 1,
            pad: 9,
            trailing: p.id == widget.picked?.id
                ? Icon(Icons.check_circle_rounded, color: h.bloomText)
                : null,
            onTap: () => widget.onPick(p),
            rule: p != hits.last,
          ),
      ],
    );
  }
}
