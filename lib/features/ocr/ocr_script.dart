/// App-level script selection, captured once per OCR job (never global state).
enum OcrScript { latin, chinese, devanagari }

OcrScript ocrScriptFromName(String value) => OcrScript.values.firstWhere(
  (script) => script.name == value,
  orElse: () => throw const FormatException('Unknown OCR script'),
);
