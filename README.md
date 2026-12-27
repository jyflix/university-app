# Gulmohar

[![CI](https://github.com/jyflix/university-app/actions/workflows/ci.yml/badge.svg)](https://github.com/jyflix/university-app/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/jyflix/university-app?color=d8301f)](https://github.com/jyflix/university-app/releases/latest)
[![Flutter 3.50](https://img.shields.io/badge/Flutter-3.50-02569b?logo=flutter)](https://flutter.dev)
[![License: MIT](https://img.shields.io/badge/license-MIT-1e9e60)](LICENSE)

A university campus app for Android and iOS, made with Flutter. Thirteen people keep the place running, from the student and the guardian to the warden, the guard and the cook, and on one phone you can be any of them.

![Five screens: the list of roles, a student's day, the gate, the kitchen, and the hostel at night](docs/pictures/people.png)

The gulmohar is the flame tree that turns many an Indian campus red in May. Gulmohar University is invented, and so are its people, phone numbers and bills. The app needs no server, no account and no permissions: everything happens on the phone, and a fresh campus day starts every morning.

## Get it

**Android 7 or newer:** download the `.apk` from the [latest release](https://github.com/jyflix/university-app/releases/latest) and open it on the phone.

**iPhone and iPad, iOS 15 or newer:** Apple lets an app open only when it is signed. Take the `.ipa` from the same page and install it with [AltStore](https://altstore.io) or [Sideloadly](https://sideloadly.io), which sign it with your own Apple ID, or build it yourself.

### Build it yourself

You need [Flutter](https://docs.flutter.dev/get-started/install) 3.50.4 or newer.

```bash
git clone https://github.com/jyflix/university-app.git
```

```bash
cd university-app && flutter run
```

For Android, `flutter build apk --release` makes a file you can install. For an iPhone you need a Mac with Xcode: open `ios/Runner.xcworkspace`, choose your team and a bundle identifier of your own under **Signing & Capabilities**, then run.

## Three things to do first

1. **Send one slip across the campus.** Choose Student, tap Outpass, fill it in and tear it off. Below the slip it says whose turn it is: open the app as that person. The guardian signs it with a finger, the warden stamps it, the guard punches it and the gate opens.
2. **Order lunch, then cook it.** Order as the student, watch the kitchen for a while, then switch to Cafeteria and pull the ticket off the rail.
3. **Change the time of day.** Tap your face, then the settings, and carry the sun across the sky. Every scene follows: the light, the lamps, the bus, the windows of the hostel.

<p align="center">
  <img src="docs/pictures/slip.gif" width="270" alt="A student opens an outpass, hands it to the guardian with one tap, and the guardian signs it with a finger.">
</p>

To switch roles at any time, tap your face in the top left corner, then **Switch role**. The search in the Campus tab understands whole sentences, such as "my fan is broken" or "I lost my umbrella".

## The people

| Role | Person | What they do here |
| --- | --- | --- |
| Student | Ira Sen | Sees the day as a sky, with classes along the path of the sun. Watches attendance on a flower that can wilt, hands in work, opens results from a sealed envelope, grows a tree while studying. Orders food, borrows books, follows the bus, asks for an outpass, another room, a certificate or the doctor. |
| Teacher | Dr. Kavya Raman | Takes the register by sweeping a finger along the benches. Marks with a red pen, draws on a blackboard the class keeps, asks a question and watches the answers come in, picks someone by spotlight, writes to one class, asks for leave with a colleague as cover. |
| Guardian | Sunil Sen | Flies a kite that shows where Ira is. Signs outpasses with a finger, drops coins into Ira's pot, sets a daily limit, pays bills, reads results, marks and the doctor's notes, comes to visit. |
| Cafeteria | Joseph D’Souza | Pulls tickets from the rail to the stove and on to the counter. Strikes dishes off the chalkboard, pins the special of the day, turns the sign when it gets too much, sees how much the mess has to cook, serves people without a phone. |
| Security | Harpreet Singh | Punches outpasses, and the bar at Banyan Gate lifts. Lets visitors in, keeps the parcel shelf, checks tickets, walks the grounds with a torch, answers calls for help. |
| Warden | Meera Kurup | Looks into Kaveri House window by window. Takes the roll call in one sweep, stamps outpasses, gives out beds, hands repairs to technicians, writes to the house or to one floor. |
| Admin | Dr. Vikram Nayar | Stands behind the great clock and pulls slips out of its gears: papers to seal, offers to seal, leave to decide. Moves classes, finds cover, pins notices, rings the alarm. |
| Admissions | Tashi Bhutia | Grows applicants from seed to flower in a greenhouse, calls numbers at the counter, signs offers that go to the registrar and then off as paper planes. |
| Librarian | Leela Pinto | Stamps books out and takes them back, keeps the shelves and the waiting list, gets books that people miss, sees who sits at which lamp in the reading room. |
| Transport | Ganesh Patil | Walks round the bus, turns the key and drives the route. Counts riders in, tells them when the bus is late, fills the tank. |
| Facilities | Suraj Sawant | Follows a blueprint of the campus from fault to fault, turns the bolts, takes parts from the drawers, switches water, power or Wi-Fi off for a while and tells everyone it concerns. |
| Accounts | Priya Bansal | Fills a jar with the fees of the semester, writes bills, reminds those who are late, takes cash, closes the day. |
| Health centre | Dr. Samuel Ao | Opens the door for the next in line, takes a temperature, writes a mint slip for medicine and rest, finds anyone's file, keeps the jars full. |

Everyone also has the Campus tab: a map to pinch and pan, notices, events with tickets, people, lost and found, search, an identity card on a lanyard, messages, calls, and a help button that alerts the gate, the warden and the doctor.

## How it is made

**One slip, many hands.** Work on this campus travels on coloured paper. An outpass is yellow, a repair is buff, an order is pink, whoever handles it. Each role leaves its own kind of mark: a signature, a stamp, a punch, a seal.

**People are flowers.** Every role has a flower that blooms on this kind of campus in some part of the year. Its colour runs through that person's app, and a new tab opens out of it.

**Places are alive.** Each home screen is one drawn scene that shows what is really going on: the queue at the gate, the tickets on the rail, the lit windows. All of it is painted in code. Apart from the icon and the launch screen there are no image files in the app.

**Motion can be turned down.** With the phone's own setting for less motion, or the switch in Settings, every scene stands still on a good frame. Every gesture has a plain button, with or without motion.

**It is tested.** More than 1,400 tests open every screen as every role, with large text, in the dark and without motion, once as on Android and once as on an iPhone. GitHub then builds the app and uses it on an emulator and a simulator.

[docs/architecture.md](docs/architecture.md) explains how the code is put together, how to add a role or a desk, and how to connect a server.

## Make it your university

- Names, buildings, hostel rules: [`lib/core/campus/university.dart`](lib/core/campus/university.dart)
- People, and the cast you can play: [`lib/core/campus/people.dart`](lib/core/campus/people.dart)
- Classes and rooms: [`lib/core/campus/timetable.dart`](lib/core/campus/timetable.dart)
- Colours and flowers: [`lib/core/design/role_look.dart`](lib/core/design/role_look.dart)

## What is pretend

- Signing in: you pick a role. There are no passwords.
- Payments: no money moves. The bank and UPI steps are described, not run.
- The gate's camera and the book scanner: they show drawn codes and read those.
- Calls and replies: the app plays the other side, and everybody else on campus.
- The bus on the map: it runs on the timetable, not on GPS.

## Take part

Bug reports, corrections and ideas are welcome: see [CONTRIBUTING.md](CONTRIBUTING.md). What changed from version to version is in [CHANGELOG.md](CHANGELOG.md).

## License

[MIT](LICENSE). The typeface is Anek Latin by Ek Type, under the [SIL Open Font License](assets/fonts/OFL.txt).
