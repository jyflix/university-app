# Build log

Working notes for resuming the build. Removed when the app ships.

- Toolchain: Flutter 3.50.4 in /opt/flutter-sdk/flutter (re-download from storage.googleapis.com if the container was recycled). Import `package:material_ui/material_ui.dart`, never `package:flutter/material.dart`.
- Android SDK host (dl.google.com) is blocked until the user allows it. Ask last, with update_environment.

## Status

- [x] Campus domain in lib/core/campus with flow tests
- [ ] Design system, motion kit, slips, scenes, faces
- [ ] Welcome, role picker, Student (quality reference)
- [ ] Other twelve roles and shared screens (parallel agents)
- [ ] Review and polish
- [ ] Icons, splash, README, preview, Android build
