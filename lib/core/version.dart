/// The app version shown in Settings.
///
/// Kept in one place instead of reading the pubspec at runtime (that needs a
/// platform plugin and an async call just to print a label). Bump it together
/// with `version:` in pubspec.yaml - the release notes quote the pubspec value.
const kAppVersion = '0.3.0';
