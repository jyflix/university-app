import '../../../../core/core.dart';
import '../../../shared/blackboard/board_view.dart';

/// Every blackboard that teachers kept for the student's section, newest class
/// first. A tap on the heading of one opens its class.
class BlackboardsPage extends StatelessWidget {
  const BlackboardsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    final now = context.watchNow();
    final boards = context.watch<BlackboardStore>().forSection(context.me.section!);
    if (boards.isEmpty) {
      return const CampusPage(
        title: 'Blackboards',
        children: [
          EmptyState(
            title: 'Nothing kept yet',
            line: 'What a teacher draws in class comes here, so you need not copy it.',
          ),
        ],
      );
    }
    return CampusPage(
      title: 'Blackboards',
      lead: 'What was drawn in class, newest first.',
      children: [
        for (final (i, (board, c)) in boards.indexed) ...[
          SizedBox(height: i == 0 ? 6 : 26),
          Press(
            onTap: () => context.openLink(AppLink(LinkKind.register, c.id)),
            give: .985,
            hint: 'Opens the class',
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(c.course.name, style: T.lead),
                      const SizedBox(height: 2),
                      Text(
                        '${Fmt.day(c.start, now)}, ${context.campus.people.byId(board.byId).styled}',
                        style: T.small.tint(h.inkSoft),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: h.inkFaint),
              ],
            ),
          ),
          const SizedBox(height: 12),
          BoardView(board, key: ValueKey(board.id)),
        ],
      ],
    );
  }
}
