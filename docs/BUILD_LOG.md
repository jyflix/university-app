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

Five reviewers with one question each. They stopped at the usage limit on 25 December, 05:30 UTC, and go on from here.

- paper (does every slip really travel, test/flows/hands_test.dart): outpass and fees are done. Next: certificates, leave, class changes, attendance, assignments, polls, library, results, messages, the daily limit.
- campus (test/flows/campus_life_test.dart, helper test/support/journey.dart): food and repairs are done. Next: visitors, parcels, gate rounds, hostel, clinic, admissions, bus, lost and found, notices and events, help.
- time: every store has its own file, calendar arithmetic, night and seeds, a new day while the app is open, saving. Next: tests for the new day and for saving, three simulated hours per role, every action twice, a monkey, unused members.
- engine: idle frames, covered tabs, look change, paper route, petals are done. Next: dark and tablet costs, shared motion on film, phones and tablets, platform folders, code and lints.
- client: role change from the card, headline under the bar, faces on all tabs, words and names are done. Next: the teacher's week, the wallet's coin, the paperclip on the clinic token, thin roles (accounts, clinic, facilities), then a new list of ten.
