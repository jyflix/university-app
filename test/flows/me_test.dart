import 'package:campus/core/core.dart';
import 'package:campus/features/shared/me/emergency.dart';
import 'package:campus/features/shared/me/me.dart';
import 'package:campus/features/shared/me/messages/talks.dart';
import 'package:campus/features/shared/me/takeover/slab_bar.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shots.dart';
import '../support/stage.dart';

typedef _T = ({Campus campus, Session session});

Future<_T> _open(
  WidgetTester tester,
  AppLink link, {
  Role role = Role.student,
  bool calm = false,
  void Function(Campus)? before,
  List<AppLink>? opened,
}) async {
  usePhone(tester, dpr: 1);
  final t = testCampus(role: role);
  before?.call(t.campus);
  await tester.pumpWidget(
    stage(
      campus: t.campus,
      session: t.session,
      calm: calm,
      onLink: (context, link) =>
          opened == null ? context.push(mePage(context, link)!) : opened.add(link),
      child: Builder(builder: (context) => mePage(context, link)!),
    ),
  );
  await settle(tester);
  return t;
}

/// Whatever lies over every page in the app, here over a page with one button.
Future<_T> _app(WidgetTester tester, {Role role = Role.student, VoidCallback? onUnder}) async {
  usePhone(tester, dpr: 1);
  final t = testCampus(role: role);
  await tester.pumpWidget(
    CampusScope(
      campus: t.campus,
      session: t.session,
      child: MaterialApp(
        theme: campusTheme(role, Brightness.light),
        builder: (context, page) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: context.watch<Session>().calm),
          child: Ambient(
            child: LinkScope(
              open: (_, _) {},
              child: Material(
                type: MaterialType.transparency,
                child: EmergencyHost(child: page!),
              ),
            ),
          ),
        ),
        home: Scaffold(
          body: Center(
            child: TextButton(onPressed: onUnder, child: const Text('Under')),
          ),
        ),
      ),
    ),
  );
  await settle(tester);
  return t;
}

