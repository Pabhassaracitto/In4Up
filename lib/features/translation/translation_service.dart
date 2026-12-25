// ignore_for_file: unnecessary_const, unused_field, unnecessary_getters_setters
import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:in4up_ai/in4up_ai.dart' show AiRouteMode;
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/language/app_language.dart';
import '../../models/learning_activity.dart';
import '../../services/learning_activity_service.dart';
import '../tts/auto_language_identifier.dart';
import 'cache/translation_cache.dart';
import 'engines/deeplx_endpoint.dart';
import 'engines/deeplx_engine.dart';
import 'engines/google_free_engine.dart';
import 'engines/libre_engine.dart';
import 'engines/mymemory_engine.dart';
import 'engines/offline_engine.dart';
import 'engines/hymt_chunking.dart';
import 'engines/hymt_engine.dart';
import 'engines/hymt_prompts.dart';
import 'engines/llm_mt_engine.dart';
import 'engines/mlkit_engine.dart';
import 'engines/translation_engine.dart';
import 'glossary/glossary_store.dart';
import 'glossary/protect_tokens.dart';
import 'glossary/translation_glossary.dart';
import 'mixed_language_segmenter.dart';
import 'mlkit_pack_downloads.dart';
import 'translation_link_guard.dart';
import 'translation_engine_priority.dart';

/// Translation orchestration with automatic source detection and engine
/// fallback. Language metadata comes from the same 26-language catalog used
/// by app settings and TTS.
///
/// Pipeline (bắt buộc — một pipeline duy nhất):
///   1. TranslationCache (MD5, key ổn định)
///   2. GLOSSARY longest-match + protect-tokens (thay thuật ngữ bằng
///      `__G{n}__`) — TẦNG CHUYÊN NGỮ, chạy TRƯỚC mọi engine
///   3. Engine câu — mặc định THÔNG MINH: ONLINE trước (Google Free/
///      DeepLX/MyMemory/Libre, nếu có mạng + không khóa "chỉ offline"),
///      LLM API (WP3/API-004, chèn theo routing — xem LlmMtEngine),
///      fallback OFFLINE: Hy-MT GGUF (nếu chọn/có model) → ML Kit
///   4. OfflineEngine từ điển từ (last resort, chỉ EN → VI)
///   → restore placeholder → cache lưu CÂU ĐÃ RESTORE.
///
/// HI ↔ VI: pivot qua EN (2 bước + glossary hai đầu) khi đủ model ML Kit.
class TranslationService extends ChangeNotifier {
  TranslationService._({
    List<TranslationEngine>? onlineEngines,
    TranslationEngine? offlineEngine,
    TranslationEngine? mlkitEngine,
    LlmMtEngine? llmMtEngine,
    Glossary? glossary,
    bool? networkAvailable,
    SharedPreferences? preferences,
    AutoLanguageIdentifier? languageIdentifier,
  })  : languageIdentifier = languageIdentifier ?? AutoLanguageIdentifier.instance,
        _cache = TranslationCache(),
        _engines = onlineEngines ?? <TranslationEngine>[],
        _offlineEngine = offlineEngine ?? OfflineEngine(),
        _mlkit = mlkitEngine ?? MlKitEngine(),
        _hymt = onlineEngines == null ? HyMtEngine.instance : null,
        _llmMt = onlineEngines == null
            ? (llmMtEngine ?? LlmMtEngine.instance)
            : llmMtEngine,
        _glossary = glossary ?? const Glossary(const <GlossaryEntry>[]),
        _glossaryStore = glossary == null ? GlossaryStore() : null,
        _persistPrefs = onlineEngines == null || preferences != null,
        _injectedPreferences = preferences,
        _injectedNetwork = networkAvailable {
    if (onlineEngines == null) {
      _initEngines();
    }
    _settingsReady =
        _persistPrefs ? _loadOfflineOnlyPref() : Future<void>.value();
    final store = _glossaryStore;
    if (store != null) {
      // Fire-and-forget: không block UI; translateText sẽ ensureInit lại.
      unawaited(store.ensureInit());
      _glossarySub = store.changes.listen((_) => _onGlossaryChanged());
    }
  }

  static final TranslationService _instance = TranslationService._();
  static TranslationService? _instanceForTest;
  factory TranslationService() => _instanceForTest ?? _instance;

  /// Keep real renderers/shells on the injected service in widget tests too.
  /// Without this, a display-only call to the factory boots Hive, provider
  /// storage and platform-channel timers in the test's fake-async zone.
  @visibleForTesting
  static void debugSetInstance(TranslationService? service) {
    _instanceForTest = service;
  }

  /// Constructor test DUY NHẤT (không phải singleton): inject engine,
  /// glossary, network. Không chạm Hive/asset/SharedPreferences.
  factory TranslationService.forTest({
    List<TranslationEngine> onlineEngines = const <TranslationEngine>[],
    TranslationEngine? offlineEngine,
    TranslationEngine? mlkitEngine,
    LlmMtEngine? llmMtEngine,
    Glossary? glossary,
    bool networkAvailable = false,
    SharedPreferences? preferences,
    AutoLanguageIdentifier? languageIdentifier,
  }) {
    return TranslationService._(
      onlineEngines: onlineEngines,
      offlineEngine: offlineEngine,
      mlkitEngine: mlkitEngine,
      llmMtEngine: llmMtEngine,
      glossary: glossary ?? const Glossary(const <GlossaryEntry>[]),
      networkAvailable: networkAvailable,
      preferences: preferences,
      languageIdentifier: languageIdentifier ??
          AutoLanguageIdentifier(platformSupported: false),
    );
  }

  final AutoLanguageIdentifier languageIdentifier;

  final TranslationCache _cache;
  final List<TranslationEngine> _engines;
  final TranslationEngine _offlineEngine;
  final TranslationEngine _mlkit;
  final HyMtEngine? _hymt;

  /// Engine LLM API (WP3/API-004) — singleton app luôn có (tự fail nhanh
  /// `no_provider` khi chưa cấu hình); instance forTest chỉ có khi inject.
  final LlmMtEngine? _llmMt;
  Glossary _glossary;
  final GlossaryStore? _glossaryStore;
  final bool? _injectedNetwork;

  /// XLAT-DEEPLX-001: chỉ instance singleton (app) mới đọc/ghi
  /// SharedPreferences — instance forTest không chạm (đúng hợp đồng test).
  final bool _persistPrefs;
  final SharedPreferences? _injectedPreferences;
  late final Future<void> _settingsReady;
  Future<void> _pendingSettingsWrite = Future<void>.value();
  bool _offlineOnlyChanged = false;
  bool _offlinePrefChanged = false;
  bool _priorityChanged = false;
  bool _deeplxConfigured = false;
  bool _llmRunsFirst = false;
  String _llmPolicyTag = '';
  List<String>? _enginePriority;
  int _activeEngineToken = 0;

  Future<SharedPreferences> _preferences() async =>
      _injectedPreferences ?? await SharedPreferences.getInstance();

  /// One initialization future shared by UI and requests. A slow startup read
  /// cannot overwrite a newer user selection.
  Future<void> get settingsReady => _settingsReady;

