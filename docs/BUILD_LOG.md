# Build log

Working notes for resuming the build. Removed when the app ships.

- Toolchain: Flutter 3.50.4 in /opt/flutter-sdk/flutter (re-download from storage.googleapis.com if the container was recycled). Import `package:material_ui/material_ui.dart`, never `package:flutter/material.dart`.
- Android SDK host (dl.google.com) is blocked until the user allows it. Ask last, with update_environment.
- Screens are built in two waves of parallel builders. Each area only writes in its own folder under lib/features, with pictures in test/shots/<area>_test.dart and flows in test/flows/<area>_test.dart.

## Status

- [x] Campus domain in lib/core/campus with flow tests
- [x] Design system, motion kit, slips, scenes, faces
- [x] Opening, role garden, app shell, tablet frame, app icon, splash
- [x] Student: Today and outpass (the reference for everything else)
- [x] Wave one: study, living, errands, places, me, requests, teacher, guardian
- [x] Shared pieces moved into lib/core (scene pages, trails, figures, props, handwriting, person links)
- [x] Wave two: cafeteria, security, warden, admin, admissions, librarian, movement (transport and facilities), office (accounts and health)
- [x] Wave two integrated: reports worked in, every link, screen and sentence of the search checked for every role
- [x] Review and polish, round one: seven area reviewers, and what they reported about lib/core worked in
- [ ] Review and polish, round two: five reviewers who look at the app as a whole (workflow run wf_29558126-a75; briefs in the scratchpad under brief/round_two.md, their diaries under notes/round2)
- [ ] README, video, preview, Android build

## Round two, where it stands

Two sittings of five reviewers are done: every journey from hand to hand has been walked and has a test, every role was looked at, time, saving, frames, sizes and platforms were gone through. The closing round is running (workflow run wf_5262a935-edc, started 25 December, 11:16 UTC): three finishers.

- engine: failing tests of test/app and test/campus, lists that change (lib/core/motion/glide.dart), monkeys, clock changes, unused code, test times, platform folders.
- campus: failing tests of test/flows and test/shots, everything built on the second day looked at again, calm, messages on both sides, handoffs.
- client: moments of success, all tabs and pages once more, every word, first contact on film.

After that the lead: whole suite, README from the draft, demo film, web preview, Android build.
