import 'random_access_source.dart';

/// Diagnostics intentionally omit paths, entry contents and provider messages.
enum DictMediaIssue { missing, invalidMedia, source, format, playback }

class DictMediaException implements Exception {
  final DictMediaIssue issue;
  const DictMediaException(this.issue);
}

DictMediaIssue dictionaryMediaIssue(Object error) {
  if (error is DictMediaException) return error.issue;
  if (error is RandomAccessSourceException) return DictMediaIssue.source;
  if (error is FormatException) return DictMediaIssue.format;
  return DictMediaIssue.playback;
}
