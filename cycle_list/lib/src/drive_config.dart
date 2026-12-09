/// Google Drive backup configuration (DRIVE-01).
///
/// Set this to the **Web application** OAuth client ID from the Google Cloud
/// project (it ends in `.apps.googleusercontent.com`). It is not a secret.
/// It can also be supplied at build time with
/// `--dart-define=GOOGLE_SERVER_CLIENT_ID=...`, which takes precedence.
///
/// While it is empty, the Google Drive section is hidden.
const String _committedServerClientId = '';

const String googleServerClientId = String.fromEnvironment(
  'GOOGLE_SERVER_CLIENT_ID',
  defaultValue: _committedServerClientId,
);
