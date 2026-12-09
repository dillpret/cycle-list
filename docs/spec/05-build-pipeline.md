# 05 Android build pipeline

## Summary

A GitHub Actions workflow builds an installable Android APK on every change,
so a build can be downloaded and side-loaded without a local Flutter setup.
Tagged versions are also published as GitHub Releases.

Workflow file: [`.github/workflows/android-apk.yml`](../../.github/workflows/android-apk.yml)

## Changes to existing behaviour

None for the app. Android builds (debug and release) are signed with a
committed LoopNotes key instead of the machine's debug key (CI-02).

## Requirements

### CI-01 Build an APK on every change
Status: Implemented

The workflow must run on pushes to `master`, on pull requests, on tags that
start with `v`, and when started by hand (*Run workflow*). Each run fetches
dependencies, runs `flutter analyze`, runs `flutter test` when tests exist,
and builds a **release** APK with a pinned Flutter version.

The APK is uploaded as a workflow artifact named
`loopnotes-<version>+<build>-<sha>.apk` and kept for 30 days. The run's
summary page shows the file name and version.

Acceptance:
- Given a push to `master`, when the workflow finishes, an APK artifact is
  attached to the run.
- Given a pull request, the same build runs and an APK can be downloaded to
  test the change.
- Given an analyzer error or a failing test, the run fails and no APK is
  uploaded.

### CI-02 Fixed signing key
Status: Implemented

Every Android build, debug or release, local or CI, must be signed with the
key in `cycle_list/android/keystore/loopnotes.jks` (alias and passwords
`loopnotes`, set in `android/app/build.gradle`). The key is committed on
purpose, as in Dillon's other personal apps: LoopNotes is not on the Play
Store, so there is no secret setup, and every APK can install over the last.

CI checks the APK's signature and fails if it was not signed with the
LoopNotes key (certificate `CN=LoopNotes`).

Acceptance:
- Given two APKs from different runs, installing the newer one over the older
  keeps the app's data.
- Given an APK signed with any other key, the run fails.

Note: an APK built before this change was signed with a throwaway debug key.
Moving from such a build needs one uninstall, so export first (IO-01).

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

### CI-04 GitHub Releases
Status: Implemented

When the workflow runs for a `v*` tag and the build succeeds, it must create a
GitHub Release for that tag with the APK attached and auto-generated release
notes. Tags containing a `-` (for example `v1.2.0-beta.1`) are marked as
pre-releases.

On every push to `master`, a rolling pre-release named **Latest master build**
(tag `latest-build`) is updated to that commit, with the APK attached as
`loopnotes-latest.apk`. It is never marked as the repository's latest release,
so the newest version tag stays the default download.

Acceptance:
- Given `git tag v1.2.0 && git push origin v1.2.0`, a release *v1.2.0*
  appears with `loopnotes-1.2.0+<run>-<sha>.apk` attached.
- Given a push to `master`, the *Latest master build* release has that
  build's APK and names its run number and commit.

## Data changes

None.

## Open questions

- Bumping the pinned Flutter version will likely need newer Android Gradle
  Plugin, Gradle and Kotlin versions in `cycle_list/android/`.