  @visibleForTesting
  Future<void> get settingsSaved => _pendingSettingsWrite;

  static const enginePriorityPrefKey = 'translation_engine_priority_v1';

  /// null is the legacy automatic order (including Server & API's LLM route).
  /// Once explicitly reordered, stable ids are persisted, never display names.
  List<String>? get savedEnginePriority => _enginePriority;

  List<TranslationEngine> get engineChoices {
    final candidates = <TranslationEngine>[
      ..._engines,
      if (_hymt != null) _hymt!,
      _mlkit,
      if (_llmMt != null) _llmMt!,
    ];
    if (_enginePriority == null && _llmRunsFirst && _llmMt != null) {
      candidates.remove(_llmMt);
      candidates.insert(0, _llmMt!);
    }
    return List.unmodifiable(orderTranslationEngines(
      candidates,
      _enginePriority,
      idOf: (engine) => engine.id,
    ));
  }

  List<TranslationEngine> get _routingEngines => <TranslationEngine>[
        for (final engine in engineChoices)
          if ((!_offlineOnly || !_isOnline(engine)) &&
              !(engine.id == 'hymt' &&
                  _offlineEnginePref == HyMtOfflinePreference.mlkit) &&
              !(engine.id == 'mlkit' &&
                  _offlineEnginePref == HyMtOfflinePreference.hymt))
            engine,
        _offlineEngine,
      ];

  bool _isOnline(TranslationEngine engine) =>
      _engines.contains(engine) || identical(engine, _llmMt);

  String get selectedEngineId => _routingEngines.first.id;
  String get selectedEngineName => _routingEngines.first.name;

  void setEnginePriority(Iterable<String> ids) {
    _priorityChanged = true;
    _enginePriority = normalizeTranslationEnginePriority(ids);
    _saveRoutingSettings();
    notifyListeners();
  }

  void resetEnginePriority() {
    _priorityChanged = true;
    _enginePriority = null;
    _saveRoutingSettings();
    notifyListeners();
  }

  /// An explicit online selection is also explicit consent to leave offline-only
  /// mode. Dragging a row NEVER changes that privacy/network gate.
  void preferEngine(String id) {
    final match = engineChoices.where((engine) => engine.id == id);
    if (match.isEmpty) return;
    final engine = match.first;
    _priorityChanged = true;
    _enginePriority = normalizeTranslationEnginePriority([
      id,
      ...engineChoices.map((engine) => engine.id),
    ]);
    if (_isOnline(engine)) {
      _offlineOnlyChanged = true;
      _offlineOnly = false;
    } else if (id == 'hymt' || id == 'mlkit') {
      _offlinePrefChanged = true;
      _offlineEnginePref = HyMtOfflinePreference.auto;
    }
    _saveRoutingSettings();
    notifyListeners();
  }

  void _saveRoutingSettings() {
    if (!_persistPrefs) return;
    final order = _enginePriority;
    final offline = _offlineOnly;
    final preference = _offlineEnginePref;
    final writeOrder = _priorityChanged;
    final writeOffline = _offlineOnlyChanged;
    final writePreference = _offlinePrefChanged;
    // Serialize rapid drag/drop/selection writes; restart must see the LAST
    // order, not whichever asynchronous preference write happened to finish.
    _pendingSettingsWrite = _pendingSettingsWrite.then((_) async {
      await settingsReady;
      final prefs = await _preferences();
      if (writeOrder) {
        if (order == null) {
          await prefs.remove(enginePriorityPrefKey);
        } else {
          await prefs.setStringList(enginePriorityPrefKey, order);
        }
      }
      if (writeOffline) await prefs.setBool(_offlineOnlyPrefKey, offline);
      if (writePreference) {
        await prefs.setString('translation_offline_engine', preference.name);
      }
    }).catchError((Object error) {
      debugPrint('Translation routing settings: $error');
    });
  }

  StreamSubscription<void>? _glossarySub;

  /// Engine đang chạy (null = không có) — UI dùng để hiện đúng trạng thái
  /// "Đang dịch…" (HYMT-002: "Đang dịch bằng Hy-MT offline, có thể chậm").
  final ValueNotifier<String?> _activeEngine = ValueNotifier<String?>(null);
  ValueNotifier<String?> get activeEngineNotifier => _activeEngine;
  String? get activeEngineName => _activeEngine.value;

  String _sourceLang = 'AUTO';
  String _targetLang = 'VI';

  /// URL DeepLX (đã chuẩn hoá). XLAT-DEEPLX-001: được lưu SharedPreferences —
  /// khởi động lại app không còn mất cấu hình như trước (trước đây chỉ RAM).
  String? _deeplxUrl;

  /// URL user vừa dán mà bộ lọc từ chối (chỉ để UI báo lý do, KHÔNG dùng để
  /// gọi mạng và KHÔNG lưu qua SharedPreferences).
  String? _deeplxRejectedUrl;

  String _lastUsedEngine = '';
  int _cacheHits = 0;
  int _totalRequests = 0;

  /// Bật/tắt tầng glossary (mặc định bật; test tắt để chứng minh thứ tự).
  bool _glossaryEnabled = true;

  /// "Chỉ offline": bỏ qua online engines (vòng 3).
  bool _offlineOnly = false;
  HyMtOfflinePreference _offlineEnginePref = HyMtOfflinePreference.auto;

  static const String _offlineOnlyPrefKey = 'translation_offline_only';
  static const String _deeplxUrlPrefKey = 'translation_deeplx_url';

  // ==================== Public state ====================

  static List<AppLanguage> get supportedTargetLanguages =>
      AppLanguageCatalog.languages;

  String get sourceLang => _sourceLang;
  String get targetLang => _targetLang;
  String? get deeplxUrl => _deeplxUrl;

  /// Lý do URL DeepLX hiện tại bị từ chối (null = hợp lệ hoặc chưa cấu hình).
  /// UI sheet đọc để nói rõ thay vì im lặng rơi về Google Free.
  String? get deeplxConfigError {
    final rejected = _deeplxRejectedUrl;
    if (rejected != null) {
      return assessDeepLXEndpoint(rejected).message;
    }
    final url = _deeplxUrl;
    if (url == null || url.isEmpty) return null;
    final verdict = assessDeepLXEndpoint(url);
    return verdict.isValid ? null : verdict.message;
  }

  String get lastUsedEngine => _lastUsedEngine;
  int get cacheHits => _cacheHits;
  int get totalRequests => _totalRequests;
  int get cacheSize => _cache.memorySize;

  AppLanguage get targetLanguage => AppLanguageCatalog.fromCode(_targetLang,
      fallback: AppLanguageCatalog.vietnamese);
  String get targetLangFlag => targetLanguage.flag;
  String get targetLangLabel => targetLanguage.translationCode;
  String get targetLangName => targetLanguage.nativeName;
  String get targetTtsLocale => targetLanguage.ttsLocale;

  /// Engine câu offline (ML Kit) — UI cài đặt dùng.
  /// (Instance forTest có thể inject engine giả — UI chỉ dùng singleton.)
  MlKitEngine get mlkit => _mlkit as MlKitEngine;