/// What everybody has: the card, the inbox, the settings and the calls for help.
void main() {
  setUpAll(loadFonts);

  for (final role in Role.values) {
    testWidgets('every page opens for ${role.name}', (tester) async {
      for (final kind in [
        LinkKind.card,
        LinkKind.inbox,
        LinkKind.thread,
        LinkKind.settings,
        LinkKind.sos,
      ]) {
        await _open(tester, AppLink(kind), role: role, calm: true);
        expect(tester.takeException(), isNull, reason: kind);
      }
    });
  }

  group('card', () {
    testWidgets('a tap turns it over', (tester) async {
      final t = await _open(tester, const AppLink(LinkKind.card));
      final semantics = tester.ensureSemantics();
      await settle(tester, const Duration(seconds: 5));
      final before = find
          .textContaining(t.session.me.blood!, skipOffstage: false)
          .evaluate()
          .length;
      await tester.tapAt(const Offset(195, 420));
      await settle(tester, const Duration(seconds: 3));
      expect(
        find.textContaining(t.session.me.blood!, skipOffstage: false).evaluate().length,
        greaterThan(before),
      );
      semantics.dispose();
    });

    testWidgets('the gate gets a large code, and the card goes back', (tester) async {
      await _open(tester, const AppLink(LinkKind.card));
      await tester.tap(find.text('Show at the gate'));
      await settle(tester);
      expect(find.byType(CodeSquare), findsWidgets);
      await tester.tap(find.text('Clip it back on'));
      await settle(tester);
      expect(find.text('Show at the gate'), findsOneWidget);
    });
  });

  group('inbox', () {
    testWidgets('a tap reads one and opens its page', (tester) async {
      final opened = <AppLink>[];
      final t = await _open(tester, const AppLink(LinkKind.inbox), opened: opened);
      final me = t.session.me.id;
      final fresh = t.campus.inbox.of(me).firstWhere((m) => !m.read);
      final count = t.campus.inbox.unread(me);
      await tester.tap(find.text(fresh.title).first);
      await settle(tester);
      expect(t.campus.inbox.unread(me), count - 1);
      expect(opened, [fresh.link]);
    });

    testWidgets('one is read in the moment in which another lands above it', (tester) async {
      final t = await _open(tester, const AppLink(LinkKind.inbox));
      final inbox = t.campus.inbox, first = inbox.of(Cast.student).firstWhere((i) => !i.read);
      inbox
        ..send(
          to: Cast.student,
          glyph: InboxGlyph.parcel,
          title: 'A box from home',
          body: 'At the gate.',
        )
        ..markRead(first.id);
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.takeException(), isNull);
      await settle(tester);
      expect(find.text('A box from home'), findsWidgets);
    });

    testWidgets('a swipe reads one, the button reads the rest', (tester) async {
      final t = await _open(tester, const AppLink(LinkKind.inbox));
      final me = t.session.me.id;
      final fresh = t.campus.inbox.of(me).firstWhere((m) => !m.read);
      final count = t.campus.inbox.unread(me);
      await tester.drag(find.text(fresh.title).first, const Offset(260, 0));
      await settle(tester);
      expect(t.campus.inbox.unread(me), count - 1);
      if (t.campus.inbox.unread(me) > 0) {
        await tester.tap(find.text('Read all'));
        await settle(tester, const Duration(seconds: 3));
      }
      expect(t.campus.inbox.unread(me), 0);
      expect(find.text('Read all'), findsNothing);
    });
  });

  group('messages', () {
    testWidgets('writing to somebody new starts a conversation', (tester) async {
      final t = await _open(tester, const AppLink(LinkKind.write, Cast.guard), role: Role.guardian);
      final chat = t.campus.chat;
      ChatThread? thread() =>
          chat.of(Cast.guardian).where((t) => t.members.contains(Cast.guard)).firstOrNull;
      expect(thread(), isNull, reason: 'nothing was said yet');
      await tester.enterText(find.byType(EditableText), 'Is the gate open at six?');
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Send'));
      await settle(tester);
      expect(thread()?.lines.single.text, 'Is the gate open at six?');
    });

    testWidgets('typed and quick replies are sent, and the answer shows', (tester) async {
      final t = await _open(tester, const AppLink(LinkKind.thread), role: Role.guardian);
      final me = t.session.me.id;
      final talk = t.campus.chat.of(me).first;
      final other = t.campus.people.byId(talk.other(me));
      await tester.tap(find.text(other.styled).first);
      await settle(tester);
      final before = talk.lines.length;
      await tester.enterText(find.byType(EditableText), 'See you at four');
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Send'));
      await settle(tester);
      expect(talk.lines.last.text, 'See you at four');
      expect(talk.lines.last.fromId, me);
      final quick = quickReplies(me: t.session.me, other: other, last: talk.lines.last).first;
      await tester.tap(find.text(quick));
      await settle(tester);
      expect(talk.lines.length, before + 2);
      expect(talk.lines.last.text, quick);

      t.campus.chat.setTyping(talk.id, other.id, on: true);
      await settle(tester);
      expect(find.text('Writing back'), findsOneWidget);
      t.campus.chat.send(talk.id, other.id, 'Four is good.');
      await settle(tester, const Duration(seconds: 3));
      expect(find.text('Four is good.'), findsWidgets);
      expect(talk.unread(me), 0);
    });

    testWidgets('a new conversation only exists once something is said', (tester) async {
      final t = await _open(tester, const AppLink(LinkKind.thread), role: Role.librarian);
      final threads = t.campus.chat.threads.length;
      await tester.tap(find.bySemanticsLabel('Write to someone'));
      await settle(tester);
      final cook = t.campus.people.persona(Role.cafeteria);
      await tester.enterText(find.byType(EditableText), cook.name);
      await settle(tester);
      await tester.tap(find.text(cook.styled).last);
      await settle(tester);
      expect(t.campus.chat.threads.length, threads);
      await tester.enterText(find.byType(EditableText), 'Two teas for the desk');
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Send'));
      await settle(tester);
      expect(t.campus.chat.threads.length, threads + 1);
      expect(
        t.campus.chat.between(t.session.me.id, cook.id).lines.single.text,
        'Two teas for the desk',
      );
    });
  });

  group('settings', () {
    const link = AppLink(LinkKind.settings);

    testWidgets('dragging the sun moves the campus, and it goes home again', (tester) async {
      final t = await _open(tester, link);
      final clock = t.campus.clock;
      final was = clock.hour;
      // The sun is dragged round the planet, which has the time in its middle.
      final middle = tester.getCenter(find.text('10:20'));
      final sun = await tester.startGesture(middle + const Offset(-65, -140));
      for (var i = 0; i < 12; i++) {
        await sun.moveBy(const Offset(18, 6));
        await tester.pump(const Duration(milliseconds: 40));
      }
      expect(clock.hour, was, reason: 'nothing moves until you let go');
      await tester.pump(const Duration(milliseconds: 300));
      await sun.up();
      await settle(tester);
      expect(clock.hour, greaterThan(was + 1));
      expect(clock.followsDevice, isFalse);
      await tester.tap(find.text('Back to phone time'));
      await settle(tester, const Duration(seconds: 3));
      expect(clock.followsDevice, isTrue);
    });

    testWidgets('an hour is one tap away', (tester) async {
      final t = await _open(tester, link, calm: true);
      await tester.tap(find.text('Lunch'));
      await settle(tester);
      expect(t.campus.clock.hour, closeTo(13, .02));
    });

    testWidgets('look, switches and a fresh day', (tester) async {
      final t = await _open(tester, link);
      await tester.scrollUntilVisible(
        find.text('Dark'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -200));
      await settle(tester);
      await tester.tap(find.text('Dark'));
      await settle(tester);
      expect(t.session.look, ThemeMode.dark);
      await tester.tap(find.text('Vibration'));
      await settle(tester);
      expect(t.session.haptics, isFalse);

      t.campus.safety.broadcast('Stay indoors.', Cast.admin);
      await tester.scrollUntilVisible(
        find.text('Start the day again'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -200));
      await settle(tester);
      await tester.tap(find.text('Start the day again'));
      await settle(tester);
      await tester.tap(find.text('Keep today'));
      await settle(tester);
      expect(t.campus.safety.emergency, isNotNull);
      await tester.tap(find.text('Start the day again'));
      await settle(tester);
      await tester.tap(find.text('Start again'));
      await settle(tester, const Duration(seconds: 5));
      expect(t.campus.safety.emergency, isNull);
    });
  });

  group('help', () {
    testWidgets('letting go early tells nobody', (tester) async {
      final t = await _open(tester, const AppLink(LinkKind.sos));
      final before = t.campus.safety.alerts.length;
      final finger = await tester.startGesture(tester.getCenter(find.text('Hold')));
      await settle(tester, const Duration(milliseconds: 2400));
      await finger.up();
      await settle(tester);
      expect(t.campus.safety.alerts.length, before);
      expect(find.text('You let go. Nobody has been told.'), findsOneWidget);
    });

    testWidgets('three seconds call for help, until you are safe', (tester) async {
      final t = await _open(tester, const AppLink(LinkKind.sos));
      await tester.tap(find.text('I feel unsafe'));
      await tester.tap(find.text('Clock Tower'));
      await tester.pump();
      final finger = await tester.startGesture(tester.getCenter(find.text('Hold')));
      await settle(tester, const Duration(milliseconds: 3300));
      await finger.up();
      await settle(tester);
      final alert = t.campus.safety.alerts.first;
      expect(
        (alert.personId, alert.place, alert.what),
        (t.session.me.id, 'Clock Tower', 'I feel unsafe'),
      );
      expect(find.text('Help is called'), findsWidgets);
      // The route is named after the alert. That is how the app knows not to drop
      // messages about it over its own page.
      expect(
        ModalRoute.of(tester.element(find.text('I am safe now')))!.settings.name,
        '${AppLink(LinkKind.alert, alert.id)}',
      );
      t.campus.safety.respond(alert.id, Cast.guard);
      await settle(tester);
      expect(find.text('${t.campus.people.byId(Cast.guard).first} is on the way'), findsWidgets);
      await tester.tap(find.text('I am safe now'));
      await settle(tester);
      expect(alert.status, AlertStatus.resolved);
      expect(find.text('You are safe'), findsWidgets);
    });

    testWidgets('the warden can go', (tester) async {
      final t = await _open(
        tester,
        const AppLink(LinkKind.alert, 'x'),
        role: Role.warden,
        before: (c) => c.safety.alerts.insert(
          0,
          SosAlert(id: 'x', personId: Cast.student, place: 'Kaveri House', at: c.clock.now),
        ),
      );
      await tester.tap(find.text('I am on my way'));
      await settle(tester);
      expect(t.campus.safety.alert('x').responderId, Cast.warden);
      final finger = await tester.startGesture(
        tester.getCenter(find.textContaining('is safe now')),
      );
      await settle(tester, const Duration(milliseconds: 1500));
      await finger.up();
      await settle(tester);
      expect(t.campus.safety.alert('x').status, AlertStatus.resolved);
    });

    testWidgets('a call that is gone says so', (tester) async {
      await _open(tester, const AppLink(LinkKind.alert, 'nothing'));
      expect(find.text('This call is gone'), findsOneWidget);
    });
  });

  group('takeover', () {
    testWidgets('slide, put aside, open again, all clear', (tester) async {
      var under = 0;
      final t = await _app(tester, onUnder: () => under++);
      final safety = t.campus.safety..broadcast('Leave Banyan Block now.', Cast.guard);
      await settle(tester);
      expect(find.text('Leave Banyan Block now.'), findsOneWidget);
      await tester.tap(find.text('Under'), warnIfMissed: false);
      expect(under, 0);
      await tester.drag(find.text('I am safe'), const Offset(330, 0));
      await settle(tester);
      expect(safety.emergency!.safe, contains(t.session.me.id));
      await tester.tap(find.text('Put it aside'));
      await settle(tester);
      expect(find.text('Put it aside'), findsNothing);
      // The app is usable again under the bar.
      await tester.tap(find.text('Under'));
      expect(under, 1);
      expect(tester.getTopLeft(find.byType(Scaffold)).dy, greaterThan(40));
      await tester.tap(find.text('Leave Banyan Block now.'));
      await settle(tester);
      expect(find.text('Put it aside'), findsOneWidget);
      safety.standDown();
      await settle(tester, const Duration(seconds: 1));
      expect(find.text('All clear'), findsWidgets);
      await settle(tester, const Duration(seconds: 3));
      expect(find.text('All clear'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a long message comes round in the bar, or stands there in full', (tester) async {
      final t = await _app(tester);
      t.campus.safety.broadcast(
        'Leave Banyan Block now. Smoke on the third floor, and the lift does not work. Meet at Palash Grounds.',
        Cast.guard,
      );
      await settle(tester);
      await tester.drag(find.text('I am safe'), const Offset(330, 0));
      await settle(tester);
      await tester.tap(find.text('Put it aside'));
      await settle(tester, const Duration(seconds: 1));
      final seen = <String>{};
      for (var i = 0; i < 12; i++) {
        seen.addAll([
          for (final w in tester.widgetList<Text>(
            find.descendant(of: find.byType(SlabBar), matching: find.byType(Text)),
          ))
            w.data ?? '',
        ]);
        await settle(tester, const Duration(seconds: 1));
      }
      expect(seen, containsAll(['Leave Banyan Block now.', 'Meet at Palash Grounds.']));
      expect(seen.join(' '), contains('lift does not work.'));
      t.session.calm = true;
      await settle(tester);
      expect(find.text(t.campus.safety.emergency!.message), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test('the bar keeps sentences whole while they fit', () {
      bool fits(String s) => s.length <= 30;
      expect(SlabBar.split('Fire. Leave the building. Meet at the gate.', fits), [
        'Fire. Leave the building.',
        'Meet at the gate.',
      ]);
      expect(
        SlabBar.split('The roads on campus are not safe at all until tonight. Stay in.', fits),
        ['The roads on campus are not', 'safe at all until tonight.', 'Stay in.'],
      );
      expect(SlabBar.split('Stay', fits), ['Stay']);
    });

    testWidgets('it covers the next person too, and the sender ends it', (tester) async {
      final t = await _app(tester);
      final safety = t.campus.safety..broadcast('Stay indoors.', Cast.admin);
      await settle(tester);
      await tester.drag(find.text('I am safe'), const Offset(330, 0));
      await settle(tester);
      await tester.tap(find.text('Put it aside'));
      await settle(tester);
      t.session.enter(Role.teacher);
      await settle(tester);
      expect(find.text('I am safe'), findsOneWidget);
      t.session.enter(Role.admin);
      await settle(tester);
      final finger = await tester.startGesture(
        tester.getCenter(find.text('Tell everyone it is over')),
      );
      await settle(tester, const Duration(milliseconds: 1500));
      await finger.up();
      await settle(tester, const Duration(seconds: 4));
      expect(safety.emergency, isNull);
      expect(find.text('Stay indoors.'), findsNothing);
    });

    testWidgets('with calm motion it is there at once and gone at once', (tester) async {
      final t = await _app(tester);
      t.session.calm = true;
      await tester.pump();
      t.campus.safety.broadcast('Stay indoors.', Cast.admin);
      await tester.pump();
      await tester.pump();
      expect(tester.getTopLeft(find.text('Stay indoors.')).dy, greaterThan(0));
      t.campus.safety.standDown();
      await settle(tester, const Duration(milliseconds: 2200));
      expect(find.text('All clear'), findsNothing);
    });

    testWidgets('it keeps quiet in the garden', (tester) async {
      final t = await _app(tester);
      t.campus.safety.broadcast('Stay indoors.', Cast.admin);
      await settle(tester);
      t.session.leave();
      await settle(tester);
      expect(find.text('Stay indoors.'), findsNothing);
      t.session.enter(Role.teacher);
      await settle(tester);
      expect(find.text('Stay indoors.'), findsOneWidget);
    });
  });
}
