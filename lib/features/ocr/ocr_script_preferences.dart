import 'package:shared_preferences/shared_preferences.dart';

import 'ocr_script.dart';

/// Remembers the user's last valid OCR script as a picker prefill only.
///
/// Each OCR operation still captures its own [OcrScript] and passes it through
/// the job/request; this preference never changes an in-flight job.
class OcrScriptPreferences {
  OcrScriptPreferences._();

  static const key = 'ocr_last_selected_script';

  static Future<OcrScript> readLastUsed() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final raw = preferences.getString(key);
      if (raw == null) return OcrScript.latin;
      return ocrScriptFromName(raw);
    } on Object catch (_) {
      // Missing, stale, wrongly typed, or corrupt preference must not break OCR.
      return OcrScript.latin;
    }
  }

  /// Preference persistence is best-effort; storage failure must not block OCR.
  static Future<void> remember(OcrScript script) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(key, script.name);
    } on Object catch (_) {
      // OCR still proceeds with the already captured per-job script.
    }
  }
}
