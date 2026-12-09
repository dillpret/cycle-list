# 05 Android build pipeline

## Summary

A GitHub Actions workflow builds an installable Android APK on every change,
so a build can be downloaded and side-loaded without a local Flutter setup.
Tagged versions are also published as GitHub Releases.

Workflow file: [`.github/workflows/android-apk.yml`](../../.github/workflows/android-apk.yml)

## Changes to existing behaviour

None for the app. The Android release build type now uses a release signing
key when one is configured (CI-02); without it, it still uses the debug key as
before.

## Requirements

### CI-01 Build an APK on every change
Status: Implemented

The workflow must run on pushes to `master`, on pull requests, on tags that
start with `v`, and when started by hand (*Run workflow*). Each run fetches
dependencies, runs `flutter analyze`, runs `flutter test` when tests exist,
and builds a **release** APK with a pinned Flutter version.

The APK is uploaded as a workflow artifact named
`loopnotes-<version>+<build>-<sha>.apk` and kept for 30 days. The run's
summary page shows the file name, version and which key signed it.

Acceptance:
- Given a push to `master`, when the workflow finishes, an APK artifact is
  attached to the run.
- Given a pull request, the same build runs and an APK can be downloaded to
  test the change.
- Given an analyzer error or a failing test, the run fails and no APK is
  uploaded.

### CI-02 Release signing
Status: Implemented

If the repository secret `ANDROID_KEYSTORE_BASE64` is set, the APK must be
signed with that keystore, using `ANDROID_KEYSTORE_PASSWORD`,
`ANDROID_KEY_ALIAS` and `ANDROID_KEY_PASSWORD`. The keystore and
`key.properties` exist only during the run and are never committed.

If the secret is not set, the APK is signed with the runner's debug key and
the run shows a warning. Debug keys differ between runs, so such an APK
cannot be installed over a previous one without uninstalling first (which
deletes local data; export first, IO-01).

Acceptance:
- Given the four secrets are set, two APKs from different runs install over
  each other and keep the app's data.
- Given no secrets, the build still succeeds and shows the warning.

### CI-03 Versioning
Status: Implemented

The build number (Android `versionCode`) is the workflow run number, so each
new APK is newer than the last. The version name comes from the tag with the
leading `v` removed (`v1.2.0` gives `1.2.0`), or from `pubspec.yaml` for
untagged builds.

Acceptance:
- Given tag `v1.2.0` on run 42, the APK reports version `1.2.0 (42)`.
- Given a push to `master` with pubspec version `1.0.0+1` on run 43, the APK
  reports version `1.0.0 (43)`.

### CI-04 GitHub Release on tags
Status: Implemented

When the workflow runs for a `v*` tag and the build succeeds, it must create a
GitHub Release for that tag with the APK attached and auto-generated release
notes. Tags containing a `-` (for example `v1.2.0-beta.1`) are marked as
pre-releases.

Acceptance:
- Given `git tag v1.2.0 && git push origin v1.2.0`, a release *v1.2.0*
  appears with `loopnotes-1.2.0+<run>-<sha>.apk` attached.

## Data changes

None.

## Open questions

- Should the release key be created now? Until it is, every CI APK is
  debug-signed (CI-02). To set it up: `keytool -genkey -v -keystore
  release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias loopnotes`,
  then add `base64 -w0 release.jks` as `ANDROID_KEYSTORE_BASE64` plus the
  three password and alias secrets.
- Bumping the pinned Flutter version will likely need newer Android Gradle
  Plugin, Gradle and Kotlin versions in `cycle_list/android/`.