  /// PSRC-188: sổ theo dõi TẢI GÓI ML Kit — cố ý đặt ở SERVICE (singleton
  /// sống suốt app), KHÔNG đặt trong State của sheet: đóng sheet không được
  /// làm dừng lượt tải hay mất dấu "đang tải ngầm".
  ///
  /// Tạo LƯỜI (lần đọc đầu tiên) và chỉ đọc, không tự tải gì ở đây — luật
  /// phiên "không tải model lúc bootstrap" vẫn nguyên: mọi lượt tải đều do
  /// user bấm trong sheet.
  late final MlKitPackDownloads mlkitPacks = MlKitPackDownloads(
    download: (bcpCode) => mlkit.downloadModel(bcpCode),
    isDownloaded: (bcpCode) => mlkit.isModelDownloaded(bcpCode),
    platformSupported: () => MlKitEngine.platformSupported,
  );

  HyMtEngine? get hymt => _hymt;

  /// Engine LLM API (WP3/API-004) — null với instance forTest không inject.
  /// UI dùng `currentProvider()`/`routeMode()` để hiện trạng thái cấu hình.
  LlmMtEngine? get llmMt => _llmMt;

  HyMtOfflinePreference get offlineEnginePref => _offlineEnginePref;
  set offlineEnginePref(HyMtOfflinePreference value) {
    _offlinePrefChanged = true;
    _offlineEnginePref = value;
    _saveRoutingSettings();
    notifyListeners();
  }

  /// Glossary hiện tại (snapshot) — UI + test.
  Glossary get glossary => _glossary;

  /// Store glossary (singleton app); null với instance forTest.
  GlossaryStore? get glossaryStore => _glossaryStore;

  bool get glossaryEnabled => _glossaryEnabled;
  set glossaryEnabled(bool value) => _glossaryEnabled = value;

  bool get offlineOnly => _offlineOnly;
  set offlineOnly(bool value) {
    _offlineOnlyChanged = true;
    _offlineOnly = value;
    _saveRoutingSettings();
    notifyListeners();
  }

  /// Tag pipeline hiện tại — cache/UI dùng để không dính bản Hy-MT cũ
  /// khi đổi engine hoặc tắt "chỉ offline".
  String get pipelineTag {
    final pref = _offlineEnginePref.name;
    final priority = _enginePriority?.join(',') ?? 'auto';
    return '$pref|${_offlineOnly ? 'off' : 'on'}|$priority|${_deeplxUrl ?? ''}|$_llmPolicyTag';
  }

  /// Refresh the existing Server & API policy before cache lookup. Otherwise
  /// changing its provider/model or automatic LLM order can return a previous
  /// pipeline's cached text without ever entering the engine chain.
  Future<void> refreshRoutingPolicy() async {
    final llm = _llmMt;
    if (llm == null) return;
    var first = false;
    var tag = 'unavailable';
    try {
      final mode = await llm.routeMode().timeout(const Duration(seconds: 6));
      final provider =
          await llm.currentProvider().timeout(const Duration(seconds: 6));
      first = mode == AiRouteMode.onlineFirst;
      // Deliberately exclude API keys and headers. These are local cache tags,
      // not a second provider configuration store.
      tag =
          '${mode.name}|${provider?.id ?? ''}|${provider?.baseUrl ?? ''}|${provider?.effectiveTranslationModel ?? ''}';
    } catch (_) {
      // Same safe default as runsBeforeFreeOnlineEngines: do not block a
      // working offline/free engine on an unavailable provider configuration.
    }
    if (_llmRunsFirst != first || _llmPolicyTag != tag) {
      _llmRunsFirst = first;
      _llmPolicyTag = tag;
      notifyListeners();
    }
  }

  List<String> get activeEngines => [
        _mlkit.name,
        ..._engines.map((engine) => engine.name),
        if (_llmMt != null) _llmMt!.name,
        _offlineEngine.name,
      ];

  /// THỨ TỰ engine thực tế sẽ chạy cho lượt dịch kế tiếp — khác
  /// [activeEngines] (danh sách "có sẵn", không theo thứ tự ưu tiên).
  ///
  /// UI Cài đặt dịch dùng đúng hàm này để trả lời câu owner hỏi 24/10: "người
  /// dùng không biết chính xác engine đang là online hay offline, Hy-MT hay ML
  /// Kit". Không đoán: sao chép đúng điều kiện của [_runEngineChain].
  List<String> get routingOrder =>
      _routingEngines.map((engine) => engine.name).toList(growable: false);

  /// Engine đã thực sự trả bản dịch gần nhất ('💾 Cache', 'Google Translate',
  /// 'ML Kit'…). Rỗng khi chưa dịch gì trong phiên.
  String get lastUsedEngineLabel => _lastUsedEngine;

  /// Danh sách engine đã in lần cuối — để chỉ log khi danh sách THAY ĐỔI.
  ///
  /// IN4-17 (log 18/10): dịch màn hình gọi `configure()` nhiều lần ⇒ dòng
  /// "🔧 Translation engines — online trước: …" bị lặp liên tục, đọc như
  /// lỗi routing. Nay chỉ in khi danh sách thực sự khác.
  String? _lastEnginesLog;

  void _initEngines() {
    _engines.clear();
    // AUDIT-1.21.0 #6: URL dán nhầm (bài hướng dẫn/forum thay vì endpoint)
    // KHÔNG được đưa vào chuỗi engine. Nếu không, mỗi lượt dịch tốn 12s POST
    // lên trang HTML rồi mới rớt xuống model offline dù máy đã có model.
    final deeplx = _deeplxUrl;
    if (deeplx != null &&
        deeplx.isNotEmpty &&
        assessDeepLXEndpoint(deeplx).isValid) {
      _engines.add(DeepLXEngine(serverUrl: deeplx));
    }
    _engines
      ..add(GoogleFreeEngine())
      ..add(MyMemoryEngine())
      ..add(LibreEngine());

    final line = '🔧 Registered online translation engines: '
        '${_engines.map((e) => e.name).join(" → ")}'
        ' | routing: see routingOrder';
    if (line != _lastEnginesLog) {
      _lastEnginesLog = line;
      debugPrint(line);
    }
  }

