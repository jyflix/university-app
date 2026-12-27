# Gulmohar

A campus app for Android and iOS, built with Flutter. One university, thirteen people who keep it running, and one phone you can use as any of them.

![Five screens: the list of roles, a student's day, the gate, the kitchen, and the hostel at night](docs/pictures/people.png)

Gulmohar University is invented. So are its students, its staff, its phone numbers and its bills. The app needs no server and no account: everything happens on the phone, and a fresh campus day starts every morning.

## Try it

You need Flutter 3.50.4 or newer.

```bash
flutter pub get
```

```bash
flutter run
```

For Android, `flutter build apk --release` makes a file you can install. For iOS you need a Mac with Xcode: open `ios/Runner.xcworkspace`, choose your team under Signing, then run. The app needs Android 7 or iOS 15, on a phone or a tablet.

## Three things to do first

1. **Send one slip across the campus.** Choose Student, tap Outpass, fill it in and tear it off. Below the slip it says whose turn it is: open the app as that person. The guardian signs it with a finger, the warden stamps it, the guard punches it and the gate opens.
2. **Order lunch, then cook it.** Order as the student, watch the kitchen for a while, then switch to Cafeteria and pull the ticket off the rail.
3. **Change the time of day.** Tap your face, then the settings, and carry the sun across the sky. Every scene follows: the light, the lamps, the bus, the windows of the hostel.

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
| Admin | Dr. Farhan Naqvi | Stands behind the great clock and pulls slips out of its gears: papers to seal, offers to seal, leave to decide. Moves classes, finds cover, pins notices, rings the alarm. |
| Admissions | Tashi Bhutia | Grows applicants from seed to flower in a greenhouse, calls numbers at the counter, signs offers that go to the registrar and then off as paper planes. |
| Librarian | Leela Pinto | Stamps books out and takes them back, keeps the shelves and the waiting list, gets books that people miss, sees who sits at which lamp in the reading room. |
| Transport | Ganesh Patil | Walks round the bus, turns the key and drives the route. Counts riders in, tells them when the bus is late, fills the tank. |
| Facilities | Imran Sheikh | Follows a blueprint of the campus from fault to fault, turns the bolts, takes parts from the drawers, switches water, power or Wi-Fi off for a while and tells everyone it concerns. |
| Accounts | Priya Bansal | Fills a jar with the fees of the semester, writes bills, reminds those who are late, takes cash, closes the day. |
| Health centre | Dr. Samuel Ao | Opens the door for the next in line, takes a temperature, writes a mint slip for medicine and rest, finds anyone's file, keeps the jars full. |

Everyone also has the Campus tab: a map to pinch and pan, notices, events with tickets, people, lost and found, search, an identity card on a lanyard, messages, calls, and a help button that alerts the gate, the warden and the doctor.

## How it is made

**One slip, many hands.** Work on this campus travels on coloured paper. An outpass is yellow, a repair is buff, an order is pink, whoever handles it. Each role leaves its own kind of mark: a signature, a stamp, a punch, a seal.

**People are flowers.** Every role has a flower that blooms on this kind of campus in some part of the year. Its colour runs through that person's app, and a new tab opens out of it.

**Places are alive.** Each home screen is one drawn scene that shows real state: the queue at the gate, the tickets on the rail, the lit windows. All of it is painted in code. Apart from the icon there are no image files in the app.

**Motion can be turned down.** With the phone's own setting for less motion, or the switch in Settings, every scene stands still on a good frame. Every gesture has a plain button, with or without motion.

```
lib/
  app/        the opening, the list of roles, tabs, the change between people
  core/
    campus/   the university itself: one store for each desk, clock, inbox, live campus
    design/   type, colours, themes, one look per role
    motion/   springs, ambient time, press, petals, rolling numbers, lists that make room
    slips/    paper, pads, ink, stamps, forms
    scene/    sky, land, road, people standing about
    props/    things several roles see: books, dishes, tools, the reading room
    ui/       buttons, fields, lists, sheets, toasts, links
  features/   one folder per role, and shared/ for what everyone has
test/
  campus/     rules of the university, saving, everything done twice
  flows/      what each role can do, and every slip from its first hand to its last
  app/        every screen, link and search phrase for every role, the back button, midnight, random monkeys
  core/       the shared pieces
  shots/      pictures of the screens
```

**State.** Each desk of the university is a store: `OutpassStore`, `CanteenStore`, `LibraryStore` and so on. Widgets read stores and call their actions; nothing else changes data. When Joseph marks an order ready, Ira's phone knows, because both read the same store.

**The rest of the campus.** `LiveCampus` plays everyone you are not. The kitchen cooks, buses run by the timetable, classmates vote, people come to your desk. It leaves the big decisions to you.

**Links.** Notices, search and messages open pages with an `AppLink`, for example an outpass and its number. Every role has a page for every kind of link, and a test checks it.

## Make it your university

- Names, buildings, hostel rules: `lib/core/campus/university.dart`.
- People and the cast you can play: `lib/core/campus/people.dart`.
- Classes and rooms: `lib/core/campus/timetable.dart`.
- Colours and flowers: `lib/core/design/role_look.dart`.

## Connect a server

The stores are the seam. Each one has `toJson` and `fromJson`, and saves through `commit`. To go live, load the stores from your API in `Campus.open`, send the action in each store method, and let your server's events call `fromJson`. Signing in happens in `Session.enter`, which now accepts anyone. Roles must then come from the server, not from the phone.

## What is pretend

- Signing in: you pick a person. There are no passwords.
- Payments: no money moves. The bank and UPI steps are described, not run.
- The gate's camera and the book scanner: they show drawn codes and read those.
- Calls and replies: the other side is played by the app.
- The bus on the map: it runs on the timetable, not on GPS.
- Class votes and the other people's work: played by `LiveCampus`.

## Check it

```bash
flutter analyze
```

```bash
flutter test
```

To see the pictures the tests take, set `SHOTS_DIR` to a folder first.

## Credits

The typeface is Anek Latin by Ek Type, under the SIL Open Font License (`assets/fonts/OFL.txt`).
