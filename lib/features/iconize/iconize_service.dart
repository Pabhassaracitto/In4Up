// lib/features/iconize/iconize_service.dart
//
// ICONIZE-001d — vòng đời engine Iconize cho tầng UI (blueprint mục 3.8).
//
// Singleton ChangeNotifier:
//  - Nạp LƯỜI: chỉ load asset khi user bật toggle lần đầu (không trả chi
//    phí 1.6MB parse cho người không dùng tính năng).
//  - Asset hỏng (magic sai/corrupt) → status = disabled CHO CẢ SESSION +
//    UI hiện badge "tạm tắt do lỗi dữ liệu"; KHÔNG retry loop, KHÔNG crash.
//  - Giữ adapter VocabImageIconSource sống cùng engine; nội dung ảnh user
//    được làm mới qua [refreshVocabIcons] (gọi khi bật toggle / đổi vocab).
//
// Engine vẫn pure function — service này chỉ là chỗ ĐỨNG của nó trong app
// (ephemeral render layer, không ghi gì vào TranslationCache/Hive).

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../../models/word_entry.dart';
import '../translation/data/offline_dictionary.dart';
import 'data/iconize_assets.dart';
import 'data/iconize_binary.dart';
import 'data/vocab_icon_source.dart';
import 'engine/iconize_bridge.dart';
import 'engine/iconize_engine.dart';
import 'engine/iconize_lang_guess.dart';
import 'models/iconize_span.dart';

enum IconizeEngineStatus {
  /// Chưa từng được yêu cầu — toggle chưa bật lần nào trong session.
  idle,

  /// Đang nạp asset (lần bật đầu tiên).
  loading,

  /// Engine sẵn sàng.
  ready,

  /// Asset hỏng — tắt cho cả session (blueprint 3.8), badge ở UI.
  disabled,
}

class IconizeService extends ChangeNotifier {
  static final IconizeService _instance = IconizeService._();

  factory IconizeService() => _instance;

  IconizeService._();

  IconizeEngineStatus _status = IconizeEngineStatus.idle;
  DefaultIconizeEngine? _engine;
  final VocabImageIconSource _vocabSource = VocabImageIconSource();
  Future<void>? _loading;
  int _sourcesRevision = 0;

  IconizeEngineStatus get status => _status;
  bool get isReady => _status == IconizeEngineStatus.ready;
  bool get isDisabled => _status == IconizeEngineStatus.disabled;

  /// Tăng mỗi khi TẬP NGUỒN icon đổi: engine nạp xong, map ảnh user làm
  /// mới (kể cả đổi/xóa ảnh về sau). IconizeSentenceText đưa số này vào
  /// cache key — nhờ vậy notify kèm revision mới buộc tính lại câu, kết
  /// quả cũ không che ảnh vừa nạp (nghiệm thu HUB #355 mục 2: ensureLoaded
  /// và refreshVocabIcons chạy song song, thứ tự về đích không đoán được).
  int get sourcesRevision => _sourcesRevision;

  /// Bundle icon cho tầng render (tra "bundle:<tên>" → bytes SVG).
  IconsBundle? get iconsBundle => _engine?.iconsBundle;

  /// Nạp engine nếu chưa — idempotent, gọi thoải mái từ UI.
  Future<void> ensureLoaded() {
    if (_status == IconizeEngineStatus.ready ||
        _status == IconizeEngineStatus.disabled) {
      return Future.value();
    }
    return _loading ??= _load();
  }

  Future<void> _load() async {
    _status = IconizeEngineStatus.loading;
    notifyListeners();
    final engine = await IconizeAssets.loadEngine(
      userSources: [_vocabSource],
      bridge:
          EnglishBridgeDictionary.fromEnViEntries(OfflineDictionary.entries),
    );
    _engine = engine;
    _status = engine == null
        ? IconizeEngineStatus.disabled
        : IconizeEngineStatus.ready;
    _sourcesRevision++;
    notifyListeners();
  }

  /// Làm mới map ảnh user cho tầng 1 fallback.
  ///
  /// Nhận thẳng List<WordEntry> (caller lấy từ VocabularyProvider) — ở đây
  /// lọc: chỉ ảnh LOCAL (bỏ URL http — offline-first, không fetch trong
  /// render), resolve relative → absolute theo documents dir (cùng quy ước
  /// VocabImageService), kiểm tra file tồn tại NGOÀI vòng render.
  Future<void> refreshVocabIcons(List<WordEntry> words) async {
    try {
      // docsDir resolve LƯỜI: chỉ đụng path_provider khi gặp path tương
      // đối — test thuần dùng path tuyệt đối chạy được không cần plugin.
      String? docsDir;
      final pairs = <MapEntry<String, String>>[];
      for (final w in words) {
        final raw = w.imageUrl?.trim();
        if (raw == null || raw.isEmpty) continue;
        if (raw.startsWith('http://') || raw.startsWith('https://')) continue;
        String abs;
        if (raw.startsWith('/')) {
          abs = raw;
        } else {
          docsDir ??= (await getApplicationDocumentsDirectory()).path;
          abs = '$docsDir/$raw';
        }
        // Kiểm tra tồn tại NGOÀI vòng render (hợp đồng update() đã hứa).
        if (!File(abs).existsSync()) continue;
        pairs.add(MapEntry(w.word, abs));
      }
      _vocabSource.update(pairs);
      _sourcesRevision++;
      if (_status == IconizeEngineStatus.ready) notifyListeners();
    } catch (e) {
      debugPrint('IconizeService.refreshVocabIcons error: $e');
    }
  }

  /// Icon hóa một câu. Trả null khi engine chưa sẵn sàng (UI giữ chữ).
  ///
  /// [declaredLang]: mã nguồn user khai báo ('AUTO'/null → đoán bảo thủ
  /// bằng [guessIconizeLang] — đoán sai chỉ làm mất icon, không icon sai).
  Future<IconizeResult?> iconizeSentence(
    String text, {
    String? declaredLang,
    IconizeDensity density = IconizeDensity.medium,
  }) async {
    final engine = _engine;
    if (engine == null || _status != IconizeEngineStatus.ready) return null;
    return engine.iconize(
      text,
      langCode: guessIconizeLang(text, declared: declaredLang),
      density: density,
    );
  }

  /// Test-only: gắn engine dựng sẵn (fixture asset) không qua rootBundle.
  /// null → về idle. Bump revision + notify như đường nạp thật để test
  /// invalidation hành xử đúng một kiểu với production.
  ///
  /// Engine được DỰNG LẠI với `_vocabSource` đứng đầu userSources — đúng
  /// cách `_load` nối map ảnh user; fixture của test không cần (và không
  /// được) tự biết tới nguồn nội bộ này.
  @visibleForTesting
  void debugSetEngineForTest(DefaultIconizeEngine? engine) {
    _engine = engine == null
        ? null
        : DefaultIconizeEngine(
            concreteness: engine.concreteness,
            iconIndex: engine.iconIndex,
            iconsBundle: engine.iconsBundle,
            lemmatizer: engine.lemmatizer,
            userSources: [_vocabSource, ...engine.userSources],
            bridge: engine.bridge,
          );
    _status =
        engine == null ? IconizeEngineStatus.idle : IconizeEngineStatus.ready;
    _loading = null;
    _sourcesRevision++;
    notifyListeners();
  }
}
