# Contributing

Thank you for looking into this. Bug reports, corrections and ideas are all welcome. For anything
larger than a small fix, open an issue first, so that nobody works for nothing.

Please be kind to each other: see the [code of conduct](CODE_OF_CONDUCT.md).

## Set it up

You need [Flutter](https://docs.flutter.dev/get-started/install) 3.50.4 or newer.

```bash
git clone https://github.com/jyflix/university-app.git
cd university-app
flutter pub get
flutter run
```

There is no server and nothing to configure. [docs/architecture.md](docs/architecture.md) explains
how the app is put together, and how to add a role, a desk or a slip.

## Before you open a pull request

```bash
dart format lib test integration_test
flutter analyze
flutter test
```

GitHub runs the same, every test both as on Android and as on an iPhone, and then uses the app on an
emulator and a simulator. With a device or a simulator of your own you can do that too:

```bash
flutter test integration_test
```

Please keep these in mind:

- **Every gesture has a plain button.** Whoever cannot sign with a finger taps "Sign for me".
- **Everything stands still when asked to.** Read `context.calm` before you animate, and leave the
  scene on a good frame.
- **Large letters, small phones, dark rooms.** Look at your page at 360 × 640 with text at 1.3, and
  in the dark. Most tests can be run that way, see below.
- **Widgets do not change data.** They call an action of a store in `lib/core/campus`, and the store
  tells everybody else.
- **People and companies are made up.** Phone numbers begin with a 1, because none in India does.
- **Comments say what a stranger needs to know**, in plain sentences. Every public type has one.

## Tests

| Folder | What is in there |
| --- | --- |
| `test/campus` | The rules of the university, saving and loading, everything done twice |
| `test/flows` | What each role can do, and every slip from its first hand to its last |
| `test/app` | Every screen, link and search phrase for every role, the back button, midnight, random taps |
| `test/core` | The shared pieces |
| `test/shots` | Pictures of the screens |
| `integration_test` | The whole app on a real device |

Import `test/support/tests.dart` instead of `flutter_test`, so that your test also runs as on an
iPhone. A `Journey` (`test/support/journey.dart`) is the easiest way to write one: it presses, drags and
types where a finger would, and fails when something is covered or off the screen.

Some environment variables help while you work:

```bash
# The same journeys for somebody who wants large letters, a dark screen and no motion.
LOOK=small,dark,calm flutter test test/flows

# Everything as on an iPhone, which changes pages, scrolls and goes back in its own way.
LOOK=iphone flutter test

# Pictures of every step, written to a folder.
PICTURES=1 SHOTS_DIR=/tmp/shots flutter test test/flows/hands_house_test.dart
```

## Commits and pull requests

Write what the change does for the person who uses the app or reads the code, in one short line, and
why below it if that is not obvious. One pull request, one matter. Add a line to `CHANGELOG.md` when
people will notice the change.

By contributing you agree that your work is published under the [MIT License](LICENSE).
