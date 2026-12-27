# Changelog

All notable changes to this app. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and the version numbers follow [Semantic Versioning](https://semver.org/).

## [1.2.0] - 2026-12-27

The first public release.

### Added

- Tests that use the whole app on an Android emulator and an iPhone simulator, run by GitHub for
  every change.
- A signing key of your own for releases, read from `android/key.properties` or from the
  environment. `docs/releasing.md` tells how.
- License, contributing guide, templates for issues and pull requests, and this file.

### Changed

- Phone numbers, courier companies and one brand of noodles in the example campus are made up, so
  none of them belongs to anybody.
- Some people of the example campus have other names.
- The source is formatted with `dart format`, 100 columns wide, and every public type is documented.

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

[1.2.0]: https://github.com/jyflix/university-app/compare/v1.1.0...v1.2.0
[1.1.0]: https://github.com/jyflix/university-app/compare/v1.0.0...v1.1.0
[1.0.0]: https://github.com/jyflix/university-app/releases/tag/v1.0.0