  void configure({
    String? sourceLang,
    String? targetLang,
    String? deeplxUrl,
  }) {
    if (sourceLang != null) {
      final normalized = sourceLang.trim().replaceAll('_', '-').toUpperCase();
      _sourceLang = normalized == 'AUTO'
          ? 'AUTO'
          : AppLanguageCatalog.normalizeTranslationCode(
              normalized,
              fallback: _sourceLang == 'AUTO' ? 'EN' : _sourceLang,
            );
    }

    if (targetLang != null) {
      final resolved = AppLanguageCatalog.maybeFromCode(targetLang);
      if (resolved != null) _targetLang = resolved.translationCode;
    }

    var rebuildEngines = false;
    if (deeplxUrl != null) {
      _deeplxConfigured = true;
      // XLAT-DEEPLX-001: chuẩn hoá (host trần → tự nối /translate) + lưu lại
      // để khởi động lần sau vẫn còn.
      // AUDIT-1.21.0 #6: link bài hướng dẫn/forum bị TỪ CHỐI (không lưu,
      // không đưa vào chuỗi engine). User vẫn dịch được bằng engine khác /
      // model offline, và `deeplxConfigError` nói rõ lý do.
      final verdict = assessDeepLXEndpoint(deeplxUrl);
      final normalizedUrl = verdict.isValid ? verdict.normalizedUrl : null;
      rebuildEngines = normalizedUrl != _deeplxUrl;
      _deeplxUrl = normalizedUrl;
      if (_persistPrefs) _persistDeeplxUrl(normalizedUrl);
      if (!verdict.isValid &&
          verdict.issue != DeepLXEndpointIssue.notConfigured) {
        _deeplxRejectedUrl = deeplxUrl.trim();
      } else {
        _deeplxRejectedUrl = null;
      }
    }
    if (rebuildEngines) {
      _initEngines();
      notifyListeners();
    }

    debugPrint(
      '🔧 Translation configured: source=$_sourceLang, target=$_targetLang, '
      'deeplx=${_deeplxUrl ?? "none"}',
    );
  }

  AppLanguage detectSourceLanguage(String text, {AppLanguage? fallback}) =>
      languageIdentifier.detectCached(text, fallback: fallback);

  Future<AppLanguage> identifySourceLanguage(
    String text, {
    AppLanguage? fallback,
  }) => languageIdentifier.detect(text, fallback: fallback);

  /// Làm ấm pipeline trước lượt dịch ĐẦU TIÊN của bong bóng dịch.
  ///
  /// Vì sao cần (XLAT-SCR-005 — "bấm bong bóng phải chờ rất lâu"): engine nền
  /// là một Flutter engine riêng, lần dịch đầu tiên phải mở SharedPreferences
  /// (cache), Hive (glossary) và hỏi Connectivity — mỗi thứ vài chục đến vài
  /// trăm ms, cộng dồn vào đúng lượt người dùng đang chờ. Gọi hàm này ngay khi
  /// engine nền khởi động (KHÔNG chặn attach) để lượt bấm đầu tiên chỉ còn
  /// OCR + dịch.
  ///
  /// Không tải model, không gọi mạng — đúng luật vàng.
  Future<void> warmUp() async {
    try {
      await _cache.init();
      await _ensureGlossary();
      await settingsReady;
      await _checkNetwork();
    } catch (e) {
      debugPrint('⚠️ TranslationService.warmUp: $e');
    }
  }

  bool isAlreadyInTargetLanguage(String text, {String? targetLang}) {
    if (text.trim().isEmpty) return false;
    final source = detectSourceLanguage(text);
    final target = AppLanguageCatalog.fromCode(targetLang ?? _targetLang);
    return source.translationCode == target.translationCode;
  }

  // ==================== Core pipeline ====================

  /// Dịch một đoạn văn bản.
  ///
  /// HOME-STREAK-001: một lượt dịch THÀNH CÔNG là hoạt động học thật → ghi vào
  /// kho "Nhịp điệu học tập". Khoá theo (ngôn ngữ nguồn/đích + nội dung) nên
  /// dịch lại đúng câu đó trong ngày không đếm lặp; `translateBatch` gọi hàm
  /// này cho từng câu nên cũng được tính đúng một lần/câu.
  Future<TranslationResult> translateText(
    String text, {
    String? sourceLang,
    String? targetLang,
    bool skipCache = false,
    bool recordActivity = true,
  }) async {
    final result = await _translateTextInternal(
      text,
      sourceLang: sourceLang,
      targetLang: targetLang,
      skipCache: skipCache,
    );
    // Bản dịch thử trong Cài đặt (probe engine) không phải hoạt động học của
    // người dùng ⇒ không được cộng vào "Nhịp điệu học tập".
    if (recordActivity) {
      unawaited(_recordLearningActivity(text, result, sourceLang, targetLang));
    }
    return result;
  }

  Future<void> _recordLearningActivity(
    String text,
    TranslationResult result,
    String? sourceLang,
    String? targetLang,
  ) async {
    final trimmed = text.trim();
    if (!result.isSuccess || trimmed.isEmpty) return;
    final key = LearningActivityService.stableSourceKey(
      '${sourceLang ?? _sourceLang}|${targetLang ?? _targetLang}|$trimmed',
    );
    await LearningActivityService.instance.record(
      LearningActivityKind.translation,
      sourceKey: key,
    );
  }

  Future<TranslationResult> _translateTextInternal(
    String text, {
    String? sourceLang,
    String? targetLang,
    bool skipCache = false,
  }) async {
    await settingsReady;
    await refreshRoutingPolicy();
    // One immutable order/tag for cache, mixed segments and pivot steps. A
    // later settings edit applies to the NEXT request, not half of this one.
    final routing = _TranslationRoutingSnapshot(
      engines: _routingEngines,
      offlinePreference: _offlineEnginePref,
      cacheTag: pipelineTag,
    );
    _totalRequests++;

    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      return TranslationResult.success(
        original: text,
        translated: '',
        engine: 'skip',
      );
    }

    // AUDIT-1.21.0 #6: URL thuần (thanh địa chỉ / link bài hướng dẫn dán
    // nhầm vào ô dịch) KHÔNG phải nội dung cần dịch. Trước đây nhánh
    // `source == target` trả NGUYÊN link và UI hiện nó như "bản dịch" dù máy
    // có model offline. Trả lỗi rõ ràng, KHÔNG đốt request, KHÔNG ghi cache.
    if (isLinkOnlyText(trimmed)) {
      _lastUsedEngine = '🔗 Link only';
      return TranslationResult.failure(
        original: text,
        error: kLinkOnlyTranslationMessage,
        engine: 'link-only',
        errorCode: 'link_only',
      );
    }

    final requestedSource =
        (sourceLang ?? _sourceLang).trim().replaceAll('_', '-').toUpperCase();
    final source = requestedSource == 'AUTO'
        ? await identifySourceLanguage(trimmed)
        : AppLanguageCatalog.fromCode(requestedSource);
    final target = AppLanguageCatalog.fromCode(
      targetLang ?? _targetLang,
      fallback: targetLanguage,
    );

    if (source.translationCode == target.translationCode) {
      // XLAT-MIX-001 (audit 1.h): tài liệu lẫn lộn Việt–Anh bị nhận diện
      // thành đúng ngôn ngữ đích ⇒ trước đây trả nguyên văn, người dùng
      // thấy "bấm Dịch không có gì xảy ra". Giờ soi từng mẩu câu: còn mẩu
      // ngoại ngữ thì vẫn dịch riêng mẩu đó rồi ghép lại.
      final mixed = await _translateMixedLanguage(
        text,
        target,
        routing,
        skipCache: skipCache,
      );
      if (mixed != null) return mixed;

      _lastUsedEngine = '↔️ Cùng ngôn ngữ';
      return TranslationResult.success(
        original: text,
        translated: text,
        engine: 'same-language',
        detectedLang: source.translationCode,
        targetLang: target.translationCode,
      );
    }

    if (!skipCache) {
      final cached = await _cachedText(text, source, target, routing.cacheTag);
      if (cached != null) {
        return _cacheHit(
          text,
          cached,
          detectedLang: source.translationCode,
          target: target,
        );
      }
    }

