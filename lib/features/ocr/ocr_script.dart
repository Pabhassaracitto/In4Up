/// Script captured per OCR job. A saved preference may prefill a picker only;
/// the selected value is passed explicitly and never changes a running job.
enum OcrScript { latin, chinese, devanagari }

OcrScript ocrScriptFromName(String value) => OcrScript.values.firstWhere(
  (script) => script.name == value,
  orElse: () => throw const FormatException('Unknown OCR script'),
);
