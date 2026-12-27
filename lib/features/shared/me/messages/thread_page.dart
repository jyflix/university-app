import 'package:flutter/services.dart';

import '../../../../core/core.dart';
import '../help/call_page.dart';
import '../tones.dart';
import 'bubble.dart';
import 'composer.dart';
import 'pinned_slip.dart';
import 'talks.dart';
import 'typing.dart';

/// One conversation. Open it by [id], or by the person to start a new one:
/// the thread is only made when the first line is sent.
class ThreadPage extends StatefulWidget {
  const ThreadPage({super.key, this.id, this.withId}) : assert(id != null || withId != null);
  final String? id;
  final String? withId;

  @override
  State<ThreadPage> createState() => _ThreadPageState();
}

class _ThreadPageState extends State<ThreadPage> {
  final _scroll = PageScroll();

  /// How many lines were there when the page opened, or have settled since. Only
  /// the lines after them move into place.
  int? _known;

  /// The line that is being sent: its number, and where on the screen its words
  /// came from.
  (int, Rect)? _launch;
  bool _settling = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  ChatThread? _find(ChatStore chat, String me) {
    for (final t in chat.threads) {
      if (t.id == widget.id) return t;
      if (widget.withId != null && t.members.contains(me) && t.members.contains(widget.withId)) {
        return t;
      }
    }
    return null;
  }

  void _send(String text, Rect from) {
    final chat = context.campus.chat;
    final me = context.me.id;
    final t = _find(chat, me) ?? chat.between(me, widget.withId!);
    _launch = (t.lines.length, from);
    chat.send(t.id, me, text);
    if (_scroll.hasClients && _scroll.offset > 0) {
      context.calm
          ? _scroll.jumpTo(0)
          : _scroll.animateTo(0, duration: Moves.brisk, curve: Moves.ease);
    }
  }

  /// Counts new lines among the known ones once they have moved into place.
  void _settleLater(int count) {
    if (_settling) return;
    _settling = true;
    Future<void>.delayed(const Duration(milliseconds: 900), () {
      _settling = false;
      if (!mounted) return;
      setState(() {
        _known = count;
        _launch = null;
      });
    });
  }

  /// Opening a conversation reads it, here and in the inbox.
  void _markSeen(ChatThread t, String me) {
    final campus = context.campus;
    final link = AppLink(LinkKind.thread, t.id);
    final mail = [
      for (final i in campus.inbox.of(me))
        if (!i.read && i.link == link) i.id,
    ];
    if (t.unread(me) == 0 && mail.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      campus.chat.markSeen(t.id, me);
      mail.forEach(campus.inbox.markRead);
    });
  }

  @override
  Widget build(BuildContext context) {
    final chat = context.watch<ChatStore>();
    context.watch<InboxStore>();
    final me = context.me;
    final thread = _find(chat, me.id);
    if (thread == null && widget.withId == null) {
      return const GonePage(
        title: 'Messages',
        line: 'This conversation is gone',
        action: 'See all messages',
        link: AppLink(LinkKind.thread),
      );
    }
    final other = context.campus.people.byId(thread?.other(me.id) ?? widget.withId!);
    final lines = thread?.lines ?? const <ChatLine>[];
    final known = _known ??= lines.length;
    final typing = thread != null && chat.typing.contains('${thread.id}:${other.id}');
    if (lines.length > known) _settleLater(lines.length);
    if (thread != null) _markSeen(thread, me.id);
    return Scaffold(
      // Laid out and painted from the bottom up, so that a line on its way out
      // of the field passes over the field and under the name at the top.
      body: Column(
        verticalDirection: VerticalDirection.up,
        children: [
          Composer(
            replies: quickReplies(me: me, other: other, last: lines.lastOrNull),
            hint: 'Write to ${other.first}',
            onSend: _send,
          ),
          Expanded(
            child: lines.isEmpty
                ? _Hello(other)
                : _Lines(
                    id: thread!.id,
                    lines: lines,
                    me: me,
                    other: other,
                    known: known,
                    launch: _launch,
                    typing: typing,
                    seenAt: thread.seen[other.id],
                    scroll: _scroll,
                  ),
          ),
          _Head(other, typing: typing),
        ],
      ),
    );
  }
}

