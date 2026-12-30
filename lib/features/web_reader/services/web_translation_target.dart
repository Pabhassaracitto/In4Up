import '../../../core/language/app_language.dart';
import '../../../services/storage_service.dart';

/// Snapshot Read's persisted preference on first Web use. Never configure the
/// shared translation service: each Web request carries an explicit target.
class WebTranslationTarget {
  static const _key = 'web_reader_translation_target_v1';
  final StorageService _storage = StorageService();

  Future<AppLanguage> load() async {
    final saved = _storage.getSetting<Object>(_key);
    if (saved is String) {
      final language = AppLanguageCatalog.maybeFromCode(saved);
      if (language != null) return language;
    }
    final inherited = AppLanguageCatalog.fromCode(
      _storage.getTranslationTargetLanguage(),
      fallback: AppLanguageCatalog.vietnamese,
    );
    await save(inherited);
    return inherited;
  }

  Future<void> save(AppLanguage target) =>
      _storage.saveSetting(_key, target.translationCode);
}
