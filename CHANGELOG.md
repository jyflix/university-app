# Changelog

All notable changes to this app. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and the version numbers follow [Semantic Versioning](https://semver.org/).

## [1.2.0] - 2026-12-27

The first public release.

### Added

- Files to install with every release, for Android and for iPhone.
- Tests that use the whole app on an Android emulator and an iPhone simulator. GitHub runs them for
  every change, and all other tests both as on Android and as on an iPhone.
- License, contributing guide, notes on how the code is put together, templates for issues and pull
  requests, and this file.

### Changed

- Phone numbers, courier companies and one brand of noodles in the example campus are made up, so
  that none of them belongs to anybody. Some people have other names.
- Android no longer keeps a copy of the example campus in its backups.
- Every type in the source is documented, and the source is formatted with `dart format`.

### Fixed

- On Android 15, a strip in the colour of the launch screen lay behind the three buttons at the bottom,
  and in the dark the buttons could hardly be seen.
- On an iPhone, the form of a notice, an event or a found thing could flash when it made way for the
  finished page.
- With motion turned off, the library desk and the gate went on to the next person without saying what
  had just been done.
- When two messages came in at once, the first could vanish before anybody had read it.
- A keyboard handed in at lost and found is no longer offered to people who miss their keys.
- In the student's room, only a repair of the fan makes the fan turn unevenly, and the latest repair
  is shown instead of the oldest.
- Undo on the blackboard is no longer used up by touching a word.
- The canteen's day no longer says that the till is empty while orders are paid and waiting.
- A bill that is exactly a week late is filed under "A week or more".
- Flicking a pile of notes up at the cash desk no longer takes notes away.
- The order of a technician's jobs no longer depends on how they came in.

## [1.1.0] - 2026-12-27

### Added

- **Choose your role**: all thirteen roles in one list, each with its sign, what it does and a face.
  One tap is enough.
- **Switch role** and **Sign out** in the settings, on the campus card and in the search.

### Changed

- The app starts faster. The launch screens of Android and iOS show the flower at once, and the
  opening takes about a second and needs no tap.
- Changing roles takes half the time, and the face goes along to the next screen.

### Removed

- The page that showed one role at a time.

## [1.0.0] - 2026-12-25

### Added

- The campus of the fictional Gulmohar University, seen by thirteen people: student, teacher,
  guardian, cafeteria, security, warden, admin, admissions, librarian, transport, accounts, health
  centre and facilities.
- Paper slips that pass from hand to hand between the roles, such as an outpass that a guardian
  signs, a warden stamps and a guard punches.
- For everyone: map, notices, events, people, lost and found, search, messages, calls, campus card
  and help button.
- Light and dark, large text, screen readers, reduced motion, phones and tablets.

[1.2.0]: https://github.com/jyflix/university-app/compare/e7be5b4...v1.2.0
[1.1.0]: https://github.com/jyflix/university-app/compare/fdcf944...e7be5b4
[1.0.0]: https://github.com/jyflix/university-app/tree/fdcf944