class _Lines extends StatelessWidget {
  const _Lines({
    required this.id,
    required this.lines,
    required this.me,
    required this.other,
    required this.known,
    required this.launch,
    required this.typing,
    required this.seenAt,
    required this.scroll,
  });
  final String id;
  final List<ChatLine> lines;
  final Person me;
  final Person other;
  final int known;
  final (int, Rect)? launch;
  final bool typing;
  final DateTime? seenAt;
  final ScrollController scroll;

  bool _joined(int a, int b) =>
      b < lines.length &&
      a >= 0 &&
      lines[a].fromId == lines[b].fromId &&
      lines[b].at.difference(lines[a].at).inMinutes < 5;

  @override
  Widget build(BuildContext context) {
    final now = context.watchNow();
    final lastMine = lines.lastIndexWhere((l) => l.fromId == me.id);
    return ListView.builder(
      controller: scroll,
      reverse: true,
      clipBehavior: launch == null ? Clip.hardEdge : Clip.none,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(14, 18, 14, 10),
      itemCount: lines.length + 1,
      findChildIndexCallback: (key) => key is ValueKey<int> ? lines.length - key.value : null,
      itemBuilder: (context, at) {
        if (at == 0) return _Typing(other, on: typing);
        final i = lines.length - at;
        final l = lines[i];
        final mine = l.fromId == me.id;
        final first = !_joined(i - 1, i), last = !_joined(i, i + 1);
        final newDay = i == 0 || !sameDay(lines[i - 1].at, l.at);
        final seen =
            typing ||
            (seenAt != null && !seenAt!.isBefore(l.at)) ||
            lines.skip(i).any((x) => x.fromId != me.id);
        return Column(
          key: ValueKey(i),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (newDay)
              Padding(
                padding: EdgeInsets.only(top: i == 0 ? 0 : 20, bottom: 12),
                child: Text(
                  Fmt.day(l.at, now),
                  textAlign: TextAlign.center,
                  style: T.small.weight(600).tint(context.hues.inkSoft),
                ),
              )
            else if (first)
              const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (!mine)
                  SizedBox(
                    width: 38,
                    child: last
                        ? Align(
                            alignment: Alignment.bottomLeft,
                            child: FaceAvatar.of(other, size: 30),
                          )
                        : null,
                  ),
                Expanded(
                  child: Semantics(
                    label: '${mine ? 'You' : other.first}, ${Fmt.time(l.at)}',
                    child: Bubble(
                      l.text,
                      mine: mine,
                      first: first || newDay,
                      fresh: i >= known,
                      from: launch?.$1 == i ? launch!.$2 : null,
                    ),
                  ),
                ),
              ],
            ),
            if (l.about case final link? when context.campus.has(link))
              _Late(
                wait: i >= known,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(mine ? 72 : 46, 7, mine ? 4 : 40, 2),
                  child: PinnedSlip(link),
                ),
              ),
            if (last)
              Padding(
                padding: EdgeInsets.only(top: 4, left: mine ? 0 : 52, right: 4),
                child: _Late(
                  wait: i >= known,
                  child: Text(
                    i == lastMine ? '${Fmt.time(l.at)}. ${seen ? 'Seen' : 'Sent'}' : Fmt.time(l.at),
                    textAlign: mine ? TextAlign.right : TextAlign.left,
                    style: T.tiny.tint(context.hues.inkSoft),
                  ),
                ),
              ),
            // The other person is one of those the app can switch to, so their side
            // of the conversation can be opened.
            if (i == lastMine && Cast.byRole.containsValue(other.id))
              Fold(
                open: !seen,
                alignment: Alignment.topRight,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: _Late(
                    wait: i >= known,
                    child: Press(
                      onTap: () => context.switchTo(other.role, open: AppLink(LinkKind.thread, id)),
                      hint: 'Switches to ${other.role.label}',
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 9, 4, 9),
                        child: Text(
                          'Read it as ${other.first}',
                          style: T.label.tint(context.hues.bloomText),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Hides what stands under a line, such as its time, until the line has moved
/// into place.
class _Late extends StatelessWidget {
  const _Late({required this.wait, required this.child});
  final bool wait;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
    opacity: wait && !context.calm ? 0 : 1,
    duration: context.motion(Moves.brisk),
    child: child,
  );
}

/// The other person's face and a small bubble, while they write.
class _Typing extends StatelessWidget {
  const _Typing(this.other, {required this.on});
  final Person other;
  final bool on;

  @override
  Widget build(BuildContext context) {
    final h = context.hues;
    return Fold(
      open: on,
      alignment: Alignment.topLeft,
      child: Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              FaceAvatar.of(other, size: 30),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                decoration: BoxDecoration(
                  color: h.dark ? h.well : h.paper,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(20),
                    topRight: Radius.circular(20),
                    bottomRight: Radius.circular(20),
                    bottomLeft: Radius.circular(6),
                  ),
                ),
                child: TypingPetals(other.role),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Before the first line: who this is.
class _Hello extends StatelessWidget {
  const _Hello(this.other);
  final Person other;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(Gap.page),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Blossom(RoleLook.of(other.role).flower, size: 132, bloomIn: true, sway: true),
          const SizedBox(height: 18),
          Text(
            'Say something to ${other.first}',
            textAlign: TextAlign.center,
            style: T.heading.tint(context.hues.ink),
          ),
          const SizedBox(height: 5),
          Text(
            'Pick a line below or write your own. ${RoleLook.of(other.role).flowerName} means ${other.role.label.toLowerCase()}.',
            textAlign: TextAlign.center,
            style: T.body.tint(context.hues.inkSoft),
          ),
        ],
      ),
    ),
  );
}

/// The title of a person, on one line. When it does not fit, the part after
/// the comma is left out.
class _Post extends StatelessWidget {
  const _Post(this.title, this.style);
  final String title;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final whole = TextPainter(
        text: TextSpan(text: title, style: style),
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      final fits = whole.width <= box.maxWidth;
      whole.dispose();
      return Text(
        fits ? title : title.split(',').first,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style,
      );
    },
  );
}

/// The top of the page belongs to the other person: their colour, their
/// flower, their face.
class _Head extends StatelessWidget {
  const _Head(this.other, {required this.typing});
  final Person other;
  final bool typing;

