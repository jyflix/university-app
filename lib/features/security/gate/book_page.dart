import '../../../core/core.dart';
import 'gate_words.dart';
import 'ledger.dart';

enum _Way { all, out, into }

/// The whole gate book, newest line first.
class BookPage extends StatefulWidget {
  const BookPage({super.key});

  @override
  State<BookPage> createState() => _BookPageState();
}

class _BookPageState extends State<BookPage> {
  String _query = '';
  _Way _way = _Way.all;
  String? _gate;

  bool _fits(GateEntry e) {
    return (_way == _Way.all || e.into == (_way == _Way.into)) &&
        (_gate == null || e.gate == _gate) &&
        finds(_query, '${e.name} ${e.note}');
  }

  @override
  Widget build(BuildContext context) {
    final gate = context.watch<GateStore>();
    final now = context.watchNow();
    final look = LedgerLook(context);
    final all = [
      for (final e in gate.book)
        if (_fits(e)) e,
    ];
    // Day headings sit between the lines.
    final lines = <Object>[
      for (final (i, e) in all.indexed) ...[
        if (i > 0 && !sameDay(all[i - 1].at, e.at)) dateOnly(e.at),
        e,
      ],
    ];
    final high = LedgerPage.row(context);
    return CampusPage(
      title: 'Gate book',
      lead: '${countToday(gate)}.',
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(Gap.page, 4, Gap.page, 16),
          sliver: SliverList.list(
            children: [
              SearchField(
                hint: 'A name or a pass number',
                onChanged: (v) => setState(() => _query = v),
              ),
              const SizedBox(height: 12),
              ChoiceBar<_Way>(
                options: const {_Way.all: 'All', _Way.out: 'Out', _Way.into: 'In'},
                value: _way,
                onChanged: (v) => setState(() => _way = v),
              ),
              const SizedBox(height: 12),
              ChoiceWrap<String>(
                options: const {
                  University.mainGate: University.mainGate,
                  University.sideGate: University.sideGate,
                },
                isOn: (g) => _gate == g,
                onTap: (g) => setState(() => _gate = _gate == g ? null : g),
              ),
            ],
          ),
        ),
        if (lines.isEmpty)
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.page),
            sliver: SliverToBoxAdapter(
              child: EmptyState(
                title: gate.book.isEmpty ? 'A fresh book' : 'Nothing like that',
                line: gate.book.isEmpty
                    ? 'The first person through the gate gets the first line.'
                    : 'Nobody in the book fits ${_query.trim().isEmpty ? 'this choice' : '“${_query.trim()}”'}. The oldest line is from ${Fmt.dayIn(gate.book.last.at, now)}.',
              ),
            ),
          )
        else ...[
          SliverToBoxAdapter(
            child: Container(
              height: 7,
              margin: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: look.cloth,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(9)),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            sliver: SliverToBoxAdapter(child: _Sheet(look, child: const LedgerHead())),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            sliver: SliverList.builder(
              itemCount: lines.length,
              findChildIndexCallback: (key) {
                final i = lines.indexWhere((l) => l is GateEntry && ValueKey(l.id) == key);
                return i < 0 ? null : i;
              },
              itemBuilder: (context, i) => switch (lines[i]) {
                final GateEntry e => _Sheet(
                  look,
                  key: ValueKey(e.id),
                  child: SizedBox(
                    height: high,
                    child: LedgerRow(
                      e,
                      fresh: i == 0,
                      onTap: context.campus.people.find(e.personId) == null
                          ? null
                          : () => context.showPerson(context.campus.people.byId(e.personId!)),
                    ),
                  ),
                ),
                final DateTime d => _Sheet(
                  look,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(LedgerPage.margin + 11, 16, 12, 7),
                    child: Text(Fmt.day(d, now), style: T.heading.tint(Hues.slipInk)),
                  ),
                ),
                _ => null,
              },
            ),
          ),
          SliverToBoxAdapter(
            child: Container(
              height: 11,
              margin: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: look.cloth,
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(9)),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// A strip of the page between the cloth edges.
class _Sheet extends StatelessWidget {
  const _Sheet(this.look, {super.key, required this.child});
  final LedgerLook look;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: look.paper,
      border: Border.symmetric(vertical: BorderSide(color: look.cloth, width: 5)),
    ),
    child: Stack(
      children: [
        Positioned(
          left: LedgerPage.margin,
          top: 0,
          bottom: 0,
          width: 1.4,
          child: ColoredBox(color: look.margin),
        ),
        child,
      ],
    ),
  );
}
