import '../../../core/core.dart';
import '../queue/patient_file.dart';
import 'file_page.dart';

/// The drawer with everyone's folder, from A to Z.
class FilesPage extends StatefulWidget {
  const FilesPage({super.key});

  @override
  State<FilesPage> createState() => _FilesPageState();
}

class _FilesPageState extends State<FilesPage> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _search.text;
    final found = [
      for (final p in context.campus.people.all)
        if (p.role != Role.guardian && (p.answersTo(q) || finds(q, p.cardNo))) p,
    ]..sort((a, b) => a.name.compareTo(b.name));
    return CampusPage(
      title: 'Files',
      children: [
        SearchField(
          hint: 'Name, class, room or card',
          controller: _search,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 18),
        if (found.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 22),
            child: EmptyState(
              title: 'Nobody by that name',
              line: 'Try fewer letters, or the number on their campus card.',
              action: 'Show everyone',
              onAction: () => setState(_search.clear),
            ),
          ),
        // Each folder hides the lower end of the one behind it.
        for (final p in found)
          Align(
            key: ValueKey(p.id),
            alignment: Alignment.topCenter,
            heightFactor: p != found.last ? .8 : 1,
            child: _Folder(p),
          ),
      ],
    );
  }
}

/// One folder in the drawer. A touch opens it as a [FilePage].
class _Folder extends StatelessWidget {
  const _Folder(this.person);
  final Person person;
  static const _rise = 17.0;

  @override
  Widget build(BuildContext context) {
    final p = person, letter = p.name[0];
    final light = IndoorLight.of(context);
    final tab = letter.codeUnitAt(0) % 3;
    return Press(
      onTap: () {
        FocusScope.of(context).unfocus();
        context.push(FilePage(p.id));
      },
      give: .985,
      label: '${p.name}, ${_line(p)}. Blood ${p.blood ?? 'not known'}',
      child: SlipHero(
        id: 'file-${p.id}',
        child: CustomPaint(
          painter: _ShutPainter(light, letter: letter, tab: tab),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, _rise + 14, 16, 30),
            child: Row(
              children: [
                FaceAvatar.of(p, size: 44),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.lead.weight(700).tint(Hues.slipInk),
                      ),
                      Text(
                        _line(p),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.small
                            .weight(p.allergies.isEmpty ? 500 : 700)
                            .tint(p.allergies.isEmpty ? Hues.slipInkSoft : Hues.stampRed),
                      ),
                    ],
                  ),
                ),
                if (p.blood case final blood?) ...[
                  const SizedBox(width: 10),
                  Text(blood, style: T.figure.size(20).tint(Hues.stampRed)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The line below the name: allergies if there are any, because they must not
  /// be overlooked, or else who the person is.
  static String _line(Person p) => p.allergies.isNotEmpty
      ? 'Allergic to ${Fmt.list([for (final a in p.allergies) a.toLowerCase()])}'
      : (p.room == null ? p.title : '${p.title}, room\u00A0${p.room}');
}

/// A folder that is shut, with its letter on the tab.
class _ShutPainter extends CustomPainter {
  _ShutPainter(this.light, {required this.letter, required this.tab});
  final IndoorLight light;
  final String letter;
  final int tab;

  @override
  void paint(Canvas canvas, Size size) {
    final shape = folderShape(size, tab: tab, rise: _Folder._rise), p = Paint();
    final side = Path()
      ..addRRect(
        RRect.fromLTRBR(
          4,
          _Folder._rise + 6,
          size.width - 4,
          size.height - 4,
          const Radius.circular(5),
        ),
      );
    canvas
      ..drawPath(shape.shift(const Offset(0, -2)), p..color = const Color(0x241C1030))
      ..drawPath(shape, p..color = folderPaper(light, 0xFFE2BE7B))
      ..drawPath(side, p..color = folderPaper(light, 0xFFF0D498));
    final text = TextPainter(
      text: TextSpan(
        text: letter,
        style: T.label.size(13).weight(800).tint(const Color(0xFF6B4A1B)),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text
      ..paint(canvas, Offset(size.width * (.265 * tab + .215) - text.width / 2, 4))
      ..dispose();
  }

  @override
  bool shouldRepaint(_ShutPainter old) => old.light != light || old.letter != letter;
}
