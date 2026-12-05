/// Arguments come only from an explicit user command, never model output.
class MascotPdfRequest {
  const MascotPdfRequest({required this.title, this.pageNumber});
  final String title;

  /// Human page number (one based), converted only at the viewer boundary.
  final int? pageNumber;

  bool get isValid =>
      title.trim().isNotEmpty &&
      title.length <= 120 &&
      !RegExp(r'[\r\n/\\:]').hasMatch(title) &&
      !title.contains('..') &&
      (pageNumber == null || (pageNumber! >= 1 && pageNumber! <= 100000));

  /// Quoted titles are data. Anchoring prevents negation, tutorials, compounds
  /// and document excerpts from being normalized into an executable command.
  static MascotPdfRequest? parse(String input) {
    if (RegExp(r'[\r\n]').hasMatch(input.trim())) return null;
    final match = RegExp(
      r'^(?:mở|mo|open)\s+pdf\s+"([^"\r\n]{1,120})"(?:\s+(?:trang|page)\s+([0-9]{1,6}))?[.!]?$',
      caseSensitive: false,
    ).firstMatch(input.trim());
    if (match == null) return null;
    final request = MascotPdfRequest(
      title: match.group(1)!.trim(),
      pageNumber: match.group(2) == null ? null : int.tryParse(match.group(2)!),
    );
    return request.isValid ? request : null;
  }
}
