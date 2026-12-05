import 'mdd_reader.dart';
import 'random_access_source.dart';

/// Diagnostics intentionally omit paths, entry contents and provider messages.
enum DictMediaIssue {
  missing,
  invalidMedia,
  source,
  protected,
  tooLarge,
  unsupported,
  format,
  playback,
}

class DictMediaException implements Exception {
  final DictMediaIssue issue;
  const DictMediaException(this.issue);
}

DictMediaIssue dictionaryMediaIssue(Object error) {
  if (error is DictMediaException) return error.issue;
  if (error is RandomAccessSourceException) return DictMediaIssue.source;
  if (error is MddFormatException) {
    switch (error.code) {
      case 'MDD_PROTECTED':
        return DictMediaIssue.protected;
      case 'MDD_KEY_LIMIT':
        return DictMediaIssue.tooLarge;
      case 'MDD_VERSION':
      case 'MDD_COMPRESSION':
        return DictMediaIssue.unsupported;
      default:
        return DictMediaIssue.format;
    }
  }
  if (error is FormatException) return DictMediaIssue.format;
  return DictMediaIssue.playback;
}

/// Stable, non-sensitive code shown after a failure so a report can identify
/// the exact stage without attaching dictionary files or paths.
String? dictionaryMediaCode(Object error) {
  if (error is MddFormatException) return error.code;
  if (error is RandomAccessSourceException) return error.code;
  return null;
}
