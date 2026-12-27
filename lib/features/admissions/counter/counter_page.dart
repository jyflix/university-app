import '../../../core/core.dart';
import '../files/files_page.dart';
import 'enquiry_form.dart';
import 'hall.dart';

/// The counter in the Clock Tower: who waits, what for, and what to do with
/// whoever stands in front of you.
class CounterPage extends StatefulWidget {
  const CounterPage({super.key});

  @override
  State<CounterPage> createState() => _CounterPageState();
}

/// What people draw a token for.
enum Errand {
  enquiry('New enquiry', 'Wants to know about a place', Icons.local_florist_rounded),
  papers('Document check', 'Brings papers for a file', Icons.folder_rounded),
  fee('Fee question', 'Accounts knows the answer', Icons.currency_rupee_rounded),
  hostel('Hostel form', 'The warden gives out rooms', Icons.bed_rounded);

  const Errand(this.label, this.line, this.icon);

  /// The name of the errand. [AdmissionStore] keeps it with the token as text.
  final String label;
  final String line;
  final IconData icon;

  static Errand? of(String? why) => values.where((e) => e.label == why).firstOrNull;
}

class _CounterPageState extends State<CounterPage> {
  final _scroll = PageScroll();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _ring() {
    if (_scroll.offset > 4) {
      context.calm
          ? _scroll.jumpTo(0)
          : _scroll.animateTo(0, duration: Moves.settle, curve: Moves.ease);
    }
    _hall.currentState?.ring();
  }

  final _hall = GlobalKey<HallState>();

  void _bye() {
    Buzz.tick(context);
    context.campus.admissions.counterFree();
  }

  void _ask(int n) {
    final store = context.campus.admissions;
    final why = store.counter.where((c) => c.$1 == n).firstOrNull?.$2 ?? store.errand;
    final errand = Errand.of(why);
    say(
      context,
      '$n: ${errand?.line ?? why}',
      icon: errand?.icon ?? Icons.confirmation_number_rounded,
      paper: Paper.canary,
    );
  }

  void _take(Errand e) {
    context.campus.admissions.takeToken(e.label);
    final n = context.campus.admissions.counter.last.$1;
    Buzz.tap(context);
    say(
      context,
      'Number $n is printed',
      icon: Icons.confirmation_number_rounded,
      paper: Paper.canary,
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AdmissionStore>();
    final light = IndoorLight.of(context);
    final queue = store.counter;
    final serving = store.errand == null ? null : store.serving;
    final short =
        MediaQuery.sizeOf(context).height < 720 || MediaQuery.textScalerOf(context).scale(10) > 12;
    final headline = SceneTitle(
      queue.isEmpty
          ? 'Nobody is waiting'
          : '${Fmt.plural(queue.length, 'person', 'people')} waiting',
      above: short ? null : 'The counter',
      below: short
          ? null
          : (queue.isNotEmpty
                ? 'Ring the bell for number ${queue.first.$1}.'
                : (store.hallOpen
                      ? 'New people come in on their own.'
                      : 'The hall fills up at nine.')),
      ink: light.ink,
    );
    return SceneHome(
      title: 'Counter',
      height: 468,
      ink: light.ink,
      controller: _scroll,
      edge: SceneEdge.flat,
      headline: headline,
      scene: Hall(
        key: _hall,
        queue: queue,
        serving: serving,
        clear: SceneTitle.clearOf(context, headline),
        onCall: store.callNext,
        onAsk: _ask,
      ),
      children: [
        const SizedBox(height: 18),
        CampusButton(
          queue.isEmpty ? 'Nobody to call' : 'Call number ${queue.first.$1}',
          icon: Icons.notifications_active_rounded,
          onTap: queue.isEmpty ? null : _ring,
        ),
        if (serving != null) _AtCounter(serving, why: store.errand!, onDone: _bye),
        SectionHead(
          'Waiting',
          trailing: queue.isEmpty
              ? null
              : Text('${queue.length}', style: T.figureSmall.tint(context.hues.inkSoft)),
        ),
        if (queue.isEmpty)
          Text(
            'The bench is empty. Print a token when someone comes in.',
            style: T.body.tint(context.hues.inkSoft),
          ),
        for (final (i, (n, why)) in queue.indexed)
          CampusRow(
            key: ValueKey(n),
            leading: TokenStub(n),
            title: why,
            sub: Errand.of(why)?.line,
            trailing: FaceAvatar(faceOf(n), size: 38, seed: n),
            rule: i < queue.length - 1,
          ),
        const SectionHead('Print a token'),
        Text('For someone who has just come in.', style: T.body.tint(context.hues.inkSoft)),
        const SizedBox(height: 12),
        ChoiceWrap<Errand>(
          options: {for (final e in Errand.values) e: e.label},
          icons: {for (final e in Errand.values) e: e.icon},
          isOn: (_) => false,
          onTap: _take,
        ),
      ],
    );
  }
}

/// A paper token with its number, as it comes off the roll.
class TokenStub extends StatelessWidget {
  const TokenStub(this.number, {super.key, this.size = 46});
  final int number;
  final double size;

  @override
  Widget build(BuildContext context) => MediaQuery.withNoTextScaling(
    child: Transform.rotate(
      angle: (number % 3 - 1) * .04,
      child: SizedBox(
        width: size,
        child: Slip(
          paper: Paper.canary,
          bottom: SlipEdge.zigzag,
          lift: .5,
          padding: EdgeInsets.fromLTRB(2, size * .17, 2, size * .24),
          child: Text(
            '$number',
            textAlign: TextAlign.center,
            style: T.figure.size(size * .5).tint(Hues.slipInk),
          ),
        ),
      ),
    ),
  );
}

/// Whoever stands at the counter, and the button that helps with their errand.
class _AtCounter extends StatelessWidget {
  const _AtCounter(this.number, {required this.why, required this.onDone});
  final int number;
  final String why;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final errand = Errand.of(why);
    return Column(
      key: ValueKey(number),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHead('At the counter', action: 'Done', onAction: onDone),
        CampusRow(
          leading: TokenStub(number),
          title: why,
          sub: errand?.line,
          trailing: FaceAvatar(faceOf(number), size: 46, seed: number),
          rule: false,
        ),
        if (errand != null) const SizedBox(height: 10),
        switch (errand) {
          Errand.enquiry => Builder(
            builder: (context) => CampusButton(
              'Write the enquiry',
              tone: Tone.quiet,
              icon: Icons.edit_note_rounded,
              onTap: () => context.pushPaper(const EnquiryForm(), paper: Paper.buff),
            ),
          ),
          Errand.papers => CampusButton(
            'Find their file',
            tone: Tone.quiet,
            icon: Icons.folder_open_rounded,
            onTap: () => context.push(const FilesPage(stuck: true)),
          ),
          Errand.fee => CampusButton(
            'Ask accounts',
            tone: Tone.quiet,
            icon: Icons.chat_bubble_rounded,
            onTap: () => context.showPerson(context.campus.people.persona(Role.accounts)),
          ),
          Errand.hostel => CampusButton(
            'Ask the warden',
            tone: Tone.quiet,
            icon: Icons.chat_bubble_rounded,
            onTap: () => context.showPerson(context.campus.people.persona(Role.warden)),
          ),
          null => const SizedBox.shrink(),
        },
      ],
    );
  }
}
