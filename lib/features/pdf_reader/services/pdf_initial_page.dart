/// All inputs are zero-based. Explicit page zero must override a saved bookmark.
int? resolvePdfInitialPage(Iterable<int?> candidates, int pageCount) {
  for (final candidate in candidates) {
    if (candidate != null && candidate >= 0 && candidate < pageCount) {
      return candidate;
    }
  }
  return null;
}
