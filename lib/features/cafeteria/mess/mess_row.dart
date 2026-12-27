import '../../../core/core.dart';
import 'mess_page.dart';
import 'needs.dart';

/// A row with the next meal of the hostel mess and how many are coming. It opens
/// the [MessPage].
class MessRow extends StatelessWidget {
  const MessRow({super.key});

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final canteen = context.watch<CanteenStore>();
    final next = nextSittings(now).first;
    final on = !startOf(next).isAfter(now);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHead('At the mess'),
        CampusRow(
          leading: SizedBox(
            width: 56,
            height: 44,
            child: CustomPaint(painter: _TwoBowls(foodAt(next).take(2).toList())),
          ),
          title: '${next.meal.label} for ${canteen.headcount(next.meal)}',
          sub: listFood(foodAt(next)),
          trailing: Pill(
            on ? 'Now' : Fmt.until(startOf(next), now),
            tone: on ? PillTone.bloom : PillTone.plain,
          ),
          rule: false,
          onTap: () => context.push(const MessPage()),
        ),
      ],
    );
  }
}

class _TwoBowls extends CustomPainter {
  _TwoBowls(this.food);
  final List<String> food;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (i, name) in food.indexed) {
      paintMessFood(canvas, name, Offset(20 + i * 18, 18 + i * 9), 17);
    }
  }

  @override
  bool shouldRepaint(_TwoBowls old) => old.food.join() != food.join();
}