    await _ensureGlossary();
    final hasNetwork = _offlineOnly ? false : await _checkNetwork();
    return _translateWithPipeline(text, source, target, hasNetwork, routing);
  }

  Future<String?> _cachedText(
    String text,
    AppLanguage source,
    AppLanguage target,
    String cacheTag,
  ) async {
    final cached = await _cache.get(
      text: text,
      sourceLang: source.translationCode,
      targetLang: target.translationCode,
      engine: cacheTag,
    );
    return cached == null || cached.trim().isEmpty ? null : cached;
  }

  TranslationResult _cacheHit(
    String text,
    String translated, {
    required String detectedLang,
    required AppLanguage target,
  }) {
    _cacheHits++;
    _lastUsedEngine = '💾 Cache';
    return TranslationResult.success(
      original: text,
      translated: translated,
      engine: 'cache',
      detectedLang: detectedLang,
      targetLang: target.translationCode,
    );
  }

  /// Tra bản đệm mà KHÔNG gọi engine — null khi câu này phải dịch thật.
  ///
  /// XLAT-CACHE-AUDIT-001: màn hình đọc dùng hàm này để tô trước mọi câu đã
  /// có bản dịch, rồi mới xếp hàng gọi engine cho câu còn thiếu. Cùng khoá với
  /// [translateText] (nguồn, đích, pipeline, nội dung) nên không thể lấy nhầm
  /// ngôn ngữ hay engine khác.
  ///
  /// Người gọi phải chờ [settingsReady] và [refreshRoutingPolicy] MỘT lần
  /// trước cả lượt tra — không lặp lại cho từng câu.
  Future<TranslationResult?> lookupCachedTranslation(
    String text, {
    required String sourceLang,
    required String targetLang,
    bool recordActivity = true,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || isLinkOnlyText(trimmed)) return null;
    final source = AppLanguageCatalog.fromCode(sourceLang);
    final target =
        AppLanguageCatalog.fromCode(targetLang, fallback: targetLanguage);
    final tag = pipelineTag;

    String? translated;
    var detectedLang = source.translationCode;
    try {
      if (source.translationCode == target.translationCode) {
        translated = await _mixedTextFromCache(text, target, tag);
        detectedLang = 'MIXED';
      } else {
        translated = await _cachedText(text, source, target, tag);
      }
    } catch (error) {
      // Bản đệm hỏng không được chặn đường dịch bình thường.
      debugPrint('Translation cache lookup: ${error.runtimeType}');
    }
    if (translated == null) return null;

    _totalRequests++;
    final hit = _cacheHit(
      text,
      translated,
      detectedLang: detectedLang,
      target: target,
    );
    if (recordActivity) {
      // Tô hàng trăm câu trong một nhịp: ghi nối đuôi để mỗi lần lưu «Nhịp
      // điệu học tập» nhường UI, thay vì dồn hết vào cùng một khung hình.
      _cacheActivityQueue = _cacheActivityQueue
          .then((_) => _recordLearningActivity(
              text, hit, source.translationCode, target.translationCode))
          .catchError((Object _) {});
    }
    return hit;
  }

  Future<void> _cacheActivityQueue = Future<void>.value();

  /// Ghép đoạn hỗn hợp khi MỌI mẩu ngoại ngữ đã có bản đệm; thiếu một mẩu ⇒
  /// null (không hiện đoạn dịch dở).
  Future<String?> _mixedTextFromCache(
    String text,
    AppLanguage target,
    String cacheTag,
  ) async {
    final segments = segmentByLanguage(text, target: target);
    if (!segments.any((segment) => segment.isForeign)) return null;
    final buffer = StringBuffer();
    for (final segment in segments) {
      if (!segment.isForeign) {
        buffer.write(segment.text);
        continue;
      }
      final cached =
          await _cachedText(segment.core, segment.language, target, cacheTag);
      if (cached == null) return null;
      buffer.write(_replaceCore(segment, cached.trim()));
    }
    return buffer.toString();
  }

  /// Giữ nguyên khoảng trắng / dấu câu hai đầu mẩu, chỉ thay phần chữ.
  static String _replaceCore(LanguageSegment segment, String translated) =>
      segment.text.replaceFirst(segment.core, translated);

  /// Dịch phần NGOẠI NGỮ của một đoạn đã cùng ngôn ngữ với đích.
  ///
  /// Trả null khi đoạn không có mẩu ngoại ngữ nào (để người gọi giữ nguyên
  /// đường cũ `same-language`). Mẩu nào dịch hỏng thì giữ nguyên văn —
  /// không bao giờ nuốt chữ của người dùng.
  Future<TranslationResult?> _translateMixedLanguage(
    String text,
    AppLanguage target,
    _TranslationRoutingSnapshot routing, {
    required bool skipCache,
  }) async {
    final segments = segmentByLanguage(text, target: target);
    if (!segments.any((segment) => segment.isForeign)) return null;

    if (!skipCache) {
      final cached = await _mixedTextFromCache(text, target, routing.cacheTag);
      if (cached != null) {
        return _cacheHit(text, cached, detectedLang: 'MIXED', target: target);
      }
    }

    final hasNetwork = _offlineOnly ? false : await _checkNetwork();
    await _ensureGlossary();

    final buffer = StringBuffer();
    final engines = <String>{};
    final routes = <TranslationRoute>[];
    var translatedAny = false;
    TranslationResult? lastFailure;

    for (final segment in segments) {
      if (!segment.isForeign) {
        buffer.write(segment.text);
        continue;
      }
      // Mẩu đã dịch lần trước không gọi engine lại chỉ vì mẩu khác còn thiếu.
      final cached = skipCache
          ? null
          : await _cachedText(
              segment.core, segment.language, target, routing.cacheTag);
      if (cached != null) {
        buffer.write(_replaceCore(segment, cached.trim()));
        engines.add('💾 Cache');
        translatedAny = true;
        continue;
      }
      final result = await _translateWithPipeline(
        segment.core,
        segment.language,
        target,
        hasNetwork,
        routing,
      );
      final translated = result.translatedText.trim();
      if (result.isSuccess && translated.isNotEmpty) {
        buffer.write(_replaceCore(segment, translated));
        engines.add(result.engineName);
        if (result.route != null) routes.add(result.route!);
        translatedAny = true;
      } else {
        buffer.write(segment.text);
        lastFailure = result;
      }
    }

    // Foreign text was found: a total engine failure is NOT the same as
    // same-language content. Do not report the unchanged source as success.
    if (!translatedAny && lastFailure != null) {
      return TranslationResult(
        originalText: text,
        translatedText: '',
        isSuccess: false,
        engineName: lastFailure.engineName,
        error: lastFailure.error,
        errorCode: lastFailure.errorCode,
        missingModelCodes: lastFailure.missingModelCodes,
        detectedLang: 'MIXED',
        targetLang: target.translationCode,
        route: lastFailure.route,
      );
    }

    _lastUsedEngine = '🧩 Hỗn hợp ngôn ngữ · ${engines.join(' · ')}';
    return TranslationResult.success(
      original: text,
      translated: buffer.toString(),
      engine: 'mixed-language',
      route: TranslationRoute.combine(routes),
      detectedLang: 'MIXED',
      targetLang: target.translationCode,
    );
  }

  /// Glossary (protect) → engine chain (ML Kit → online → từ điển) →
  /// restore, cho từng bước (pivot HI ↔ VI chạy 2 bước qua EN).
  Future<TranslationResult> _translateWithPipeline(
    String text,
    AppLanguage source,
    AppLanguage target,
    bool hasNetwork,
    _TranslationRoutingSnapshot routing,
  ) async {
    final sourceCode = source.translationCode;
    final targetCode = target.translationCode;
    final steps =
        await _planSteps(sourceCode, targetCode, routing.offlinePreference);

    var current = text;
    var placeholderBase = 0;
    var engineLabel = '';
    final routes = <TranslationRoute>[];
    var glossaryHits = 0;

    for (final step in steps) {
      final String stepSource = step.$1;
      final String stepTarget = step.$2;

      // TẦNG CHUYÊN NGỮ — luôn trước engine của bước này.
      GlossaryProtection? protection;
      if (_glossaryEnabled && _glossary.isNotEmpty) {
        protection = _glossary.protect(
          current,
          source: stepSource,
          target: stepTarget,
          startIndex: placeholderBase,
        );
        placeholderBase += protection.placeholderCount;
        glossaryHits += protection.placeholderCount;
      }
      final engineText = protection?.protectedText ?? current;

      final result = await _runEngineChain(
        text: engineText,
        sourceCode: stepSource,
        targetCode: stepTarget,
        hasNetwork: hasNetwork,
        routing: routing,
      );
      if (!result.isSuccess) {
        _lastUsedEngine = '❌ ${result.engineName}';
        return result.withLanguages(
          source: sourceCode,
          target: targetCode,
        );
      }

      current = protection != null
          ? protection.restore(result.translatedText)
          : result.translatedText;
      engineLabel = result.engineName;
      if (result.route != null) routes.add(result.route!);
    }

    final enriched = TranslationResult.success(
      original: text,
      translated: current,
      engine: engineLabel,
      route: TranslationRoute.combine(routes),
      detectedLang: sourceCode,
      targetLang: targetCode,
    );
    if (current.trim().isNotEmpty) {
      await _cache.put(
        text: text,
        sourceLang: sourceCode,
        targetLang: targetCode,
        translation: current,
        engine: routing.cacheTag,
      );
    }
    _lastUsedEngine = glossaryHits > 0
        ? '📚 $engineLabel (glossary $glossaryHits)'
        : '📚 $engineLabel';
    return enriched;
  }

  /// YT-AUDIT-03 (IN4-101) — soi **đầu ra** của một engine trước khi nhận.
  ///
  /// Engine online (MyMemory / Libre / Google Free) khi hết quota, bị
  /// rate-limit hoặc không hỗ trợ cặp ngôn ngữ thường **trả nguyên văn bản
  /// nguồn** mà vẫn báo `isSuccess`. Chuỗi engine cũ nhận ngay kết quả đó ⇒
  /// app dùng tiếng Anh làm "bản dịch tiếng Việt" (đúng triệu chứng owner
  /// báo: "đôi khi dịch ra tiếng Anh"), và còn **lưu luôn vào cache**.
  ///
  /// Trả `true` ⇒ coi như engine này thất bại, chuỗi đi tiếp engine kế.
  bool _looksUntranslated(
    String sourceText,
    String translatedText,
    String sourceCode,
    String targetCode,
  ) {
    if (sourceCode == targetCode) return false;

    final src = sourceText.trim();
    final out = translatedText.trim();
    if (out.isEmpty) return true;

    // Không có chữ cái (số, ký hiệu, placeholder glossary `__G1__`) ⇒
    // không có gì để dịch, không phải lỗi engine.
    if (!RegExp(r"\p{L}", unicode: true).hasMatch(out)) return false;

    // Quá ngắn: nhiều cặp ngôn ngữ giữ nguyên ("OK", tên riêng, một từ)
    // ⇒ không đủ tín hiệu, bỏ qua để tránh bắt nhầm.
    if (out.length < 12 && src.length < 12) return false;

    // Trùng với nguồn (chỉ khác hoa/thường, dấu câu, khoảng trắng) ⇒
    // engine chưa làm gì cả.
    if (_normalizeForCompare(out) == _normalizeForCompare(src)) return true;

    // AUDIT-1.21.0 #6: engine "dịch" ra đúng một dòng URL (vd link bài
    // hướng dẫn DeepLX) ⇒ đó KHÔNG phải bản dịch. Đi tiếp engine kế / model
    // offline thay vì hiện link cho user.
    if (isLinkOnlyText(out) && !isLinkOnlyText(src)) return true;

    // Khác nhưng VẪN LÀ NGÔN NGỮ NGUỒN ⇒ engine trả lại bản gốc đã bị
    // "làm sạch". Chỉ xét khi đủ dài để nhận diện có ý nghĩa.
    if (out.split(RegExp(r"\s+")).length >= 4) {
      final detected = detectSourceLanguage(out);
      if (detected.translationCode == sourceCode) return true;
    }
    return false;
  }

  /// Gạch bỏ mọi thứ không phải chữ/số để so "trùng nhau" (bỏ qua hoa
  /// thường, dấu câu, khoảng trắng).
  static String _normalizeForCompare(String s) =>
      s.toLowerCase().replaceAll(RegExp(r"[^\p{L}\p{N}]+", unicode: true), '');

  /// HI ↔ VI không dịch trực tiếp trong ML Kit → pivot qua EN (2 lần +
  /// glossary hai đầu). Chỉ pivot khi model ML Kit đủ cho CẢ tuyến;
  /// ngược lại giữ cặp trực tiếp (online engines tự xử lý).
  /// Kế hoạch bước dịch được CACHE ngắn hạn (XLAT-SCR-005).
  ///
  /// [_planSteps] hỏi `hymt.hasModel` (đọc filesystem) và `mlkit.isAvailable`
  /// — trước đây chạy lại cho TỪNG khối: dịch màn hình 32 khối = 32 lần kiểm
  /// tra file vô ích (hàng trăm ms cộng dồn vào đúng lúc người dùng đang chờ).
  /// Cache 10 giây vẫn đủ nhạy với thay đổi cấu hình (đổi engine offline, vừa
  /// import model) mà không phải đoán.
  final Map<String, List<(String, String)>> _stepPlanCache =
      <String, List<(String, String)>>{};
  final Map<String, DateTime> _stepPlanCachedAt = <String, DateTime>{};
  static const Duration _stepPlanTtl = Duration(seconds: 10);

  Future<List<(String, String)>> _planSteps(
    String sourceCode,
    String targetCode,
    HyMtOfflinePreference offlinePreference,
  ) async {
    final cacheKey = '$sourceCode>$targetCode|${offlinePreference.name}';
    final cached = _stepPlanCache[cacheKey];
    final cachedAt = _stepPlanCachedAt[cacheKey];
    if (cached != null &&
        cachedAt != null &&
        DateTime.now().difference(cachedAt) < _stepPlanTtl) {
      return cached;
    }
    final plan =
        await _planStepsUncached(sourceCode, targetCode, offlinePreference);
    _stepPlanCache[cacheKey] = plan;
    _stepPlanCachedAt[cacheKey] = DateTime.now();
    return plan;
  }

  Future<List<(String, String)>> _planStepsUncached(
    String sourceCode,
    String targetCode,
    HyMtOfflinePreference offlinePreference,
  ) async {
    final hymt = _hymt;
    if (hymt != null &&
        offlinePreference != HyMtOfflinePreference.mlkit &&
        await hymt.hasModel &&
        HyMtPrompts.supports(sourceCode) &&
        HyMtPrompts.supports(targetCode)) {
      return <(String, String)>[(sourceCode, targetCode)];
    }
    const pivotPairs = <String, String>{'HI': 'VI', 'VI': 'HI'};
    if (pivotPairs[sourceCode] == targetCode) {
      final pivotSteps = <(String, String)>[
        (sourceCode, 'EN'),
        ('EN', targetCode),
      ];
      var ready = true;
      for (final step in pivotSteps) {
        if (!await _sentenceEngineReady(step.$1, step.$2)) {
          ready = false;
          break;
        }
      }
      if (ready) return pivotSteps;
    }
    return <(String, String)>[(sourceCode, targetCode)];
  }

  Future<bool> _sentenceEngineReady(
      String sourceCode, String targetCode) async {
    try {
      // Local (không dùng field trực tiếp): promotion qua `is` chỉ chắc
      // chắn trên local variable — field _mlkit không được promote.
      final mlkit = _mlkit;
      if (!await mlkit.isAvailable()) return false;
      if (mlkit is MlKitEngine) {
        return mlkit.isPairReady(
          sourceCode: sourceCode,
          targetCode: targetCode,
        );
      }
      return true; // engine test inject
    } catch (_) {
      return false;
    }
  }

  /// One ordered chain for settings, the Read tab and every other caller.
  /// The default preserves legacy routing. User ordering only changes priority:
  /// offline-only, offline model choice and LLM provider policy remain gates.
  Future<TranslationResult> _runEngineChain({
    required String text,
    required String sourceCode,
    required String targetCode,
    required bool hasNetwork,
    required _TranslationRoutingSnapshot routing,
  }) async {
    final llm = _llmMt;
    final engines = routing.engines;
    final selected = engines.first;
    final attempted = <String>[];
    TranslationResult? sentenceFailure;
    TranslationResult? lastFailure;

    TranslationResult traced(TranslationResult result, {String? actualId}) =>
        result.withRoute(TranslationRoute(
          selectedEngineId: selected.id,
          selectedEngineName: selected.name,
          actualEngineId: actualId,
          actualEngineName: actualId == null ? null : result.engineName,
          attemptedEngineIds: attempted,
        ));

    for (final engine in engines) {
      if (_isOnline(engine) && (!hasNetwork || _offlineOnly)) continue;
      try {
        // Model/provider availability checks are local; never download models
        // or probe an online server merely to build/reorder the settings list.
        if ((identical(engine, _mlkit) || identical(engine, llm)) &&
            !await engine
                .isAvailable()
                .timeout(const Duration(seconds: 5), onTimeout: () => false)) {
          continue;
        }
      } catch (_) {
        continue;
      }
      attempted.add(engine.id);
      final token = ++_activeEngineToken;
      _activeEngine.value = engine.name;
      TranslationResult result;
      try {
        final budget = identical(engine, _hymt)
            ? _hyMtBudget(text)
            : identical(engine, llm)
                ? _llmBudget(text)
                : _isOnline(engine)
                    ? const Duration(seconds: 12)
                    : const Duration(seconds: 30);
        result = await engine
            .translate(
              text: text,
              targetLang: targetCode,
              sourceLang: sourceCode,
            )
            .timeout(budget,
                onTimeout: () => TranslationResult.failure(
                      original: text,
                      error: '${engine.name}: request timed out',
                      errorCode: 'request_timeout',
                      engine: engine.name,
                    ));
        if (result.isSuccess &&
            (!identical(engine, _offlineEngine) &&
                _looksUntranslated(
                  text,
                  result.translatedText,
                  sourceCode,
                  targetCode,
                ))) {
          debugPrint(
            '⏭️ ${engine.name}: trả về NGÔN NGỮ NGUỒN '
            '($sourceCode→$targetCode) ⇒ bỏ qua, thử engine kế.',
          );
          result = TranslationResult.failure(
            original: text,
            error: 'The engine returned untranslated text',
            errorCode: 'untranslated',
            engine: engine.name,
          );
        }
      } catch (error) {
        result = TranslationResult.failure(
          original: text,
          error: error.toString(),
          engine: engine.name,
        );
      } finally {
        if (_activeEngineToken == token) _activeEngine.value = null;
      }
      if (result.isSuccess && result.translatedText.trim().isNotEmpty) {
        return traced(result, actualId: engine.id);
      }
      lastFailure = result;
      if (identical(engine, _mlkit) || identical(engine, _hymt)) {
        sentenceFailure = result;
      }
      // Preserve the existing explicit Hy-MT + offline-only contract.
      if (identical(engine, _hymt) &&
          _offlineOnly &&
          routing.offlinePreference == HyMtOfflinePreference.hymt) {
        return traced(result);
      }
      debugPrint('❌ ${engine.name}: ${result.error}');
    }
    return traced(sentenceFailure ??
        lastFailure ??
        TranslationResult.failure(
          original: text,
          error: 'No translation engine is available',
          engine: selected.name,
          errorCode: 'unavailable',
        ));
  }

  /// Safety-net timeout cho LLM API: nền 75s + 75s cho mỗi chunk ~2000
  /// ký tự, trần 8 phút (cùng khuôn _hyMtBudget — hữu hạn, tỷ lệ độ dài;
  /// engine bên trong tự giới hạn chặt hơn: mỗi chunk timeout riêng +
  /// 1 retry/backoff).
  Duration _llmBudget(String text) {
    final segmentCap = LlmMtEngine.maxChunkChars;
    final segments = (text.length / segmentCap).ceil().clamp(1, 9999);
    final base = const Duration(seconds: 75);
    final per = Duration(seconds: 75) * segments;
    final budget = base + per;
    const cap = Duration(minutes: 8);
    return budget > cap ? cap : budget;
  }

  // ==================== Batch / engine check / cache ====================

  /// Dịch tuần tự một lô câu.
  ///
  /// [delayBetween] chỉ áp sau câu đã gọi engine thật (giữ quota). Câu lấy từ
  /// bản đệm đi tiếp ngay, thỉnh thoảng nhường UI một nhịp.
  Future<List<TranslationResult>> translateBatch(
    List<String> texts, {
    String? sourceLang,
    String? targetLang,
    void Function(int done, int total)? onProgress,
    Duration? delayBetween,
  }) async {
    final results = <TranslationResult>[];
    final sourceSnapshot = sourceLang ?? _sourceLang;
    final targetSnapshot = targetLang ?? _targetLang;

    for (var index = 0; index < texts.length; index++) {
      final result = await translateText(
        texts[index],
        sourceLang: sourceSnapshot,
        targetLang: targetSnapshot,
      );
      results.add(result);
      onProgress?.call(index + 1, texts.length);
      if (index == texts.length - 1) break;
      if (result.usedEngine) {
        await Future<void>.delayed(
          delayBetween ?? const Duration(milliseconds: 200),
        );
      } else if ((index + 1) % 20 == 0) {
        await Future<void>.delayed(Duration.zero);
      }
    }
    return results;
  }

  Future<Map<String, bool>> checkAllEngines() async {
    final results = <String, bool>{};
    try {
      results[_mlkit.name] =
          await _mlkit.isAvailable().timeout(const Duration(seconds: 5));
    } catch (_) {
      results[_mlkit.name] = false;
    }
    for (final engine in _engines) {
      try {
        results[engine.name] =
            await engine.isAvailable().timeout(const Duration(seconds: 5));
      } catch (_) {
        results[engine.name] = false;
      }
    }
    final llm = _llmMt;
    if (llm != null) {
      try {
        results[llm.name] =
            await llm.isAvailable().timeout(const Duration(seconds: 5));
      } catch (_) {
        results[llm.name] = false;
      }
    }
    results[_offlineEngine.name] = await _offlineEngine.isAvailable();
    return results;
  }

  Future<void> clearCache() async {
    await _cache.clear();
    _cacheHits = 0;
    _totalRequests = 0;
  }

  // ==================== Internal ====================

  Future<void> _ensureGlossary() async {
    final store = _glossaryStore;
    if (store == null) return;
    try {
      await store.ensureInit();
      _glossary = store.glossary;
    } catch (e) {
      debugPrint('⚠️ Glossary không sẵn sàng (dùng glossary rỗng): $e');
    }
  }

  void _onGlossaryChanged() {
    final store = _glossaryStore;
    if (store == null) return;
    _glossary = store.glossary;
    // Glossary đổi → bản dịch cache cũ có thể chứa nghĩa cũ → clear.
    unawaited(
      _cache.clear().catchError((Object e) {
        debugPrint('⚠️ Clear cache sau glossary change: $e');
      }),
    );
    debugPrint(
      '📚 Glossary đổi: ${store.entries.length} entries — translation cache cleared',
    );
  }

  /// Safety-net timeout cho Hy-MT offline (HYMT-002): hữu hạn và TỶ LỆ
  /// theo độ dài text — nền 2 phút + 45s cho mỗi ~500 ký tự (1 segment),
  /// trần 8 phút. Engine bên trong tự giới hạn chặt hơn nhiều (timeout
  /// riêng cho mỗi chunk ≤500 ký tự + slot + 1 retry) — budget này chỉ là
  /// lớp cuối để UI không bao giờ xoay vô hạn.
  Duration _hyMtBudget(String text) {
    final segmentCap = HyMtChunking.defaultMaxChars;
    final segments = (text.length / segmentCap).ceil().clamp(1, 9999);
    final base = const Duration(minutes: 2);
    final per = Duration(seconds: 45) * segments;
    final budget = base + per;
    const cap = Duration(minutes: 8);
    return budget > cap ? cap : budget;
  }

  /// Kết quả kiểm tra mạng được CACHE ngắn hạn.
  ///
  /// XLAT-SCR-005: dịch màn hình gọi [_checkNetwork] cho TỪNG khối (32 khối =
  /// 32 lần gọi platform channel trên cùng một lượt). Mạng không đổi trong
  /// 5 giây, nên cache lại là đủ và tiết kiệm hàng trăm ms mỗi lượt.
  bool? _cachedNetwork;
  DateTime? _networkCheckedAt;
  static const Duration _networkCacheTtl = Duration(seconds: 5);

  Future<bool> _checkNetwork() async {
    final injected = _injectedNetwork;
    if (injected != null) return injected;

    final cached = _cachedNetwork;
    final checkedAt = _networkCheckedAt;
    if (cached != null &&
        checkedAt != null &&
        DateTime.now().difference(checkedAt) < _networkCacheTtl) {
      return cached;
    }
    try {
      final result = await Connectivity()
          .checkConnectivity()
          .timeout(const Duration(seconds: 5));
      final online = result.any(
        (entry) =>
            entry == ConnectivityResult.wifi ||
            entry == ConnectivityResult.mobile ||
            entry == ConnectivityResult.ethernet,
      );
      _cachedNetwork = online;
      _networkCheckedAt = DateTime.now();
      return online;
    } catch (_) {
      return false;
    }
  }

  Future<void> _loadOfflineOnlyPref() async {
    try {
      final prefs = await _preferences();
      if (!_offlineOnlyChanged) {
        _offlineOnly = prefs.getBool(_offlineOnlyPrefKey) ?? false;
      }
      if (!_offlinePrefChanged) {
        final saved = prefs.getString('translation_offline_engine');
        _offlineEnginePref = HyMtOfflinePreference.values.firstWhere(
          (value) => value.name == saved,
          orElse: () => HyMtOfflinePreference.auto,
        );
      }
      if (!_priorityChanged) {
        final saved = prefs.get(enginePriorityPrefKey);
        if (saved is List<String>) {
          _enginePriority = normalizeTranslationEnginePriority(saved);
        }
      }
      final savedDeeplxUrl = prefs.getString(_deeplxUrlPrefKey);
      if (!_deeplxConfigured &&
          savedDeeplxUrl != null &&
          savedDeeplxUrl.trim().isNotEmpty) {
        final verdict = assessDeepLXEndpoint(savedDeeplxUrl);
        if (verdict.isValid) {
          _deeplxUrl = verdict.normalizedUrl;
          _initEngines();
        } else {
          await prefs.remove(_deeplxUrlPrefKey);
          _deeplxRejectedUrl = savedDeeplxUrl.trim();
        }
      }
      await refreshRoutingPolicy();
    } catch (error) {
      debugPrint('Translation settings load: $error');
    }
    notifyListeners();
  }

  /// XLAT-DEEPLX-001: lưu/xoá URL DeepLX — `null` là xoá (ô để trống).
  Future<void> _persistDeeplxUrl(String? url) async {
    try {
      final prefs = await _preferences();
      if (url == null) {
        await prefs.remove(_deeplxUrlPrefKey);
      } else {
        await prefs.setString(_deeplxUrlPrefKey, url);
      }
    } catch (_) {}
  }

  // ==================== Static compat (cũ) ====================

  static String get serverUrl =>
      TranslationService()._deeplxUrl ?? 'http://localhost:1188/translate';

  static set serverUrl(String url) {
    TranslationService().configure(deeplxUrl: url);
  }

  static String get targetLangStatic => TranslationService()._targetLang;

  static set targetLangStatic(String lang) {
    TranslationService().configure(targetLang: lang);
  }
}

class _TranslationRoutingSnapshot {
  final List<TranslationEngine> engines;
  final HyMtOfflinePreference offlinePreference;
  final String cacheTag;

  _TranslationRoutingSnapshot({
    required Iterable<TranslationEngine> engines,
    required this.offlinePreference,
    required this.cacheTag,
  }) : engines = List.unmodifiable(engines);
}
