# Releasing

A release needs a new version number, a note in the change log and a signing key. GitHub does the
rest: once [CI](../.github/workflows/ci.yml) has passed on `main`,
[`release.yml`](../.github/workflows/release.yml) builds the app, signs it and publishes it.

## Once: the signing key

Android accepts an update only when it is signed with the same key as the version that is installed.
So the key has to be made once, kept for good, and never put into the repository.

Make one:

```bash
keytool -genkeypair -keystore release.p12 -storetype PKCS12 -alias gulmohar \
  -keyalg RSA -keysize 4096 -validity 10950
```

Put `release.p12` into `android/` and write `android/key.properties` next to it. Git ignores both.

```properties
storeFile=../release.p12
storePassword=...
keyAlias=gulmohar
keyPassword=...
```

From now on `flutter build apk --release` signs with this key. Without the file it uses the debug
key, so the project builds for everybody.

GitHub needs the two files as well. Pack them into a text:

```bash
tar -czf - -C android key.properties release.p12 | base64
```

Save that text as a secret named `ANDROID_SIGNING`, under **Settings → Secrets and variables →
Actions → New repository secret**. Keep a copy in a safe place: a lost key cannot be made again.

## Every time

1. Move what is new in [`CHANGELOG.md`](../CHANGELOG.md) under the new version number.
2. Raise `version` in [`pubspec.yaml`](../pubspec.yaml). In `1.2.0+3`, the part before the plus is
   what people see, and the number after it has to grow with every release.
3. Merge to `main`.

When CI is green, the release workflow sees that this version has not been released yet. It builds
the files, takes the notes from the change log and publishes everything as `v1.2.0`. Without the
secret it builds nothing and says so.

**To try it first,** open **Actions → Release → Run workflow** and tick "Only try it". GitHub then
builds the files and shows the notes, and publishes nothing. The files are at the bottom of the page
of that run. The same button without the tick publishes at once, for example after you have added
the secret.

What the app looked like on the emulator and the simulator is recorded in every run of CI, under
**Artifacts**.

## The stores

- **Google Play** takes an app bundle: `flutter build appbundle --release`. Change `applicationId`
  in `android/app/build.gradle.kts` to an identifier of your own first, for it can never be changed
  afterwards.
- **App Store**: open `ios/Runner.xcworkspace` in Xcode, choose your team and an identifier of your
  own under **Signing & Capabilities**, then `flutter build ipa` and upload the file with Transporter.
