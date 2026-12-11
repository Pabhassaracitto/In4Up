/// A reader-local preference. Null storage represents the pre-existing reader
/// appearance; this is distinct from an explicit system selection so existing
/// users do not see their reading surface change after an upgrade.
enum ReadBackground {
  system,
  light,
  sepia,
  dark;

  static ReadBackground? fromStorage(String? value) {
    for (final background in values) {
      if (background.name == value) return background;
    }
    return null;
  }
}