  @override
  Widget build(BuildContext context) {
    final fill = roleField(context, other.role);
    final ink = Hues.on(fill);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayFor(onDark: ink == Colors.white),
      child: ClipRect(
        child: ColoredBox(
          color: fill,
          child: Stack(
            children: [
              // Low enough to stay clear of the status bar, whose icons need a
              // plain background.
              Positioned(
                right: -34,
                bottom: -70,
                child: Blossom(RoleLook.of(other.role).flower, size: 138, sway: true),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(8, MediaQuery.paddingOf(context).top + 8, 14, 13),
                child: Row(
                  children: [
                    RoundButton(
                      Icons.arrow_back_rounded,
                      label: 'Back',
                      onTap: () => Navigator.of(context).maybePop(),
                      fill: Colors.transparent,
                      ink: ink,
                    ),
                    const SizedBox(width: 4),
                    FaceAvatar.of(other, size: 48),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            other.styled,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: T.heading.tint(ink),
                          ),
                          const SizedBox(height: 1),
                          typing
                              ? Text('Writing back', style: T.small.tint(ink))
                              : _Post(other.title, T.small.tint(ink)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 56),
                  ],
                ),
              ),
              Positioned(
                right: 14,
                bottom: 15,
                child: RoundButton(
                  Icons.call_rounded,
                  label: 'Call ${other.first}',
                  onTap: () => context.push(CallPage(other)),
                  fill: const Color(0xFFFFF4E2),
                  ink: Hues.slipInk,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
