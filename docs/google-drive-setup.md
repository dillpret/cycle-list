# Google Drive backup: one-time setup

Google Drive backup (spec 07) needs a Google Cloud project that identifies the
app to Google. This is free and takes about 10 minutes. You only do it once.

## Before you start

You need the **SHA-1 fingerprint** of the key that signs the APK. Google
only lets sign-in work from an APK signed with a key you've registered.

- Use the release keystore set up for the GitHub Actions pipeline
  (`ANDROID_KEYSTORE_BASE64` secret). Without it, every CI build is signed
  with a different throwaway key and sign-in will fail.
- Get the fingerprint:

  ```sh
  keytool -list -v -keystore release.jks -alias <your key alias>
  ```

  Copy the line starting `SHA1:`.
- For running locally with `flutter run`, also get the debug key's
  fingerprint: `keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android`.

## Steps

1. Go to <https://console.cloud.google.com/>, create a project (e.g.
   "LoopNotes").
2. **APIs & Services → Library**: search for **Google Drive API** and click
   **Enable**.
3. **Google Auth Platform** (APIs & Services → OAuth consent screen): click
   **Get started**.
   - App name **LoopNotes**, your email as support and contact email.
   - Audience: **External**.
4. **Data Access → Add or remove scopes**: add
   `https://www.googleapis.com/auth/drive.file` and save. This scope only
   covers files the app creates, so Google doesn't require app verification.
5. **Audience**: click **Publish app** to move it to *In production*. (In
   *Testing* mode Google expires the permission every 7 days. If you'd rather
   stay in Testing, add your Gmail address under **Test users**.)
6. **Clients → Create client → Android**:
   - Package name: `com.dillon.loopnotes`
   - SHA-1: the release fingerprint from above.
   - Create a second Android client with the debug fingerprint if you want
     sign-in to work from `flutter run`.
7. **Clients → Create client → Web application**: name it "LoopNotes server",
   no URIs needed. Copy its **Client ID** (ends in
   `.apps.googleusercontent.com`).
8. Put that Web client ID in `cycle_list/lib/src/drive_config.dart`
   (`_committedServerClientId`), or send it to Claude to commit. It is not a
   secret. The Android client IDs are not used in code.

The Drive card appears in Manage on the next build.

## If sign-in fails

- *"Developer console is not set up correctly"* or error 10: the APK's
  signing SHA-1 or package name doesn't match an Android client. Check which
  key signed the APK you installed.
- *"Access blocked"*: the app is in Testing and your account isn't a test
  user, or the Drive API isn't enabled.
