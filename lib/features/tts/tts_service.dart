// lib/features/tts/tts_service.dart

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:in4up_ai/in4up_ai.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/language/app_language.dart';
import '../../core/language/speech_brand_lexicon.dart';
import '../mascot/lipsync/services/tts_lip_sync_coordinator.dart';
import 'cache/tts_cache.dart';
import 'edge_voice_prefs.dart';
import 'engines/edge_tts_engine.dart';
import 'engines/fpt_tts_engine.dart';
import 'engines/openai_compat_tts_engine.dart';
import 'engines/tts_engine.dart';
import 'engines/google_tts_engine.dart';
import 'engines/offline_tts_engine.dart';
import 'engines/piper_tts_engine.dart';
import 'engines/zalo_tts_engine.dart';
import 'engines/vieneu_tts_engine.dart';
import 'package:in4up_stt/tts/vieneu_model_files.dart';
import 'package:in4up_stt/tts/vieneu_voice_import.dart';
import 'package:in4up_stt/tts/vieneu_tts_core.dart';
import 'package:in4up_stt/tts/vieneu_tts_paths.dart';
import 'audio_file_convert.dart';
import 'auto_language_identifier.dart';
import 'reader_voice_preference.dart';
import 'tts_candidate_router.dart';
import 'tts_engine_order_merge.dart';
import 'tts_settings.dart';
import 'tts_speech_text.dart';
import 'tts_text_chunker.dart';
import 'tts_playback_gate.dart';

export 'tts_playback_gate.dart' show TtsPlaybackLease;

export 'reader_voice_preference.dart';

/// PSRC-183/186 — kết quả import model GGUF kèm giọng mẫu.
class VieneuImportResult {
  /// Đường dẫn file .gguf đã copy vào documents (rỗng nếu chỉ import giọng).
  final String modelPath;

  /// Số giọng mẫu mới được nạp kèm.
  final int importedVoices;

  /// Id các giọng mới (dùng để UI hiển thị / test máy).
  final List<String> voiceIds;

  /// Biến thể THẬT SỰ đã ghi (suy từ chính file người dùng chọn — PSRC-214),
  /// không phải biến thể của dòng UI mà người dùng bấm.
  final VieneuModelVariant variant;

  /// Dung lượng file đã copy (byte).
  final int bytes;

  /// Engine có nạp được model này NGAY sau khi import không (PSRC-215).
  ///
  /// `readiness.blocker != null` ⇒ UI KHÔNG được báo "thành công" trơn: phải
  /// nêu đúng mảnh còn thiếu (thường là `sea_g2p.bin`).
  final VieneuEngineProbe readiness;

  const VieneuImportResult({
    required this.modelPath,
    required this.importedVoices,
    this.voiceIds = const <String>[],
    this.variant = VieneuModelVariant.q8_0,
    this.bytes = 0,
    this.readiness = const VieneuEngineProbe(blocker: null),
  });

  /// Engine sẵn sàng đọc ngay bằng model vừa import?
  bool get engineReady => readiness.blocker == null;

  /// Câu nguồn (key dịch) khi engine còn thiếu mảnh — rỗng nếu sẵn sàng.
  String get blockerMessage => readiness.message;
}

/// TTS-PREFETCH-001 — một câu SẮP được đọc, để [TtsService.prefetchUpcoming]
/// tạo trước vào cache.
@immutable
class TtsUpcomingUtterance {
  const TtsUpcomingUtterance(this.text, {required this.language});

  /// Chữ GỐC của câu (chưa làm sạch — TtsService tự làm như lúc phát).
  final String text;

  /// Locale cụ thể sẽ dùng khi phát (vd. `vi-VN`); `auto` thì không tạo trước.
  final String language;
}

/// Cổng tuần tự cho engine trên máy (một model, một worker): mỗi lúc chỉ MỘT
/// lần tổng hợp, và lượt của đọc thật ([acquire] với `foreground: true`)
/// luôn được ưu tiên hơn lượt đọc trước.
class _PrioritySynthGate {
  bool _busy = false;
  final _foreground = <Completer<void>>[];
  final _background = <Completer<void>>[];

  Future<void> acquire({required bool foreground}) {
    if (!_busy) {
      _busy = true;
      return Future<void>.value();
    }
    final waiter = Completer<void>();
    (foreground ? _foreground : _background).add(waiter);
    return waiter.future;
  }

  void release() {
    if (_foreground.isNotEmpty) {
      _foreground.removeAt(0).complete();
    } else if (_background.isNotEmpty) {
      _background.removeAt(0).complete();
    } else {
      _busy = false;
    }
  }
}

class TtsService extends ChangeNotifier {
  // ═══════════════════════════════════════
  // SINGLETON
  // ═══════════════════════════════════════

  static final TtsService _instance = TtsService._();
  factory TtsService() => _instance;
  TtsService._() {
    _init();
  }

  // ═══════════════════════════════════════
  // STATE
  // ═══════════════════════════════════════

  /// `late` + getter: dựng `AudioPlayer()` ngay trong constructor singleton sẽ
  /// đăng ký plugin, khiến MỌI test thuần chạm `TtsService()` (kể cả chỉ đọc
  /// một trường) chết vì thiếu plugin. Chỉ dựng khi thật sự phát âm thanh.
  AudioPlayer? _audioPlayerOrNull;
  AudioPlayer get _audioPlayer => _audioPlayerOrNull ??= AudioPlayer();

  final TtsCache _cache = TtsCache();
  final OfflineTtsEngine _offlineEngine = OfflineTtsEngine();

  // Settings Keys
  static const _kPriorityKey = 'tts_priority_mode';
  static const _kEngineOrderKey = 'tts_engine_order_json';
  static const _kFptApiKey = 'tts_fpt_api_key';
  static const _kZaloApiKey = 'tts_fpt_api_key'; // typo fixed in code below
  static const _kSpeedKey = 'tts_speed_val';
  static const _kPitchKey = 'tts_pitch_val';
  static const _kCleanSpeechKey = 'tts_clean_speech_text';

  // Settings
  TtsPriority _priority = TtsPriority.offlineFirst;
  String _language = 'auto';
  double _speed = 1.0;
  double _pitch = 1.0;

  /// TTS-CLEAN-001 — bỏ ký hiệu trình bày (`**`, gạch đầu dòng, link, số
  /// trang…) trước khi đọc. Mặc định BẬT; tắt = «Đọc nguyên văn».
  bool _cleanSpeechText = true;
  String? _selectedVoiceId;
  String? _fptApiKey;
  String? _zaloApiKey;
  bool _autoDetectLanguage = true;

  List<TtsEngineInfo> _engineOrder = [];

  // Status
  bool _isSpeaking = false;
  bool _isLoading = false;
  bool _stopRequested = false;

  // ── I4U18-PDF-OCR-TTS-001 (F3) — trọng tài phát ──────────────
  // `_stopRequested` một mình không đủ: `speak()` đặt lại nó về false ở đầu
  // mỗi câu, nên lệnh Stop rơi đúng vào lúc đó bị nuốt và câu kế vẫn phát
  // ("Stop xong vẫn phát"). Thêm một số THẾ HỆ chỉ tăng: mọi lệnh stop tăng
  // nó lên, và mọi tác vụ phát đang bay đều mang theo thế hệ của mình —
  // thế hệ cũ thì không được chạm vào AudioPlayer nữa.
  int _playbackEpoch = 0;

  // Tạm dừng là trạng thái RIÊNG: vòng `speakLines` phải ĐỢI ở đây thay vì
  // coi câu đã xong rồi chạy tiếp sang câu sau (lỗi "Pause không dừng âm").
  bool _paused = false;
  String _lastUsedEngine = '';
  String _detectedLanguage = '';
  String? _error;
  String? _lastVieneuFallbackReason;
  String? get lastVieneuFallbackReason => _lastVieneuFallbackReason;
  bool _isPrefetching = false;

  // Track source audio and the offline sentence being replayed after pause.
  bool _usingOfflineEngine = false;
  bool _pausedOfflineEngine = false;
  Future<void>? _offlineResumeFuture;

  // ★ FIX: Guard chống notify sau khi dispose
  bool _disposed = false;

  // Getters
  bool get isSpeaking => _isSpeaking;
  bool get isLoading => _isLoading;
  bool get isPaused => _paused;

  /// Thế hệ phát hiện tại — tác vụ async so sánh để biết mình còn hiệu lực.
  int get playbackEpoch => _playbackEpoch;

  final _playbackGate = TtsPlaybackGate();
  bool get playbackBlocked => _playbackGate.blocked;

  /// Reserve before the first await, then invalidate and stop existing audio.
  /// Hold the returned lease until recorder/native teardown actually finishes.
  Future<TtsPlaybackLease> blockPlayback() =>
      _playbackGate.acquireAfterStopping(() async {
        await stop(); // Invalidates pending epochs; ordinary stop is best effort.
        // Recording preparation must not swallow native stop failures. Confirm
        // both transports after the ordinary stop before granting a mic lease.
        // Chỉ đụng player nếu nó đã được dựng — dựng nó ở đây sẽ đăng ký
        // plugin ngay cả khi phiên này chưa hề phát âm thanh.
        await _audioPlayerOrNull?.stop();
        await _offlineEngine.stop();
      });

  bool _rejectBlockedPlayback() {
    if (!playbackBlocked) return false;
    _error = 'Giọng đọc tạm dừng trong khi luyện ghi âm.';
    _safeNotify();
    return true;
  }

  /// True khi [epoch] đã bị một lệnh stop mới hơn thay thế.
  bool isStaleEpoch(int epoch) => !_playbackGate.permits(epoch, _playbackEpoch);
  bool _playbackUnavailable = false;
  bool get playbackUnavailable => _playbackUnavailable;
  TtsReader? _lastReader;
  TtsReader? get lastReader => _lastReader;
  String get lastUsedEngine => _lastUsedEngine;
  String get detectedLanguage => _detectedLanguage;
  String? get error => _error;
  String get language => _language;
  double get speed => _speed;
  double get pitch => _pitch;
  bool get cleanSpeechText => _cleanSpeechText;
  String? get selectedVoiceId => _selectedVoiceId;
  String? get fptApiKey => _fptApiKey;
  String? get zaloApiKey => _zaloApiKey;
  bool get autoDetectLanguage => _autoDetectLanguage;
  TtsPriority get priority => _priority;
  bool get isPrefetching => _isPrefetching;
  List<TtsEngineInfo> get engineOrder => List.unmodifiable(_engineOrder);

  // ═══════════════════════════════════════
  // INIT
  // ═══════════════════════════════════════

  late final Future<void> settingsReady;
  final _readerPreferences = <TtsReader, ReaderVoicePreference>{};
  ReaderVoicePreference? preferenceFor(TtsReader? reader) => _readerPreferences[reader];

  Future<void> setReaderPreference(
      TtsReader reader, ReaderVoicePreference? value) async {
    await settingsReady;
    final prefs = await SharedPreferences.getInstance();
    if (!await ReaderVoicePreference.save(prefs, reader, value)) {
      throw StateError('Could not save TTS preference');
    }
    if (value == null) {
      _readerPreferences.remove(reader);
    } else {
      _readerPreferences[reader] = value;
    }
    _safeNotify();
  }

  void _init() {
    _buildDefaultEngineOrder();
    settingsReady = _loadPersistedSettings();

    // Không dựng `AudioPlayer` ở đây — xem [_audioPlayerOrNull]. Việc theo dõi
    // trạng thái player được gắn ở [_ensurePlayerStateWatched], ngay trước lần
    // phát đầu tiên.
  }

  bool _playerStateWatched = false;

  /// Gắn listener trạng thái player đúng MỘT lần, ở lần phát đầu tiên.
  void _ensurePlayerStateWatched() {
    if (_playerStateWatched) return;
    _playerStateWatched = true;
    _audioPlayer.playerStateStream.listen((state) {
      // ★ FIX: Chỉ xử lý stream khi đang dùng AudioPlayer (KHÔNG dùng OfflineEngine)
      if (_usingOfflineEngine) return;

      final wasPlaying = _isSpeaking;
      if (state.processingState == ProcessingState.completed) {
        _isSpeaking = false;
        TtsLipSyncCoordinator.instance.onStopped();
      } else if (state.playing) {
        _isSpeaking = true;
      }
      if (wasPlaying != _isSpeaking) _safeNotify();
    });
  }

  void _buildDefaultEngineOrder() {
    _engineOrder = buildDefaultEngineOrder();
  }

  /// PSRC-245 — danh sách engine + mức ưu tiên MẶC ĐỊNH (0 = thử trước).
  /// Hàm thuần, để `_loadPersistedSettings` trộn được thứ tự đã lưu với
  /// đúng mức ưu tiên mặc định thay vì nối engine mới xuống cuối.
  static List<TtsEngineInfo> buildDefaultEngineOrder() {
    return [
      const TtsEngineInfo(
        id: 'vieneu_tts',
        name: 'VieNeu-TTS (native)',
        description:
            'Giọng Việt neural, ngoại tuyến (audio.cpp GGUF, on-device)',
        isOnline: false,
        priority: 0,
      ),
      const TtsEngineInfo(
        id: 'piper_tts',
        name: 'Piper (neural / Sherpa)',
        description: 'Offline, giọng neural đã import',
        isOnline: false,
        priority: 1,
      ),
      const TtsEngineInfo(
        id: 'offline_tts',
        name: 'Offline (Máy)',
        description: 'Phát ngay, giọng máy hệ thống',
        isOnline: false,
        priority: 2,
      ),
      // TTS-EDGE-001 — Microsoft Edge Read Aloud (giao thức edge-tts):
      // giọng Neural cực tự nhiên, KHÔNG cần API key, miễn phí ⇒ làm
      // engine ONLINE ĐẦU TIÊN của cài đặt mới. User cũ (đã có saved
      // order) không bị xáo trộn: PSRC-245 — engine mới được chèn theo
      // mức ưu tiên MẶC ĐỊNH (xem `mergePersistedEngineOrder`), nên Edge
      // (3) vẫn rơi SAU các engine offline đang có, còn VieNeu (0) thì
      // KHÔNG bị đẩy xuống cuối nữa. Mạng chập chờn/
      // timeout ⇒ chuỗi `_getCandidateEngines` + emergency Offline lo
      // fallback (không nghẽn app).
      const TtsEngineInfo(
        id: 'edge_tts',
        name: 'Microsoft Edge TTS',
        description: 'Neural siêu tự nhiên, miễn phí, không cần key',
        priority: 3,
      ),
      const TtsEngineInfo(
        id: 'google_tts',
        name: 'Google TTS',
        description: 'Miễn phí, khá tự nhiên',
        priority: 4,
      ),
      const TtsEngineInfo(
        id: 'zalo_tts',
        name: 'Zalo AI',
        description: 'Tiếng Việt cực tự nhiên',
        needsApiKey: true,
        priority: 5,
      ),
      const TtsEngineInfo(
        id: 'fpt_tts',
        name: 'FPT.AI',
        description: 'Tiếng Việt tự nhiên, nhiều giọng',
        needsApiKey: true,
        priority: 6,
      ),
      // WP4 (API-005) — engine TTS qua tầng Server API (OpenAI tts-1,
      // Kokoro local/LAN…). Nằm SAU offline/Zalo/FPT ⇒ thứ tự mặc định của
      // user cũ KHÔNG đổi; user kéo lên trong cùng UI này nếu muốn. Chưa cấu
      // hình provider thì engine tự bỏ qua (chuỗi y hệt trước WP4).
      // Key/baseUrl/model dùng store chung WP0 (màn Server & API) — KHÔNG
      // nhập key riêng như Zalo/FPT.
      const TtsEngineInfo(
        id: 'openai_compat_tts',
        name: 'Server TTS (API)',
        description: 'OpenAI tts-1 / Kokoro — cấu hình ở Server & API',
        priority: 7,
      ),
    ];
  }

  Future<void> _loadPersistedSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      for (final reader in TtsReader.values) {
        final pref = ReaderVoicePreference.load(prefs, reader);
        if (pref != null && _engineOrder.any((e) => e.id == pref.engine)) {
          _readerPreferences[reader] = pref;
        }
      }
      final priorityStr = prefs.getString(_kPriorityKey);
      if (priorityStr != null) {
        for (final p in TtsPriority.values) {
          if (p.name == priorityStr) {
            _priority = p;
            break;
          }
        }
      }

      _fptApiKey = prefs.getString(_kFptApiKey);
      _zaloApiKey = prefs.getString(_kZaloApiKey);
      _speed = prefs.getDouble(_kSpeedKey) ?? _speed;
      _pitch = prefs.getDouble(_kPitchKey) ?? _pitch;
      _cleanSpeechText = prefs.getBool(_kCleanSpeechKey) ?? _cleanSpeechText;

      final engineJson = prefs.getString(_kEngineOrderKey);
      if (engineJson != null && engineJson.isNotEmpty) {
        final decoded = jsonDecode(engineJson) as List<dynamic>;
        final map = <String, bool>{};
        final orderList = <String>[];
        for (final item in decoded) {
          if (item is Map) {
            final id = item['id']?.toString() ?? '';
            final enabled = item['enabled'] == true;
            if (id.isNotEmpty) {
              map[id] = enabled;
              orderList.add(id);
            }
          }
        }

        // PSRC-245 — KHÔNG nối engine mới xuống cuối. Trước 1.29.0-Beta
        // hàm này append nên `vieneu_tts` bị xếp sau cả giọng máy ⇒ VieNeu
        // không bao giờ được gọi với người dùng nâng cấp (đọc bằng
        // Piper/hệ thống). `mergePersistedEngineOrder` chèn theo mức ưu
        // tiên mặc định, giữ thứ tự tương đối người dùng đã sắp.
        final mergeVersion =
            prefs.getInt(kEngineOrderVersionKey) ?? 1;
        _engineOrder = mergePersistedEngineOrder(
          defaults: buildDefaultEngineOrder(),
          persistedIds: orderList,
          persistedEnabled: map,
          reinsertAsNew: mergeVersion < kEngineOrderMergeVersion
              ? kEngineOrderReinsertOnMigration
              : const <String>{},
        );
        if (mergeVersion < kEngineOrderMergeVersion) {
          // Ghi lại NGAY thứ tự đã sửa: người dùng đã sờ vào Cài đặt trên
          // bản lỗi có thể đã bị lưu vieneu_tts ở cuối.
          await prefs.setInt(kEngineOrderVersionKey, kEngineOrderMergeVersion);
          await _saveSettings();
        }
      }
      _safeNotify();
    } catch (e) {
      debugPrint('⚠️ TtsService load settings error: $e');
    }
  }

  Future<void> _saveSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kPriorityKey, _priority.name);
      if (_fptApiKey != null) {
        await prefs.setString(_kFptApiKey, _fptApiKey!);
      } else {
        await prefs.remove(_kFptApiKey);
      }
      if (_zaloApiKey != null) {
        await prefs.setString(_kZaloApiKey, _zaloApiKey!);
      } else {
        await prefs.remove(_kZaloApiKey);
      }
      await prefs.setDouble(_kSpeedKey, _speed);
      await prefs.setDouble(_kPitchKey, _pitch);
      await prefs.setBool(_kCleanSpeechKey, _cleanSpeechText);

      final serialized = _engineOrder
          .map((e) => {'id': e.id, 'enabled': e.isEnabled})
          .toList();
      await prefs.setString(_kEngineOrderKey, jsonEncode(serialized));
    } catch (e) {
      debugPrint('⚠️ TtsService save settings error: $e');
    }
  }

  /// ★ FIX: Bọc notifyListeners để tránh crash khi đã dispose
  void _safeNotify() {
    if (_disposed) return;
    notifyListeners();
  }

  /// PSRC-183/186: revision RIÊNG cho danh sách giọng. Picker lắng nghe
  /// notifier này thay vì toàn bộ `TtsService` (vốn notify liên tục trong lúc
  /// phát nhạc ⇒ reload giọng/ nạp lại UI không cần thiết).
  final ValueNotifier<int> voicesRevision = ValueNotifier<int>(0);

  /// Thông báo danh sách giọng/model vừa đổi (import, clone, xoá giọng).
  void notifyVoicesChanged() {
    if (!_disposed) voicesRevision.value++;
    _safeNotify();
  }

  // ═══════════════════════════════════════
  // CONFIGURATION
  // ═══════════════════════════════════════

  /// Chữ sẽ được ĐỌC cho [text] theo cài đặt hiện tại (TTS-CLEAN-001).
  ///
  /// Mọi đường tổng hợp (đọc trực tiếp, đọc trước, «Tạo bản đọc», xuất file)
  /// đi qua đây để cùng một câu luôn ra cùng chữ — và cùng khoá cache.
  ///
  /// ADR-0100 D2: sau khi làm sạch trình bày, mở rộng CHỈ bản đọc của thương
  /// hiệu `In4Up` (`In bốn áp` / `In four Up`) & `worklist` → `work list` để
  /// không engine nào đọc thành "IN4UV"; chữ hiển thị vẫn giữ nguyên `In4Up`.
  String speechTextFor(String text, {String? language}) {
    final base = _cleanSpeechText ? speechTextForTts(text) : text;
    return SpeechBrandLexicon.expandForLocale(
      base,
      locale: language ?? _language,
    );
  }

  /// Bật/tắt bỏ ký hiệu khi đọc (tắt = «Đọc nguyên văn»).
  Future<void> setCleanSpeechText(bool value) async {
    if (_cleanSpeechText == value) return;
    _cleanSpeechText = value;
    _safeNotify();
    await _saveSettings();
  }

  static final RegExp _bcp47RegionPattern =
      RegExp(r'^[a-zA-Z]{2,3}[-_][a-zA-Z]{2}$');

  String _normalizeRequestedLocale(String raw) {
    final trimmed = raw.trim();
    if (_bcp47RegionPattern.hasMatch(trimmed)) {
      final parts = trimmed.replaceAll('_', '-').split('-');
      return '${parts[0].toLowerCase()}-${parts[1].toUpperCase()}';
    }
    return AppLanguageCatalog.fromCode(trimmed).ttsLocale;
  }

  void configure({
    String? language,
    double? speed,
    double? pitch,
    String? voiceId,
    String? fptApiKey,
    String? zaloApiKey,
    bool? autoDetect,
    TtsPriority? priority,
  }) {
    if (language != null) {
      final isAuto = language.toLowerCase() == 'auto';
      final normalized = isAuto ? 'auto' : _normalizeRequestedLocale(language);
      if (_language != normalized) _selectedVoiceId = null;
      _language = normalized;
    }
    if (speed != null) _speed = speed.clamp(0.25, 2.0);
    if (pitch != null) _pitch = pitch.clamp(0.5, 2.0);
    if (voiceId != null) _selectedVoiceId = voiceId;
    if (autoDetect != null) _autoDetectLanguage = autoDetect;
    if (priority != null) _priority = priority;
    if (fptApiKey != null) {
      _fptApiKey = fptApiKey.trim().isEmpty ? null : fptApiKey.trim();
    }
    if (zaloApiKey != null) {
      _zaloApiKey = zaloApiKey.trim().isEmpty ? null : zaloApiKey.trim();
    }
    _saveSettings();
    _safeNotify();
  }

  void reorderEngines(List<TtsEngineInfo> newOrder) {
    _engineOrder = newOrder
        .asMap()
        .entries
        .map((e) => e.value.copyWith(priority: e.key))
        .toList();
    _saveSettings();
    _safeNotify();
  }

  void toggleEngine(String engineId, bool enabled) {
    _engineOrder = _engineOrder.map((e) {
      if (e.id == engineId) return e.copyWith(isEnabled: enabled);
      return e;
    }).toList();
    _saveSettings();
    _safeNotify();
  }

  void setPriority(TtsPriority p) {
    _priority = p;
    _saveSettings();
    _safeNotify();
  }

  // ═══════════════════════════════════════
  // 🔥 SPEAK - CƠ CHẾ LINH HOẠT & ƯU TIÊN
  // ═══════════════════════════════════════

  /// Danh sách candidate engines theo thứ tự ưu tiên cấu hình.
  /// Nếu user đã chọn rõ một giọng Edge, lựa chọn đó được ưu tiên trước
  /// fallback offline (trừ chế độ `offlineOnly`).
  List<TtsEngineInfo> _getCandidateEngines(
    TtsPriority priority, {
    String? preferredEngineId,
    String? readerEngineId,
  }) =>
      orderTtsCandidates(
        engines: _engineOrder,
        priority: priority,
        preferredEngineId: preferredEngineId,
        readerEngineId: readerEngineId,
      );

  Future<(TtsPriority, List<TtsEngineInfo>, String?)> _route(
      String lang, ReaderVoicePreference? pref, bool matchVoiceLanguage) async {
    final effectivePriority = await _effectivePriority();
    final edgeEnabled = _engineOrder.any(
      (engine) => engine.id == 'edge_tts' && engine.isEnabled,
    );
    final edgeVoice =
        edgeEnabled && effectivePriority != TtsPriority.offlineOnly
            ? await _resolveEdgeVoice(lang, matchLanguage: matchVoiceLanguage)
            : null;
    final candidates = _getCandidateEngines(
      effectivePriority,
      preferredEngineId: edgeVoice == null ? null : 'edge_tts',
      readerEngineId: pref?.engine,
    );
    return (effectivePriority, candidates, edgeVoice);
  }

  Future<void> speak(String text,
      {String? language,
      TtsReader? reader,
      bool matchVoiceLanguage = false}) async {
    if (_rejectBlockedPlayback() || text.trim().isEmpty) return;
    // TTS-CLEAN-001 — đọc NỘI DUNG, không đọc ký hiệu trình bày. Làm TRƯỚC
    // khi nhận diện ngôn ngữ, chia đoạn và tra cache: `**Xin chào**` và
    // `Xin chào` dùng chung một bản ghi (kèm mở rộng brand `In4Up` ADR-0100).
    text = speechTextFor(text, language: language);
    if (text.trim().isEmpty) return;
    // TTS-PREFETCH-001: câu ĐANG đọc dành engine trước, đọc trước chờ tới
    // khi câu này có tiếng (xem [_releaseUpcoming]).
    _foregroundStarting = true;
    // Dừng âm đang phát nhưng KHÔNG tăng thế hệ: một câu mới trong cùng
    // phiên đọc không được vô hiệu hoá chính phiên đó.
    final epoch = _playbackEpoch;
    await settingsReady;
    if (isStaleEpoch(epoch)) return;
    await _silenceCurrentAudio();
    if (isStaleEpoch(epoch)) return;

    _error = null;
    _lastUsedEngine = '';
    _lastReader = reader;
    _playbackUnavailable = false;
    _stopRequested = false;
    _paused = false;
    _pausedOfflineEngine = false;
    _offlineResumeFuture = null;
    // Nguồn âm của câu trước đã tắt; cờ engine phải về mặc định để
    // `_awaitLineFinished` không tưởng nhầm là đang dùng giọng máy.
    _usingOfflineEngine = false;
    final lang = language == null
        ? await _resolveLanguage(text)
        : language.toLowerCase() == 'auto'
            ? (await AutoLanguageIdentifier.instance.detect(text)).ttsLocale
            : _normalizeRequestedLocale(language);
    if (isStaleEpoch(epoch)) return;
    _detectedLanguage = lang;

    // 1. Cache: KHÔNG dò bằng engineId 'any' nữa.
    // TTS-VOICE-CACHE-001 (audit 1.g): `get(engineId: 'any')` không bao giờ
    // khớp `put(engineId: engine.id)` ⇒ cache coi như chết; và nếu khớp thì
    // còn tệ hơn — một bản ghi giọng mặc định (nữ) sẽ phát đè lên giọng
    // người dùng vừa chọn. Giờ mỗi engine tự dò cache theo đúng danh tính
    // (engine + ngôn ngữ + giọng + tốc độ + cao độ).

    // 2. Chạy qua danh sách engine theo thứ tự ưu tiên. Chọn một giọng Edge
    // cụ thể là lựa chọn engine tường minh: thử Edge trước rồi mới fallback.
    // `offlineOnly` và công tắc tắt Edge vẫn được tôn trọng.
    // YT-TTS-READ-001: `auto` phải được RESOLVE theo loại mạng NGAY TẠI ĐÂY
    // (mỗi câu, có cache ngắn) rồi mới dùng cho cả chuỗi engine bên dưới.
    final pref = preferenceFor(reader);
    final (effectivePriority, candidates, edgeVoice) =
        await _route(lang, pref, matchVoiceLanguage);
    var remaining = text;
    void continueFrom(String suffix) => remaining = suffix;
    final played = await playFirstAvailable(candidates,
        cancelled: () => _stopRequested || isStaleEpoch(epoch),
        play: (engineInfo) async {
          if (!_engineSupportsLanguage(engineInfo.id, lang)) return false;
          final voice = pref?.voiceFor(engineInfo.id, lang);
          switch (engineInfo.id) {
            case 'vieneu_tts':
              // TTS-VIENEU-001 — VieNeu-TTS native (GGUF, audio.cpp, on-device,
              // chỉ tiếng Việt; _engineSupportsLanguage đã lọc lang ở trên).
              return _trySpeakVieneu(
                  remaining, lang, epoch, voice, continueFrom);

            case 'piper_tts':
              return _trySpeakPiper(remaining, lang, epoch, matchVoiceLanguage,
                  voice, continueFrom);

            case 'offline_tts':
              return _trySpeakOffline(remaining, lang, epoch,
                  voice: voice, voiceLocale: pref?.locale);

            case 'edge_tts':
              // TTS-EDGE-001 — không cần key, mọi ngôn ngữ: thử trực tiếp;
              // `_trySpeakOnline` tự check mạng + timeout 15s → false ⇒ chuỗi
              // chạy tiếp engine kế (fallback mượt, không nghẽn app).
              // TTS-EDGE-VOICE-001 — dùng giọng Edge đã chọn theo ngôn ngữ
              // (EdgeVoicePrefs); chưa chọn → null → engine tự chọn mặc định.
              return _trySpeakOnline(
                EdgeTtsEngine(),
                remaining,
                lang,
                voiceOverride: voice ?? edgeVoice,
                epoch: epoch,
                continueFrom: continueFrom,
                matchVoiceLanguage: matchVoiceLanguage,
              );

            case 'google_tts':
              return _trySpeakOnline(GoogleTtsEngine(), remaining, lang,
                  epoch: epoch,
                  continueFrom: continueFrom,
                  matchVoiceLanguage: matchVoiceLanguage);

            case 'zalo_tts':
              if (_zaloApiKey != null &&
                  _zaloApiKey!.isNotEmpty &&
                  lang.startsWith('vi')) {
                return _trySpeakOnline(
                  ZaloTtsEngine(apiKey: _zaloApiKey),
                  remaining,
                  lang,
                  epoch: epoch,
                  continueFrom: continueFrom,
                  matchVoiceLanguage: matchVoiceLanguage,
                );
              }
              return false;

            case 'fpt_tts':
              if (_fptApiKey != null &&
                  _fptApiKey!.isNotEmpty &&
                  lang.startsWith('vi')) {
                return _trySpeakOnline(
                  FptTtsEngine(apiKey: _fptApiKey),
                  remaining,
                  lang,
                  epoch: epoch,
                  continueFrom: continueFrom,
                  matchVoiceLanguage: matchVoiceLanguage,
                );
              }
              return false;

            case 'openai_compat_tts':
              // WP4 (API-005): chỉ chạy khi đã có provider hỗ trợ TTS trong
              // store chung WP0 (routing tts ≠ offlineOnly). Chưa cấu hình →
              // bỏ qua — chuỗi TTS y hệt như trước khi có engine này.
              final apiEngine = await _resolveApiTtsEngine();
              if (apiEngine != null) {
                return _trySpeakOnline(apiEngine, remaining, lang,
                    epoch: epoch,
                    continueFrom: continueFrom,
                    matchVoiceLanguage: matchVoiceLanguage);
              }
              return false;
          }
          return false;
        });
    _releaseUpcoming();

    if (played &&
        effectivePriority == TtsPriority.offlineFirst &&
        pref == null &&
        !_stopRequested &&
        !isStaleEpoch(epoch)) {
      _prefetchOnline(text, lang, matchVoiceLanguage: matchVoiceLanguage);
    }
    if (!played && !_stopRequested && !isStaleEpoch(epoch)) {
      _lastUsedEngine = '';
      _playbackUnavailable = true;
      _error = 'Không có engine TTS nào phát được văn bản này ($lang).';
      _isLoading = false;
      _isSpeaking = false;
      _safeNotify();
    }
  }

  /// PSRC-187 — phát [text] theo TỪNG ĐOẠN bằng một engine tổng hợp ra file.
  ///
  /// Tab Đọc đưa nguyên một dòng (có khi cả trang) cho TTS. Trước đây engine
  /// phải tổng hợp xong CẢ dòng mới có tiếng; với Piper cả dòng còn bị nhồi
  /// vào một lượt chạy model — RAM đỉnh tăng mạnh theo độ dài dòng (đo trên
  /// x86-64: 935 MB với 786 ký tự, 3,4 GB với 2751 ký tự), nhiều khả năng đủ
  /// để Android giết app (suy ra, chưa đo trên máy); với engine online thì
  /// dòng dài dễ quá hạn 15 s rồi rơi về engine khác.
  ///
  /// [prepare] biến một đoạn thành âm thanh sẵn sàng phát (file cache hoặc
  /// URL); trả `null` nếu engine không làm được. Đoạn KẾ TIẾP được chuẩn bị
  /// ngay trong lúc đoạn hiện tại đang phát ⇒ không hở tiếng giữa các đoạn.
  ///
  /// On failure the next configured engine gets only the unplayed suffix.
  Future<bool> _speakPreparedChunks({
    required String text,
    required void Function(String) continueFrom,
    required int epoch,
    required int maxChars,
    required Future<_PreparedChunk?> Function(String chunk) prepare,
    double? playbackSpeed,
  }) async {
    final chunks = chunkTextForTts(text, maxChars);
    if (chunks.isEmpty) return false;

    bool cancelled() => _stopRequested || isStaleEpoch(epoch);

    // Không bao giờ ném: future "đoạn kế" có thể bị bỏ lại khi người dùng
    // bấm Dừng — lỗi của nó không được thành lỗi không ai nhận.
    Future<_PreparedChunk?> safePrepare(String chunk) async {
      try {
        return (await prepare(chunk))?.withSpokenText(chunk);
      } catch (e) {
        debugPrint('⚠️ TTS: không chuẩn bị được đoạn (${chunk.length} ký tự): $e');
        return null;
      }
    }

    Future<bool> play(_PreparedChunk chunk) {
      final path = chunk.path;
      if (path != null) {
        return _playFile(
          path,
          epoch,
          chunk.label,
          playbackSpeed: playbackSpeed,
          spokenText: chunk.spokenText,
        );
      }
      return _playUrl(
        chunk.url!,
        epoch,
        chunk.label,
        spokenText: chunk.spokenText,
      );
    }

    Future<bool> tryNextEngine(int from) async {
      await _awaitLineFinished(epoch);
      if (cancelled()) return true;
      continueFrom(chunks.sublist(from).join(' '));
      return false;
    }

    _usingOfflineEngine = false;
    _isLoading = true;
    _safeNotify();

    var pending = safePrepare(chunks.first);
    for (var i = 0; i < chunks.length; i++) {
      var prepared = await pending;
      if (cancelled()) {
        _isLoading = false;
        return i > 0;
      }
      // Chuẩn bị SẴN đoạn kế ngay bây giờ — nó chạy song song với lúc đoạn
      // này phát (Piper/VieNeu tổng hợp trong worker isolate).
      if (i + 1 < chunks.length) pending = safePrepare(chunks[i + 1]);

      if (prepared == null) {
        _isLoading = false;
        _safeNotify();
        if (i == 0) return false;
        return tryNextEngine(i);
      }

      if (i > 0) {
        // Đoạn trước phải phát XONG (và không đang tạm dừng) mới tới đoạn này.
        await _awaitLineFinished(epoch);
        if (cancelled()) {
          _isLoading = false;
          return true;
        }
      }

      _isLoading = false;
      _safeNotify();
      // Câu hiện tại đã có tiếng ⇒ cho phép tạo trước các câu kế.
      if (i == 0) _releaseUpcoming();
      var ok = await play(prepared);
      if (!ok && prepared.fromCache && !cancelled()) {
        // File cache hỏng ⇒ xoá và tổng hợp lại ĐÚNG MỘT lần. Bị Dừng thì
        // không phải cache hỏng: không xoá file hợp lệ.
        try {
          await File(prepared.path!).delete();
        } catch (_) {}
        prepared = await safePrepare(chunks[i]);
        if (cancelled()) return i > 0;
        if (prepared != null && !prepared.fromCache) {
          _safeNotify();
          ok = await play(prepared);
        }
      }
      if (!ok) {
        if (cancelled()) return i > 0;
        if (i == 0) return false;
        return tryNextEngine(i);
      }
    }
    return true;
  }

  /// Thử phát bằng Sherpa Piper neural TTS.
  /// Trả về true nếu thành công, false nếu không có model / lỗi để tự động fallback.
  ///
  /// PSRC-187: đọc theo từng đoạn ≤ [kPiperTtsChunkChars] ([_speakPreparedChunks]).
  Future<bool> _trySpeakPiper(String text, String lang, int epoch, bool matchVoiceLanguage, String? readerVoice, void Function(String) continueFrom) async {
    try {
      final piper = PiperTtsEngine.instance;
      if (!await piper.isAvailable()) return false;
      if (isStaleEpoch(epoch)) return false;

      // PSRC-230 — GIẢI giọng TRƯỚC khi tổng hợp/cache: câu tiếng Anh trong
      // tài liệu song ngữ phải dùng giọng tiếng Anh; không có giọng phù hợp
      // thì trả false để chuỗi engine chạy tiếp (thà fallback còn hơn đọc
      // tiếng Anh bằng giọng Việt).
      //
      // Bản cũ truyền `voiceId: null` khi `matchVoiceLanguage` và cache theo
      // `null` ⇒ mọi ngôn ngữ dùng chung một bản ghi giọng người dùng chọn.
      final voiceId =
          await _piperVoiceFor(lang, readerVoice, matchVoiceLanguage);
      if (voiceId == null) {
        debugPrint('ℹ️ Piper: không có giọng phù hợp cho $lang — '
            'chuyển engine kế tiếp');
        return false;
      }
      return await _speakPreparedChunks(
        text: text,
        continueFrom: continueFrom,
        epoch: epoch,
        maxChars: kPiperTtsChunkChars,
        prepare: (chunk) async {
          final audio = await _localChunkAudio(
            engineId: piper.id,
            chunk: chunk,
            lang: lang,
            voiceId: voiceId,
            foreground: true,
            onFailure: (error) => debugPrint(
                'ℹ️ Sherpa Piper TTS không khả dụng cho $lang ($error), '
                'fallback sang engine tiếp theo'),
            // TTS-SPEED-001: tổng hợp ở 1,0×, tốc độ do player áp (giữ cao
            // độ). Trước đây Piper vừa tổng hợp ở `_speed` vừa `setSpeed`
            // ⇒ chọn 1,5× nghe thành ~2,25×.
            synthesize: () => piper.synthesize(
              text: chunk,
              language: lang,
              speed: kLocalTtsCacheSpeed,
              pitch: kLocalTtsCachePitch,
              voiceId: voiceId,
            ),
          );
          if (audio == null) return null;
          return audio.fromCache
              ? _PreparedChunk.file(
                  audio.path,
                  '💾 Cache · Sherpa Piper · $voiceId',
                  fromCache: true,
                )
              : _PreparedChunk.file(audio.path, '🎙️ Sherpa Piper · $voiceId');
        },
      );
    } catch (e) {
      debugPrint('⚠️ Piper TTS error: $e, fallback tiếp');
      _isLoading = false;
      _safeNotify();
      return false;
    }
  }

  /// Thử phát bằng VieNeu-TTS native (audio.cpp GGUF, on-device, chỉ tiếng Việt).
  /// Trả về true nếu thành công, false nếu model chưa import / lỗi native
  /// để TtsService tự fallback qua engine kế tiếp (không crash app).
  Future<bool> _trySpeakVieneu(String text, String lang, int epoch, String? readerVoice, void Function(String) continueFrom) async {
    try {
      final vieneu = VieneuTtsEngine.instance;
      _lastVieneuFallbackReason = null;
      final ready = await _readyVieneu(readerVoice);
      if (ready == null) {
        _lastVieneuFallbackReason = vieneu.lastInitError ??
            vieneu.blockingReason ??
            'VieNeu-TTS chưa sẵn sàng';
        debugPrint('⚠️ VieNeu-TTS fallback: $_lastVieneuFallbackReason');
        return false;
      }
      if (isStaleEpoch(epoch)) return false;

      // Cache theo đúng danh tính (text + ngôn ngữ + engine + biến thể +
      // giọng) — TTS-VOICE-CACHE-001. Tốc độ KHÔNG nằm trong danh tính nữa
      // (TTS-SPEED-001): VieNeu bỏ qua tốc độ/cao độ, player áp tốc độ.
      final voiceId = ready.voiceId;
      final selectedVariant = ready.variant;
      // PSRC-187: văn bản dài được chia đoạn (cùng một đường với Piper/online).
      return await _speakPreparedChunks(
        text: text,
        continueFrom: continueFrom,
        epoch: epoch,
        maxChars: vieneu.maxCharsPerRequest,
        prepare: (chunk) async {
          final audio = await _localChunkAudio(
            engineId: vieneu.id,
            chunk: chunk,
            lang: lang,
            voiceId: voiceId,
            modelVariant: selectedVariant.name,
            foreground: true,
            onFailure: (error) {
              _lastVieneuFallbackReason = error;
              debugPrint(
                  'ℹ️ VieNeu-TTS không khả dụng cho $lang ($error), fallback sang engine tiếp theo');
            },
            synthesize: () => vieneu.synthesize(
              text: chunk,
              language: lang,
              speed: kLocalTtsCacheSpeed,
              pitch: kLocalTtsCachePitch,
              voiceId: voiceId,
            ),
          );
          if (audio == null) return null;
          return audio.fromCache
              ? _PreparedChunk.file(
                  audio.path,
                  '💾 Cache · VieNeu-TTS · $voiceId',
                  fromCache: true,
                )
              : _PreparedChunk.file(audio.path, '🇻🇳 VieNeu-TTS · $voiceId');
        },
      );
    } catch (e) {
      _lastVieneuFallbackReason = e.toString();
      debugPrint('⚠️ VieNeu-TTS error: $e, fallback tiếp');
      _isLoading = false;
      _safeNotify();
      return false;
    }
  }

  /// Kết quả một lần import model GGUF (PSRC-183/186). UI cần biết cả số
  /// giọng mẫu được nạp kèm để không báo "đã import" trong khi danh sách
  /// giọng vẫn trống.
  Future<VieneuImportResult> importVieneuModel(File file,
      {VieneuModelVariant variant = VieneuModelVariant.q8_0}) async {
    // PSRC-214 — MỌI lối import (nút trên từng dòng biến thể, nút "Import
    // Q8_0 (~170 MB)", import trọn bộ) đi qua ĐÚNG hàm này. Trước 1.29 nó chỉ
    // kiểm đuôi file rồi copy vào `vieneu_tts/<biến thể của DÒNG>.gguf`:
    //   * tệp không phải GGUF (tải hụt, HTML, .bin) vẫn được "nhận";
    //   * tệp đúng nhưng khác dòng người dùng bấm ⇒ lưu dưới tên biến thể
    //     khác ⇒ dòng đó vẫn "Chưa import" và người dùng thấy như KHÔNG nhận.
    // Giờ: kiểm thật (đuôi + dung lượng + chữ ký GGUF) và lấy biến thể từ
    // CHÍNH tên file.
    if (!await file.exists()) {
      throw VieneuModelImportException(
        VieneuModelFileProblem.empty,
        path: file.path,
      );
    }

    final report = await inspectVieneuModelOnDisk(file.path);
    if (!report.ok) {
      throw VieneuModelImportException(report.problem!, path: file.path);
    }

    final detectedName = report.variantName ?? variant.name;
    final effectiveVariant = VieneuModelVariant.values.firstWhere(
      (v) => v.name == detectedName,
      orElse: () => variant,
    );

    final dir = await getApplicationDocumentsDirectory();
    final vieneuDir = Directory(p.join(dir.path, 'vieneu_tts'));
    if (!await vieneuDir.exists()) {
      await vieneuDir.create(recursive: true);
    }

    // Chỉ tạo thư mục, KHÔNG sinh placeholder ref_codes.txt (PSRC-187).
    final voicesDir = Directory(p.join(vieneuDir.path, 'voices'));
    if (!await voicesDir.exists()) {
      await voicesDir.create(recursive: true);
    }

    final target = File(p.join(vieneuDir.path, effectiveVariant.fileName));
    if (!p.equals(p.normalize(file.absolute.path), p.normalize(target.absolute.path))) {
      final staged = File('${target.path}.part');
      await file.copy(staged.path);
      await staged.rename(target.path);
    }
    // Ghi biến thể THẬT vào prefs ⇒ lần mở app sau engine nạp đúng file vừa
    // import, không phải biến thể người dùng bấm nhầm (PSRC-214/183).
    await setSelectedVieneuModelVariant(effectiveVariant);

    // PSRC-186: `file_picker` thường trả bản COPY trong cache của app, nên
    // dò nhiều vị trí (cạnh GGUF, thư mục cha, chính thư mục bundle) thay vì
    // chỉ `dirname(file)/voices`. Mỗi thư mục giọng phải có dữ liệu thật.
    final voiceIds = <String>[];
    try {
      voiceIds.addAll(await _importBundledVoicesFromSource(
        ggufPath: file.path,
        targetVoicesDir: voicesDir.path,
      ));
    } catch (e) {
      debugPrint('⚠️ VieNeu voices import kèm GGUF bỏ qua: $e');
    }

    // PSRC-183: worker có thể đang giữ model CŨ. Dọn để lần phát tới nạp
    // đúng file vừa import; trạng thái UI (model/engine) được làm mới.
    await VieneuTtsEngine.instance.invalidate();
    // PSRC-215: hỏi engine NGAY sau khi copy — chỉ báo "thành công" khi đủ
    // model + native + `sea_g2p.bin`. Trước 1.29 UI báo xanh trong khi engine
    // còn thiếu từ điển phát âm (không đọc được câu nào).
    final readiness =
        await VieneuTtsEngine.instance.probe(modelVariant: effectiveVariant);
    notifyVoicesChanged();
    return VieneuImportResult(
      modelPath: target.path,
      importedVoices: voiceIds.length,
      voiceIds: List<String>.unmodifiable(voiceIds),
      variant: effectiveVariant,
      bytes: report.bytes,
      readiness: readiness,
    );
  }

  /// PSRC-186 — dò các thư mục `voices/` đi kèm GGUF và copy giọng hợp lệ.
  /// Trả về id các giọng mới (không ghi đè giọng đã có dữ liệu thật).
  Future<List<String>> _importBundledVoicesFromSource({
    required String ggufPath,
    required String targetVoicesDir,
  }) async {
    final imported = <String>[];
    for (final candidate in bundledVoiceDirCandidates(ggufPath)) {
      final source = Directory(candidate);
      if (!await source.exists()) continue;
      final ids = await _importVoiceFoldersFromDirectory(source, targetVoicesDir);
      for (final id in ids) {
        if (!imported.contains(id)) imported.add(id);
      }
    }
    if (imported.isNotEmpty) {
      debugPrint('✅ VieNeu đã import ${imported.length} giọng kèm GGUF');
    }
    return imported;
  }

  /// Copy các thư mục giọng con của [sourceDir] (hoặc chính [sourceDir] nếu
  /// nó là một giọng đơn lẻ) vào [targetVoicesDir].
  Future<List<String>> _importVoiceFoldersFromDirectory(
    Directory sourceDir,
    String targetVoicesDir,
  ) async {
    final result = await importVieneuVoiceTree(sourceDir, Directory(targetVoicesDir));
    return result.imported.toList();
  }

  /// PSRC-186 — import TRỌN BỘ từ thư mục người dùng chọn: mọi file .gguf
  /// (Q8_0/bf16) + mọi thư mục `voices/`. Cần cho Android/SAF nếu file
  /// GGUF bị copy vào cache và tự động dò cạnh file không đủ.
  Future<VieneuImportResult> importVieneuBundleFromDirectory(
      String sourceDirPath, {String? sourceName}) async {
    final sourceDir = Directory(sourceDirPath);
    if (!await sourceDir.exists()) {
      throw FileSystemException('Thư mục không tồn tại', sourceDirPath);
    }
    final ggufFiles = await _findFilesUnder(sourceDir, maxDepth: 4)
        .where((f) => p.extension(f.path).toLowerCase() == '.gguf')
        .toList();
    String? modelPath;
    VieneuImportResult? lastModelImport;
    final voiceIds = <String>[];
    for (final gguf in ggufFiles) {
      final name = detectVieneuVariantName(gguf.path) ??
          VieneuModelVariant.q8_0.name;
      final variant = VieneuModelVariant.values.firstWhere(
        (v) => v.name == name,
        orElse: () => VieneuModelVariant.q8_0,
      );
      // PSRC-214: `importVieneuModel` tự kiểm file + tự chọn biến thể theo
      // CHÍNH tên tệp, nên mọi đường (một tệp / nhiều tệp / cả thư mục) đều
      // cho cùng một kết quả như nhau.
      final result = await importVieneuModel(gguf, variant: variant);
      modelPath ??= result.modelPath;
      lastModelImport ??= result;
      for (final id in result.voiceIds) {
        if (!voiceIds.contains(id)) voiceIds.add(id);
      }
    }

    // Scan every logical voice in flat/JSON/nested packs; samples/ stays
    // attached to its owner rather than becoming another selectable voice.
    final dir = await getApplicationDocumentsDirectory();
    final targetVoicesDir =
        Directory(p.join(dir.path, 'vieneu_tts', 'voices'));
    if (!await targetVoicesDir.exists()) {
      await targetVoicesDir.create(recursive: true);
    }

    // PSRC-249 — copy sea_g2p.bin nếu có trong thư mục trọn bộ (cũng quét
    // đệ quy độ sâu ≤ 4) để người dùng có sẵn gói offline không bị báo thiếu
    // từ điển phát âm sau khi import trọn bộ.
    final targetG2p = File(p.join(dir.path, 'vieneu_tts', 'sea_g2p.bin'));
    if (!await targetG2p.exists() || await targetG2p.length() == 0) {
      await for (final file in _findFilesUnder(sourceDir, maxDepth: 4)) {
        if (p.basename(file.path).toLowerCase() == 'sea_g2p.bin' &&
            await file.length() > 0) {
          await targetG2p.parent.create(recursive: true);
          await file.copy(targetG2p.path);
          break;
        }
      }
    }
    final voiceReport = await importVieneuVoiceTree(sourceDir, targetVoicesDir,
        rootName: sourceName);
    voiceIds.addAll(voiceReport.imported.where((id) => !voiceIds.contains(id)));
    if (modelPath == null && voiceReport.found.isEmpty && voiceIds.isEmpty) {
      throw const VieneuVoiceImportException(VieneuVoiceImportProblem.noVoiceData);
    }
    await VieneuTtsEngine.instance.invalidate();
    // PSRC-215: trạng thái engine sau khi import trọn bộ — cùng một câu trả
    // lời như import một tệp, không có "đường tắt báo thành công".
    final readiness = await VieneuTtsEngine.instance.probe(
        modelVariant: lastModelImport?.variant);
    notifyVoicesChanged();
    return VieneuImportResult(
      modelPath: modelPath ?? '',
      importedVoices: voiceIds.length,
      voiceIds: List<String>.unmodifiable(voiceIds),
      variant: lastModelImport?.variant ?? VieneuModelVariant.q8_0,
      bytes: lastModelImport?.bytes ?? 0,
      readiness: readiness,
    );
  }

  /// Duyệt file có giới hạn độ sâu (tránh `list(recursive: true)` đi vào
  /// thư mục hệ thống khổng lồ khi người dùng chọn sai thư mục).
  Stream<File> _findFilesUnder(Directory root, {required int maxDepth}) async* {
    if (maxDepth < 0 || !await root.exists()) return;
    await for (final entity in root.list(recursive: false)) {
      if (entity is File) {
        yield entity;
      } else if (entity is Directory &&
          !p.basename(entity.path).startsWith('.')) {
        yield* _findFilesUnder(entity, maxDepth: maxDepth - 1);
      }
    }
  }

  /// PSRC-185/186 — import giọng VieNeu từ thư mục do người dùng chọn.
  /// Hỗ trợ: thư mục chứa `voices/`, thư mục chứa nhiều giọng con, hoặc
  /// chính là một giọng đơn lẻ. Trả về số giọng MỚI.
  ///
  /// PSRC-217 — vì sao báo "lỗi import giọng" trước 1.29 và cách sửa:
  ///   * `Directory.list()` trên Android/SAF ném `FileSystemException` khi
  ///     người dùng chọn một thư mục ngoài vùng app được đọc ⇒ trước đây lỗi
  ///     này nổi lên UI thành câu chung "Lỗi import giọng". Nay
  ///     [findVieneuVoiceFolders] gói lại thành
  ///     [VieneuVoiceImportProblem.unreadable] để UI nói đúng việc cần làm
  ///     (cấp quyền / chọn tệp trực tiếp).
  ///   * Thư mục chỉ có giọng ĐÃ import ⇒ trước đây `ids.isEmpty` bị coi là
  ///     lỗi ("Không tìm thấy giọng hợp lệ") dù không có gì sai. Nay trả 0
  ///     (UI báo "đã có, không có giọng mới") và chỉ ném khi thư mục THẬT SỰ
  ///     không có dữ liệu giọng.
  Future<int> importVieneuVoicesFromDirectory(String sourceVoicesDirPath,
      {String? sourceName}) async {
    final sourceDir = Directory(sourceVoicesDirPath);
    final nested = Directory(p.join(sourceDir.path, 'voices'));
    final chosen = await nested.exists() ? nested : sourceDir;

    final dir = await getApplicationDocumentsDirectory();
    final targetVoicesDir = Directory(p.join(dir.path, 'vieneu_tts', 'voices'));
    final report = await importVieneuVoiceTree(chosen, targetVoicesDir,
        rootName: sourceName);
    if (report.found.isEmpty) {
      final detail = await describeVieneuFolderContents(chosen);
      throw VieneuVoiceImportException(
        VieneuVoiceImportProblem.noVoiceData, detail: detail,
      );
    }
    await VieneuTtsEngine.instance.invalidate();
    notifyVoicesChanged();
    return report.imported.length;
  }

  /// PSRC-186 — fallback khi platform không hỗ trợ chọn thư mục
  /// (`getDirectoryPath` trên Android/SAF): người dùng chọn nhiều file
  /// `ref_codes.txt` / `speaker.emb.txt` / `ref_codes.bin` trực tiếp.
  ///
  /// Tên file/preset quyết định từng giọng; không dùng thư mục timestamp
  /// của file_picker làm danh tính. Tên chuẩn generic dùng `imported_voice`.
  Future<int> importVieneuVoiceFiles(List<String> sourcePaths) async {
    final staging = await (await getTemporaryDirectory()).createTemp('vieneu_files_');
    try {
      // Preserve original names, not file_picker's timestamp parent folder.
      for (final path in sourcePaths) {
        final source = File(path);
        if (!await source.exists()) continue;
        final target = File(p.join(staging.path, p.basename(path)));
        if (await target.exists()) {
          throw const VieneuVoiceImportException(VieneuVoiceImportProblem.noVoiceData,
              detail: 'Ambiguous duplicate filenames; import the containing folder instead');
        }
        await source.copy(target.path);
      }
      return await importVieneuVoicesFromDirectory(staging.path,
          sourceName: 'imported_voice');
    } finally {
      await staging.delete(recursive: true);
    }
  }

  /// PSRC-185 — import các file mẫu WAV từ thư mục có sẵn vào vùng tạm của
  /// VoiceClone. Chỉ nhận `.wav` (đúng định dạng native đọc được), duyệt cả
  /// thư mục con. Trả về số file đã copy.
  Future<int> importVieneuSamplesFromDirectory(String sourceDirPath) async {
    final sourceDir = Directory(sourceDirPath);
    if (!await sourceDir.exists()) {
      throw FileSystemException('Thư mục không tồn tại', sourceDirPath);
    }
    final paths = <String>[];
    await for (final entity in sourceDir.list(recursive: true)) {
      if (entity is File && isVieneuVoiceSampleFile(entity.path)) {
        paths.add(entity.path);
      }
    }
    return importVieneuSampleFiles(paths);
  }

  /// Fallback cho platform không hỗ trợ `getDirectoryPath` (Android/SAF):
  /// người dùng chọn NHIỀU file WAV trực tiếp.
  Future<int> importVieneuSampleFiles(List<String> sourcePaths) async {
    final dir = await getApplicationDocumentsDirectory();
    final tempDir = Directory(p.join(
        dir.path, 'vieneu_tts', 'cloned_voices', vieneuTempSamplesDirName));
    if (!await tempDir.exists()) {
      await tempDir.create(recursive: true);
    }
    var copied = 0;
    for (final sourcePath in sourcePaths) {
      if (!isVieneuVoiceSampleFile(sourcePath)) continue;
      final source = File(sourcePath);
      if (!await source.exists()) continue;
      final fileName = p.basename(sourcePath);
      var sequence = 0;
      var target = File(uniqueVieneuCopyPath(tempDir.path, fileName, sequence));
      while (await target.exists()) {
        sequence++;
        target = File(uniqueVieneuCopyPath(tempDir.path, fileName, sequence));
      }
      await source.copy(target.path);
      copied++;
    }
    if (copied == 0) {
      throw FileSystemException('Không tìm thấy file WAV trong thư mục');
    }
    _safeNotify();
    return copied;
  }

  /// Số mẫu WAV đang chờ tạo giọng (hiển thị trong VoiceCloneSection).
  Future<int> getVieneuSampleCount() async {
    final dir = await getApplicationDocumentsDirectory();
    final tempDir = Directory(p.join(
        dir.path, 'vieneu_tts', 'cloned_voices', vieneuTempSamplesDirName));
    if (!await tempDir.exists()) return 0;
    var count = 0;
    await for (final entity in tempDir.list()) {
      if (entity is File && isVieneuVoiceSampleFile(entity.path)) count++;
    }
    return count;
  }

  /// Dọn mẫu tạm CHỈ SAU KHI clone thành công (PSRC-184: bản cũ xoá trước,
  /// nên một lần clone lỗi là mất sạch mẫu đã thu âm).
  Future<void> clearVieneuTempSamples() async {
    final dir = await getApplicationDocumentsDirectory();
    final tempDir = Directory(p.join(
        dir.path, 'vieneu_tts', 'cloned_voices', vieneuTempSamplesDirName));
    if (!await tempDir.exists()) return;
    await for (final entity in tempDir.list()) {
      if (entity is File) {
        try {
          await entity.delete();
        } catch (_) {}
      }
    }
    _safeNotify();
  }

  /// PSRC-184 — bảo đảm worker đã nạp model TRƯỚC khi gọi clone giọng.
  /// Đi qua engine (có lock + áp đúng biến thể) thay vì gọi `core.init`
  /// trực tiếp từ UI rồi kiểm tra `isInitialized` trong lúc init còn đang bay.
  ///
  /// PSRC-218 — trước 1.29 hàm này ném `StateError('VieNeu worker chưa khởi
  /// tạo')` cho MỌI trường hợp thiếu (chưa import model / thiếu native / thiếu
  /// `sea_g2p.bin` / file hỏng) ⇒ màn "tạo giọng từ mẫu" chỉ nói câu chung.
  /// Nay [VieneuTtsEngine.probe] cho biết mảnh nào thiếu và ném
  /// [VieneuEngineNotReadyException] mang theo đúng lý do đó.
  Future<void> ensureVieneuWorkerReady() async {
    final engine = VieneuTtsEngine.instance;
    final variant = await getSelectedVieneuModelVariant();
    final probe = await engine.probe(modelVariant: variant);
    if (probe.blocker != null) {
      throw VieneuEngineNotReadyException(
        message: probe.message,
        blocker: probe.blocker,
        // THƯ-32: chi tiết phân loại lỗi nạp thư viện (thiếu file / phụ
        // thuộc / kiến trúc) đi cùng câu dịch — log/issue nêu đúng việc
        // cần làm thay vì mỗi thứ một câu chung.
        detail: probe.nativeIssueDetail,
      );
    }
    await engine.init(modelVariant: variant, voiceId: _selectedVoiceId);
    if (!engine.isInitialized) {
      final reasonKey = probe.message.isNotEmpty
          ? probe.message
          : (engine.blockingReason ??
              vieneuEngineBlockerMessage(
                  VieneuEngineBlocker.engineLoadFailed));
      throw VieneuEngineNotReadyException(
        message: reasonKey,
        blocker: probe.blocker,
        detail: engine.lastInitError,
      );
    }
  }

  // ══════════════════════════════════════════════════════════════════════════════
  // GIAI ĐOẠN 3 — persistence lựa chọn biến thể mô hình (SharedPreferences)
  // ══════════════════════════════════════════════════════════════════════════════

  static const String _vieneuVariantPrefsKey = 'vieneu_tts_model_variant';

  /// Biến thể mô hình người dùng đã chọn (mặc định Q8_0).
  ///
  /// PSRC-183: lựa chọn lưu trong prefs có thể trỏ tới biến thể KHÔNG còn
  /// file (xoá file / cài đè / import chỉ một biến thể). Khi đó picker báo
  /// "Chưa import model" dù Q8_0 đã sẵn sàng. Đồng bộ lại với file thật
  /// trên đĩa và ghi đè prefs — một nguồn sự thật duy nhất.
  Future<VieneuModelVariant> getSelectedVieneuModelVariant() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_vieneuVariantPrefsKey);
    final saved = VieneuModelVariant.values.firstWhere(
      (v) => v.name == raw,
      orElse: () => VieneuModelVariant.q8_0,
    );
    final available = await VieneuTtsCore.getAvailableVariants();
    if (available.isEmpty || available.contains(saved)) return saved;
    final fallback = available.first;
    await prefs.setString(_vieneuVariantPrefsKey, fallback.name);
    return fallback;
  }

  /// Lưu biến thể mô hình người dùng chọn.
  Future<void> setSelectedVieneuModelVariant(VieneuModelVariant v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_vieneuVariantPrefsKey, v.name);
    _safeNotify();
  }

  static const String _vieneuVoicePrefsKey = 'vieneu_tts_voice_id';

  /// Giọng VieNeu người dùng đã chọn (kể cả giọng clone) — LƯU BỀN.
  ///
  /// PSRC-218: giọng clone nằm trên đĩa (`cloned_voices/<id>/`) nên nó sống
  /// qua lần mở app sau; nhưng *lựa chọn* giọng trước đây chỉ ở RAM nên app
  /// mở lại là quay về giọng mặc định của model — người dùng thấy như "mất
  /// giọng vừa tạo". Đọc prefs, trả null khi chưa từng chọn.
  Future<String?> getSelectedVieneuVoiceId() async {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getString(_vieneuVoicePrefsKey);
    if (value == null || value.trim().isEmpty) return null;
    return value;
  }

  /// Ghi nhớ giọng VieNeu đang dùng (gọi khi người dùng chọn trong picker hoặc
  /// ngay sau khi tạo giọng thành công).
  Future<void> setSelectedVieneuVoiceId(String voiceId) async {
    final trimmed = voiceId.trim();
    if (trimmed.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_vieneuVoicePrefsKey, trimmed);
  }

  /// Direct, uncached VieNeu preview. Never route through another engine:
  /// hearing a fallback here would falsely suggest the imported model works.
  Future<void> previewVieneuVoice(String voiceId) async {
    if (_rejectBlockedPlayback()) return;
    // Reserve the epoch before any await: Stop/closing settings must also
    // cancel previews still waiting for preferences or native model loading.
    final epoch = ++_playbackEpoch;
    _stopRequested = false;
    _paused = false;
    _pausedOfflineEngine = false;
    _offlineResumeFuture = null;
    _isSpeaking = false;
    _usingOfflineEngine = false;
    _isLoading = true;
    _error = null;
    _safeNotify();
    File? preview;
    try {
      await _silenceCurrentAudio();
      if (isStaleEpoch(epoch)) return;
      await settingsReady;
      if (isStaleEpoch(epoch)) return;
      final engine = VieneuTtsEngine.instance;
      final variant = await getSelectedVieneuModelVariant();
      final probe = await engine.probe(modelVariant: variant);
      if (isStaleEpoch(epoch)) return;
      if (!probe.ready) throw StateError(probe.message);
      final resolved = await engine.resolveVoiceId(voiceId);
      await engine.init(modelVariant: variant, voiceId: resolved);
      if (isStaleEpoch(epoch)) return;
      if (!engine.isInitialized) {
        throw StateError(engine.lastInitError ?? engine.blockingReason ??
            'VieNeu-TTS engine initialization failed');
      }
      final result = await engine.synthesize(
        text: 'Xin chào, đây là giọng đọc tiếng Việt của VieNeu.',
        language: 'vi-VN',
        voiceId: resolved,
        speed: 1.0,
        pitch: 1.0,
      );
      if (isStaleEpoch(epoch)) return;
      final audio = result.audioData;
      if (!result.isSuccess || audio == null || audio.isEmpty) {
        throw StateError(result.error ?? 'VieNeu-TTS returned no audio');
      }
      final dir = await getTemporaryDirectory();
      preview = File(p.join(dir.path, 'vieneu_preview_$epoch.wav'));
      await preview.writeAsBytes(audio, flush: true);
      if (isStaleEpoch(epoch)) return;
      _isLoading = false;
      _safeNotify();
      if (!await _playFile(
            preview.path,
            epoch,
            'VieNeu-TTS · $resolved',
            playbackSpeed: 1.0,
            spokenText: 'Xin chào, đây là giọng đọc tiếng Việt của VieNeu.',
          ) &&
          !isStaleEpoch(epoch)) {
        throw StateError(_error ?? 'VieNeu-TTS audio playback failed');
      }
    } finally {
      if (!isStaleEpoch(epoch)) {
        _isLoading = false;
        _isSpeaking = false;
        _safeNotify();
      }
      try {
        if (preview != null && await preview.exists()) await preview.delete();
      } catch (_) {}
    }
  }

  /// Thử phát bằng Offline TTS (giọng máy thiết bị qua flutter_tts)
  Future<bool> _trySpeakOffline(String text, String lang, int epoch, {String? voice, String? voiceLocale}) async {
    _error = null;
    _usingOfflineEngine = true;
    _lastUsedEngine = 'System TTS';
    _isSpeaking = true;
    _safeNotify();

    try {
      if (isStaleEpoch(epoch)) return false;
      TtsLipSyncCoordinator.instance.startTimerUtterance(
        text: text,
        language: lang,
        epoch: epoch,
        isEpochValid: () => !isStaleEpoch(epoch) && !_stopRequested,
        speed: _speed,
      );
      _offlineEngine.onWordBoundary = (_, startOffset, endOffset, word) {
        if (isStaleEpoch(epoch) || _stopRequested) return;
        TtsLipSyncCoordinator.instance.onRealtimeWordBoundary(
          epoch: epoch,
          startOffset: startOffset,
          endOffset: endOffset,
          word: word,
        );
      };
      await _offlineEngine.speakDirect(
        voiceId: voice,
        voiceLocale: voiceLocale,
        text: text,
        language: lang,
        speed: _speed,
        pitch: _pitch,
      );
      return true;
    } catch (e) {
      _lastUsedEngine = '';
      debugPrint('⚠️ OfflineTTS direct error: $e');
      return false;
    } finally {
      // A paused offline sentence may have been restarted by resume(); do not
      // let the interrupted native call clear the replacement's state.
      if (_offlineResumeFuture == null) {
        _usingOfflineEngine = false;
        _isSpeaking = false;
        TtsLipSyncCoordinator.instance.onStopped();
        _safeNotify();
      }
    }
  }

  /// Nhãn ngắn của giọng để hiện cạnh tên engine: `vi-VN-NamMinhNeural`
  /// → `NamMinh`. Người dùng nhìn là biết ngay giọng nào vừa đọc — trước
  /// đây chỉ thấy "Edge TTS" nên không cách nào tự kiểm chứng (audit 1.g).
  String _shortVoiceLabel(String voiceId) {
    final parts = voiceId.split('-');
    final last = parts.isEmpty ? voiceId : parts.last;
    return last.endsWith('Neural')
        ? last.substring(0, last.length - 'Neural'.length)
        : last;
  }

  /// Giọng Edge sẽ dùng cho [lang] — TTS-EDGE-VOICE-002 (audit 1.g).
  ///
  /// Trước đây chỉ hỏi [EdgeVoicePrefs.voiceForLang]; khi câu được NHẬN
  /// DIỆN sang một ngôn ngữ mà người dùng chưa cấu hình (rất hay gặp với
  /// tài liệu lẫn lộn Việt–Anh), hàm trả null ⇒ Edge rơi về giọng mặc định
  /// của ngôn ngữ đó (en-US → Aria, nữ) ⇒ "chọn giọng nam mà giọng nữ đọc".
  /// Bậc thang mới: giọng theo ngôn ngữ → giọng GHIM cho mọi ngôn ngữ chưa
  /// chọn giọng riêng (TTS-EDGE-VOICE-003, công tắc trong phần cài đặt
  /// Edge) → giọng chung đang chọn nếu đúng dạng id Edge → null (engine tự
  /// mặc định). Phần ghim nằm TRONG [EdgeVoicePrefs.voiceForLang] nên đường
  /// phát, đường nạp sẵn và nhãn giọng đều đi qua đúng một luật.
  Future<String?> _resolveEdgeVoice(String lang, {bool matchLanguage = false}) async {
    try {
      final perLanguage = await EdgeVoicePrefs.instance.voiceForLang(lang);
      if (perLanguage != null && perLanguage.trim().isNotEmpty &&
          (!matchLanguage || _voiceMatchesLanguage(perLanguage, lang))) {
        return perLanguage;
      }
    } catch (error) {
      // Voice preferences must not block offline speech or the default Edge
      // voice when SharedPreferences is unavailable on a desktop build.
      debugPrint('⚠️ Edge voice preferences unavailable: $error');
    }
    final shared = _selectedVoiceId;
    if (shared != null && EdgeTtsEngine.isEdgeVoiceId(shared) &&
        (!matchLanguage || _voiceMatchesLanguage(shared, lang))) return shared;
    return null;
  }

  @visibleForTesting
  static bool voiceMatchesLanguage(String voice, String language) =>
      _voiceMatchesLanguage(voice, language);

  static bool _voiceMatchesLanguage(String voice, String language) {
    final voicePrefix = voice.toLowerCase().split(RegExp('[-_]')).first;
    final languagePrefix = language.toLowerCase().split(RegExp('[-_]')).first;
    return voicePrefix == languagePrefix;
  }

  /// Resolve the actual voice once for synthesis and its cache identity.
  @visibleForTesting
  static String? resolveOnlineVoice({
    required String engineId,
    required String language,
    String? voiceOverride,
    String? selectedVoiceId,
    bool matchVoiceLanguage = false,
  }) {
    var candidate = voiceOverride ?? (matchVoiceLanguage ? null : selectedVoiceId);
    if (matchVoiceLanguage && engineId == 'edge_tts' && candidate != null &&
        !_voiceMatchesLanguage(candidate, language)) {
      candidate = null;
    }
    return engineId == 'edge_tts'
        ? EdgeTtsEngine.resolveVoice(voiceId: candidate, language: language)
        : candidate;
  }

  @visibleForTesting
  static double onlinePlaybackSpeed(String engineId, double speed) =>
      engineId == 'edge_tts' ? 1.0 : speed;

  /// Thử phát bằng Online Engine (Google, Zalo, FPT, Edge)
  ///
  /// [voiceOverride] — giọng ưu tiên cho engine này (TTS-EDGE-VOICE-001: Edge
  /// đọc giọng đã chọn theo ngôn ngữ từ [EdgeVoicePrefs]). `null` → dùng
  /// `_selectedVoiceId` chung (hành vi cũ cho Google/Zalo/FPT).
  ///
  /// PSRC-187: dòng dài được đọc theo từng đoạn ≤ [kOnlineTtsChunkChars]
  /// ([_speakPreparedChunks]) — mỗi đoạn có hạn chờ 15 s riêng, nên một dòng
  /// dài của tab Đọc không còn quá hạn rồi lặng lẽ rơi về engine khác.
  Future<bool> _trySpeakOnline(
    TtsEngine engine,
    String text,
    String lang, {
    String? voiceOverride,
    required int epoch,
    required void Function(String) continueFrom,
    bool matchVoiceLanguage = false,
  }) async {
    final voiceId = resolveOnlineVoice(
      engineId: engine.id,
      language: lang,
      voiceOverride: voiceOverride,
      selectedVoiceId: _selectedVoiceId,
      matchVoiceLanguage: matchVoiceLanguage,
    );
    // Edge synthesizes the requested speed into SSML; do not apply it twice.
    final playbackSpeed = onlinePlaybackSpeed(engine.id, _speed);
    final voiceLabel = voiceId == null || voiceId.trim().isEmpty
        ? null
        : _shortVoiceLabel(voiceId);
    // Hỏi trạng thái mạng tối đa MỘT lần cho cả dòng (chỉ khi cache hụt).
    bool? hasNetwork;

    try {
      return await _speakPreparedChunks(
        text: text,
        continueFrom: continueFrom,
        epoch: epoch,
        maxChars: kOnlineTtsChunkChars,
        playbackSpeed: playbackSpeed,
        prepare: (chunk) async {
          // Cache theo đúng danh tính giọng — bản ghi của giọng khác KHÔNG
          // được dùng lại (TTS-VOICE-CACHE-001).
          final cached = await _cache.get(
            text: chunk,
            language: lang,
            engineId: engine.id,
            voiceId: voiceId,
            speed: _speed,
            pitch: _pitch,
          );
          if (cached != null) {
            return _PreparedChunk.file(
              cached,
              voiceLabel == null
                  ? '💾 Cache · ${engine.name}'
                  : '💾 Cache · ${engine.name} · $voiceLabel',
              fromCache: true,
            );
          }

          hasNetwork ??= await _checkNetwork();
          if (hasNetwork != true) return null;

          final result = await engine
              .synthesize(
                text: chunk,
                language: lang,
                speed: _speed,
                pitch: _pitch,
                voiceId: voiceId,
              )
              .timeout(const Duration(seconds: 15));
          if (!result.isSuccess) return null;

          final audio = result.audioData;
          if (audio != null && audio.isNotEmpty) {
            final filePath = await _cache.put(
              text: chunk,
              language: lang,
              engineId: engine.id,
              audioData: audio,
              voiceId: voiceId,
              speed: _speed,
              pitch: _pitch,
            );
            return _PreparedChunk.file(
              filePath,
              voiceLabel == null
                  ? '🌐 ${result.engineName}'
                  : '🌐 ${result.engineName} · $voiceLabel',
            );
          }
          final url = result.audioUrl;
          if (url != null) {
            return _PreparedChunk.url(url, '🌐 ${result.engineName}');
          }
          return null;
        },
      );
    } catch (e) {
      debugPrint('❌ Online ${engine.name} error: $e');
      _isLoading = false;
      _safeNotify();
      return false;
    }
  }

  /// Prefetch: tải online ở nền để cache cho lần sau
  void _prefetchOnline(String text, String lang, {bool matchVoiceLanguage = false}) {
    if (_isPrefetching) return;
    // PSRC-187: dòng dài được phát (và cache) theo TỪNG ĐOẠN — bản ghi của
    // cả dòng không bao giờ khớp khoá cache nữa ⇒ đừng tải cho phí mạng.
    if (text.length > kOnlineTtsChunkChars) return;
    _isPrefetching = true;

    Future(() async {
      try {
        final hasNetwork = await _checkNetwork();
        if (!hasNetwork) return;

        final engines = await _getOnlineEngines(lang);

        for (final engine in engines) {
          try {
            // TTS-VOICE-CACHE-001: prefetch phải dùng ĐÚNG giọng mà lúc
            // phát sẽ dùng, nếu không sẽ nạp sẵn một bản ghi giọng mặc
            // định (nữ) rồi không bao giờ khớp key — vừa phí mạng vừa là
            // nguồn gốc của "chọn giọng nam mà giọng nữ đọc".
            final voiceOverride = engine.id == 'edge_tts'
                ? await _resolveEdgeVoice(lang, matchLanguage: matchVoiceLanguage)
                : null;
            final voiceId = resolveOnlineVoice(
              engineId: engine.id,
              language: lang,
              voiceOverride: voiceOverride,
              selectedVoiceId: _selectedVoiceId,
              matchVoiceLanguage: matchVoiceLanguage,
            );

            final existing = await _cache.get(
              text: text,
              language: lang,
              engineId: engine.id,
              voiceId: voiceId,
              speed: _speed,
              pitch: _pitch,
            );
            if (existing != null) return;

            final result = await engine
                .synthesize(
                  text: text,
                  language: lang,
                  speed: _speed,
                  pitch: _pitch,
                  voiceId: voiceId,
                )
                .timeout(const Duration(seconds: 20));

            if (result.isSuccess &&
                result.audioData != null &&
                result.audioData!.isNotEmpty) {
              await _cache.put(
                text: text,
                language: lang,
                engineId: engine.id,
                audioData: result.audioData!,
                voiceId: voiceId,
                speed: _speed,
                pitch: _pitch,
              );
              debugPrint('📥 Prefetch done: ${engine.name}');
              return;
            }
          } catch (_) {}
        }
      } finally {
        _isPrefetching = false;
      }
    });
  }

  // ═══════════════════════════════════════
  // ENGINE TRÊN MÁY: ĐOẠN DÙNG CHUNG + ĐỌC TRƯỚC (TTS-PREFETCH-001)
  // ═══════════════════════════════════════
  //
  // Tab Đọc chờ `speak(dòng)` xong mới gọi dòng kế ⇒ với VieNeu (RTF ~1,3–1,6
  // trên máy tầm trung) MỖI dòng đều phải chờ tổng hợp đoạn đầu. Trong lúc
  // một dòng đang PHÁT, engine lại ngồi không. Đọc trước dùng đúng khoảng
  // ngồi không đó để tạo sẵn các dòng sắp tới vào cache — giống YouTube nạp
  // trước khi xem.
  //
  // Ba bảo đảm:
  //   * Cùng danh tính với lúc phát (engine, giọng, biến thể, ngôn ngữ, chữ
  //     đã làm sạch, cắt đoạn) — khác một chút là cache không bao giờ trúng.
  //   * Không tạo HAI LẦN: đoạn đang được đọc trước mà lúc phát cần tới thì
  //     chờ chính lần tạo đó ([_localInFlight]).
  //   * Đọc thật luôn được ưu tiên: mọi lần tổng hợp trên máy đi qua
  //     [_localSynthGate]; đoạn đang phát chen lên trước đọc trước. Dừng
  //     (`stop()`) huỷ hàng đợi.

  final _localSynthGate = _PrioritySynthGate();
  final Map<String, Future<String?>> _localInFlight = <String, Future<String?>>{};
  List<TtsUpcomingUtterance> _upcoming = const <TtsUpcomingUtterance>[];
  TtsReader? _upcomingReader;
  bool _upcomingMatchVoice = false;
  int _upcomingGeneration = 0;
  bool _upcomingRunning = false;

  /// Một câu vừa vào `speak` và CHƯA có tiếng: đọc trước chưa được chạy,
  /// kẻo giành engine (một model, một worker) với câu người dùng đang chờ.
  bool _foregroundStarting = false;

  /// Câu hiện tại đã có tiếng (hoặc `speak` đã xong) ⇒ chạy hàng đọc trước.
  void _releaseUpcoming() {
    _foregroundStarting = false;
    if (_upcoming.isEmpty || _upcomingRunning || _disposed) return;
    unawaited(_drainUpcoming());
  }

  /// Âm thanh của MỘT đoạn từ engine trên máy (VieNeu, Piper).
  ///
  /// Thứ tự: cache → đoạn đang được tạo (chờ chính lần đó) → tổng hợp qua
  /// [_localSynthGate] rồi ghi cache. Khoá cache dùng
  /// [kLocalTtsCacheSpeed]/[kLocalTtsCachePitch] — engine trên máy luôn tạo
  /// ở 1,0×, tốc độ do player áp ⇒ đổi tốc độ không làm mất bản đã nghe.
  ///
  /// `null` khi engine không tạo được ([onFailure] nhận lỗi).
  Future<({String path, bool fromCache})?> _localChunkAudio({
    required String engineId,
    required String chunk,
    required String lang,
    required String voiceId,
    String? modelVariant,
    required bool foreground,
    required Future<TtsResult> Function() synthesize,
    void Function(String? error)? onFailure,
    Future<void> Function()? hookBetweenQueueAndSynth,
  }) async {
    Future<String?> cached() => _cache.get(
          text: chunk,
          language: lang,
          engineId: engineId,
          voiceId: voiceId,
          modelVariant: modelVariant,
          speed: kLocalTtsCacheSpeed,
          pitch: kLocalTtsCachePitch,
        );
    final hit = await cached();
    if (hit != null) return (path: hit, fromCache: true);

    final key = TtsCache.makeKey(
      chunk,
      lang,
      engineId,
      voiceId: voiceId,
      modelVariant: modelVariant,
      speed: kLocalTtsCacheSpeed,
      pitch: kLocalTtsCachePitch,
    );

    // RACE-NGHIỆM-THU (0→1): chụp bộ sinh giọng **trước khi tổng hợp bắt đầu**
    // và GIỮ LUÔN GIÁ TRỊ 0. `VoiceGeneration` khác `null`: `null` = không áp
    // dụng kiểm (không có giọng), còn `generation == 0` = đã chụp thật một giọng
    // chưa từng tạo lại — phải ghi thẳng 0, KHÔNG đọc lại bộ sinh lúc ghi (nếu
    // người dùng tạo lại giọng trong lúc tổng hợp, 0 sẽ bị đánh tráo thành 1).
    final capture = await _cache.captureVoiceGeneration(voiceId);
    // Chỉ là điểm chèn của TEST (mặc định null ⇒ không tốn gì trên đường thật).
    if (hookBetweenQueueAndSynth != null) await hookBetweenQueueAndSynth();

    // Khoá in-flight phải gồm cả BỘ SINH: một lượt đọc MỚI sau khi tạo lại giọng
    // không được chờ và nhận audio của lượt cũ đang chạy (bộ sinh khác).
    final flightKey = '$key#${capture?.generation ?? 'x'}';
    final pending = _localInFlight[flightKey];
    if (pending != null) {
      final path = await pending;
      if (path != null) return (path: path, fromCache: false);
      // Lần tạo kia hỏng: đọc thật thì tự thử; đọc trước thì thôi.
      if (!foreground) return null;
    }

    final completer = Completer<String?>();
    _localInFlight[flightKey] = completer.future;
    String? path;
    var fromCache = false;
    try {
      await _localSynthGate.acquire(foreground: foreground);
      try {
        // Trong lúc xếp hàng, một lượt khác có thể đã ghi xong đoạn này.
        path = await cached();
        fromCache = path != null;
        if (path == null) {
          final result = await synthesize();
          final audio = result.audioData;
          if (!result.isSuccess || audio == null || audio.isEmpty) {
            onFailure?.call(result.error);
          } else {
            path = await _cache.put(
              text: chunk,
              language: lang,
              engineId: engineId,
              audioData: audio,
              voiceId: voiceId,
              modelVariant: modelVariant,
              speed: kLocalTtsCacheSpeed,
              pitch: kLocalTtsCachePitch,
              capture: capture,
            );
          }
        }
      } finally {
        _localSynthGate.release();
      }
    } finally {
      completer.complete(path);
      if (identical(_localInFlight[flightKey], completer.future)) {
        _localInFlight.remove(flightKey);
      }
    }
    return path == null ? null : (path: path, fromCache: fromCache);
  }

  /// Cửa THỬ NGHIỆM cho đúng hàm production [_localChunkAudio].
  ///
  /// Vì sao cần: race nghiệm thu ("audio tổng hợp cũ bị gắn bộ sinh mới sau khi
  /// tạo lại giọng") chỉ tái hiện được khi chạy **đúng** đường thật — chụp bộ
  /// sinh → xếp hàng [PrioritySynthGate] → gọi engine → ghi cache. Một test tự
  /// dựng lại chuỗi đó sẽ không chứng minh được gì về mã production. Hàm này
  /// KHÔNG sao chép logic: nó gọi thẳng [_localChunkAudio].
  ///
  /// [betweenQueueAndSynth] — chèn vào đúng khoảng giữa "đã chụp bộ sinh / đã
  /// xếp hàng" và "engine bắt đầu chạy": mô phỏng người dùng bấm tạo lại giọng
  /// trong lúc lượt này đang chờ.
  @visibleForTesting
  Future<({String path, bool fromCache})?> debugLocalChunkAudio({
    required String engineId,
    required String chunk,
    required String lang,
    required String voiceId,
    String? modelVariant,
    bool foreground = true,
    Future<TtsResult> Function()? synthesize,
    Future<void> Function()? betweenQueueAndSynth,
  }) {
    return _localChunkAudio(
      engineId: engineId,
      chunk: chunk,
      lang: lang,
      voiceId: voiceId,
      modelVariant: modelVariant,
      foreground: foreground,
      onFailure: (_) {},
      hookBetweenQueueAndSynth: betweenQueueAndSynth,
      synthesize: synthesize ??
          () async =>
              TtsResult.failure(error: 'test', engine: 'test'),
    );
  }

  /// VieNeu sẵn sàng với ĐÚNG giọng + biến thể mà lần đọc này dùng — chung
  /// cho đọc trực tiếp và đọc trước (lệch giọng ⇒ lệch khoá cache).
  ///
  /// GIAI ĐOẠN 3 — biến thể người dùng đã chọn (mặc định Q8_0). PSRC-218 —
  /// giọng đã chọn (kể cả giọng vừa clone) phải sống qua lần mở app sau:
  /// `_selectedVoiceId` chỉ ở RAM, nên đọc thêm prefs.
  Future<({String voiceId, VieneuModelVariant variant})?> _readyVieneu(
      String? readerVoice) async {
    final vieneu = VieneuTtsEngine.instance;
    final variant = await getSelectedVieneuModelVariant();
    final persistedVoiceId = await getSelectedVieneuVoiceId();
    final voiceId =
        await vieneu.resolveVoiceId(readerVoice ?? persistedVoiceId);
    await vieneu.init(modelVariant: variant, voiceId: voiceId);
    if (!vieneu.isInitialized) return null;
    return (voiceId: voiceId, variant: variant);
  }

  /// PSRC-230 — giọng Piper cho [lang], GIẢI trước khi tổng hợp/cache: câu
  /// tiếng Anh trong tài liệu song ngữ phải dùng giọng tiếng Anh; không có
  /// giọng phù hợp thì `null` để chuỗi engine chạy tiếp.
  ///
  /// Bản cũ truyền `voiceId: null` khi `matchVoiceLanguage` và cache theo
  /// `null` ⇒ mọi ngôn ngữ dùng chung một bản ghi giọng người dùng chọn.
  Future<String?> _piperVoiceFor(
      String lang, String? readerVoice, bool matchVoiceLanguage) {
    final requestedVoiceId =
        readerVoice ?? (matchVoiceLanguage ? null : _selectedVoiceId);
    return PiperTtsEngine.instance
        .resolveVoiceName(lang, voiceId: requestedVoiceId);
  }

  /// Tạo TRƯỚC vào cache các câu sắp đọc ([items], theo thứ tự sẽ đọc).
  ///
  /// Chỉ cho engine trên máy (VieNeu, Piper) và chỉ khi đó là engine sẽ được
  /// dùng đầu tiên cho câu ấy; engine online/giọng máy thì bỏ qua. Gọi lại
  /// với danh sách mới ⇒ THAY danh sách cũ (đoạn đang tạo dở vẫn chạy nốt,
  /// không phí). `stop()` huỷ hàng đợi. Không bao giờ ném.
  void prefetchUpcoming(
    List<TtsUpcomingUtterance> items, {
    TtsReader? reader,
    bool matchVoiceLanguage = false,
  }) {
    _upcomingGeneration++;
    _upcoming = List<TtsUpcomingUtterance>.unmodifiable(items);
    _upcomingReader = reader;
    _upcomingMatchVoice = matchVoiceLanguage;
    // Đang chờ tiếng của câu hiện tại ⇒ [_releaseUpcoming] sẽ khởi động.
    if (_foregroundStarting) return;
    _releaseUpcoming();
  }

  void _cancelUpcoming() {
    _upcomingGeneration++;
    _upcoming = const <TtsUpcomingUtterance>[];
  }

  Future<void> _drainUpcoming() async {
    _upcomingRunning = true;
    try {
      await settingsReady;
      while (_upcoming.isNotEmpty && !_disposed && !playbackBlocked) {
        final generation = _upcomingGeneration;
        final item = _upcoming.first;
        _upcoming = _upcoming.sublist(1);
        try {
          await _warmUtterance(
            item,
            reader: _upcomingReader,
            matchVoiceLanguage: _upcomingMatchVoice,
            isCurrent: () =>
                generation == _upcomingGeneration && !playbackBlocked,
          );
        } catch (e) {
          debugPrint('⚠️ TTS đọc trước: $e');
        }
      }
    } finally {
      _upcomingRunning = false;
    }
  }

  /// Làm nóng cache cho MỘT câu bằng đúng engine/giọng mà `speak` sẽ dùng.
  Future<void> _warmUtterance(
    TtsUpcomingUtterance item, {
    TtsReader? reader,
    required bool matchVoiceLanguage,
    required bool Function() isCurrent,
  }) async {
    final spoken = speechTextFor(item.text);
    if (spoken.trim().isEmpty || !isCurrent()) return;
    // Chỉ câu đã biết ngôn ngữ: `auto` phải nhận diện lại ở lúc phát.
    if (item.language.trim().isEmpty ||
        item.language.toLowerCase() == 'auto') {
      return;
    }
    final lang = _normalizeRequestedLocale(item.language);
    final pref = preferenceFor(reader);
    final (_, candidates, _) = await _route(lang, pref, matchVoiceLanguage);
    for (final engineInfo in candidates) {
      if (!isCurrent()) return;
      if (!_engineSupportsLanguage(engineInfo.id, lang)) continue;
      final readerVoice = pref?.voiceFor(engineInfo.id, lang);
      switch (engineInfo.id) {
        case 'vieneu_tts':
          final ready = await _readyVieneu(readerVoice);
          if (ready == null) continue; // speak() cũng sẽ rơi sang engine kế
          final vieneu = VieneuTtsEngine.instance;
          for (final chunk
              in chunkTextForTts(spoken, vieneu.maxCharsPerRequest)) {
            if (!isCurrent()) return;
            await _localChunkAudio(
              engineId: vieneu.id,
              chunk: chunk,
              lang: lang,
              voiceId: ready.voiceId,
              modelVariant: ready.variant.name,
              foreground: false,
              synthesize: () => vieneu.synthesize(
                text: chunk,
                language: lang,
                speed: kLocalTtsCacheSpeed,
                pitch: kLocalTtsCachePitch,
                voiceId: ready.voiceId,
              ),
            );
          }
          return;
        case 'piper_tts':
          final piper = PiperTtsEngine.instance;
          if (!await piper.isAvailable()) continue;
          final voiceId =
              await _piperVoiceFor(lang, readerVoice, matchVoiceLanguage);
          if (voiceId == null) continue;
          for (final chunk in chunkTextForTts(spoken, kPiperTtsChunkChars)) {
            if (!isCurrent()) return;
            await _localChunkAudio(
              engineId: piper.id,
              chunk: chunk,
              lang: lang,
              voiceId: voiceId,
              foreground: false,
              synthesize: () => piper.synthesize(
                text: chunk,
                language: lang,
                speed: kLocalTtsCacheSpeed,
                pitch: kLocalTtsCachePitch,
                voiceId: voiceId,
              ),
            );
          }
          return;
        default:
          // Engine đầu tiên không phải engine trên máy (online / giọng máy):
          // không có gì để tạo trước.
          return;
      }
    }
  }

  /// WP4 (API-005) — resolve engine TTS qua API từ store chung WP0.
  ///
  /// Trả null (engine bị bỏ qua, chuỗi y hệt hôm nay) khi: chưa cấu hình
  /// provider nào có ttsModel / routing tts = offlineOnly / provider bị tắt.
  Future<OpenAiCompatTtsEngine?> _resolveApiTtsEngine() async {
    try {
      await AiProviderStore.instance.ensureLoaded();
      final provider =
          AiProviderStore.instance.resolveProvider(AiRouteCapability.tts);
      if (provider == null) return null;
      return OpenAiCompatTtsEngine(provider: provider);
    } catch (e) {
      debugPrint('⚠️ TTS API: lỗi đọc cấu hình provider: $e');
      return null;
    }
  }

  Future<List<TtsEngine>> _getOnlineEngines(String lang) async {
    final engines = <TtsEngine>[];
    final sorted = _engineOrder.where((e) => e.isEnabled && e.isOnline).toList()
      ..sort((a, b) => a.priority.compareTo(b.priority));

    for (final info in sorted) {
      switch (info.id) {
        case 'edge_tts':
          engines.add(EdgeTtsEngine());
          break;
        case 'google_tts':
          engines.add(GoogleTtsEngine());
          break;
        case 'zalo_tts':
          if (_zaloApiKey != null &&
              _zaloApiKey!.isNotEmpty &&
              lang.startsWith('vi')) {
            engines.add(ZaloTtsEngine(apiKey: _zaloApiKey));
          }
          break;
        case 'fpt_tts':
          if (_fptApiKey != null &&
              _fptApiKey!.isNotEmpty &&
              lang.startsWith('vi')) {
            engines.add(FptTtsEngine(apiKey: _fptApiKey));
          }
          break;
        case 'openai_compat_tts':
          final apiEngine = await _resolveApiTtsEngine();
          if (apiEngine != null) engines.add(apiEngine);
          break;
      }
    }

    return engines;
  }

  Future<String> _resolveLanguage(String text) async {
    if (_language != 'auto') {
      return _normalizeRequestedLocale(_language);
    }
    if (_autoDetectLanguage) {
      return (await AutoLanguageIdentifier.instance.detect(text)).ttsLocale;
    }
    return AppLanguageCatalog.english.ttsLocale;
  }

  // ═══════════════════════════════════════
  // PLAYBACK
  // ═══════════════════════════════════════

  /// Dừng hẳn: chặn MỌI callback phát tiếp bằng cách tăng thế hệ phát.
  Future<void> stop() async {
    _playbackEpoch++; // vô hiệu hoá mọi tác vụ đang bay (F3)
    _cancelUpcoming(); // TTS-PREFETCH-001: dừng thì thôi đọc trước
    TtsLipSyncCoordinator.instance.onStopped();
    _isSpeaking = false;
    _isLoading = false;
    _stopRequested = true;
    _paused = false;
    _pausedOfflineEngine = false;
    _offlineResumeFuture = null;
    _usingOfflineEngine = false; // Reset the active source when stopping
    await _silenceCurrentAudio();
    _safeNotify();
  }

  /// Tắt tiếng nguồn âm đang phát mà KHÔNG đổi thế hệ / cờ stop.
  ///
  /// Dùng khi chuyển câu trong cùng một phiên đọc.
  Future<void> _silenceCurrentAudio() async {
    TtsLipSyncCoordinator.instance.onStopped();
    try {
      await _audioPlayer.stop();
    } catch (_) {}
    try {
      await _offlineEngine.stop();
    } catch (_) {}
  }

  /// Tạm dừng — phải DỪNG ÂM ĐANG PHÁT, cả AudioPlayer lẫn giọng máy.
  ///
  /// Lỗi cũ: chỉ `_audioPlayer.pause()`. Khi câu đang được đọc bằng
  /// flutter_tts (engine offline của máy) thì âm vẫn chạy tới hết câu, và
  /// vòng `speakLines` lập tức chuyển sang câu kế → bấm Pause xong vẫn nghe.
  Future<void> pause() async {
    if (_paused) return;
    _pausedOfflineEngine =
        _usingOfflineEngine || _offlineResumeFuture != null;
    _paused = true;
    TtsLipSyncCoordinator.instance.onPaused();
    try {
      await _audioPlayer.pause();
    } catch (_) {}
    try {
      if (_pausedOfflineEngine) await _offlineEngine.pause();
    } catch (_) {}
    _isSpeaking = false;
    _safeNotify();
  }

  Future<void> resume() async {
    if (_rejectBlockedPlayback()) return;
    if (!_paused) return;
    _paused = false;
    _isSpeaking = true;
    TtsLipSyncCoordinator.instance.onResumed();
    if (_pausedOfflineEngine) {
      _usingOfflineEngine = true;
      final replay = _offlineEngine.restartPausedSpeech().catchError((error) {
        debugPrint('OfflineTTS resume error: $error');
      });
      _offlineResumeFuture = replay;
      unawaited(replay.whenComplete(() {
        if (!identical(_offlineResumeFuture, replay)) return;
        _offlineResumeFuture = null;
        _usingOfflineEngine = false;
        _isSpeaking = false;
        TtsLipSyncCoordinator.instance.onStopped();
        _safeNotify();
      }));
      _pausedOfflineEngine = false;
    } else {
      try {
        await _audioPlayer.play();
      } catch (_) {}
    }
    _safeNotify();
  }

  // ═══════════════════════════════════════
  // SPEAK MULTIPLE
  // ═══════════════════════════════════════

  /// Đọc lần lượt từng dòng.
  ///
  /// F3 — ba bảo đảm:
  ///   • Stop (tăng thế hệ) chặn luôn dòng kế, kể cả khi lệnh rơi vào giữa
  ///     lúc `speak()` đang dựng nguồn âm;
  ///   • Pause giữ vòng lặp ĐỨNG YÊN ở đúng dòng đang đọc (không auto-skip);
  ///   • `onLineChanged` bắn ĐÚNG MỘT LẦN cho mỗi dòng, và không bắn nữa sau
  ///     khi phiên đã bị thay thế.
  Future<void> speakLines(
    List<String> lines, {
    TtsReader? reader,
    String? language,
    Duration pauseBetween = const Duration(milliseconds: 500),
    void Function(int currentIndex)? onLineChanged,
  }) async {
    if (_rejectBlockedPlayback()) return;
    _stopRequested = false;
    _paused = false;
    _isSpeaking = true;
    final epoch = _playbackEpoch;
    _safeNotify();

    for (int i = 0; i < lines.length; i++) {
      if (_stopRequested || isStaleEpoch(epoch)) break;
      onLineChanged?.call(i);

      await speak(lines[i], language: language, reader: reader, matchVoiceLanguage: reader != null);
      if (_error != null || _stopRequested || isStaleEpoch(epoch)) break;

      // Đảm bảo trạng thái vẫn đang trong phiên đọc
      if (!_paused) _isSpeaking = true;

      await _awaitLineFinished(epoch);
      if (_stopRequested || isStaleEpoch(epoch)) break;

      if (i < lines.length - 1) {
        await Future.delayed(pauseBetween);
      }
    }

    if (!isStaleEpoch(epoch)) {
      _isSpeaking = false;
      _safeNotify();
    }
  }

  /// Chờ dòng hiện tại phát xong, nhưng bỏ chờ ngay khi bị stop, và ĐỨNG YÊN
  /// (không coi là xong) khi đang tạm dừng.
  ///
  /// Dùng polling thay cho `firstWhere` trên `playerStateStream`: lúc pause,
  /// stream chỉ báo `playing == false` với `processingState == ready`, nên
  /// điều kiện completed/idle không bao giờ đúng và vòng cũ kẹt tới khi hết
  /// timeout 60 s rồi mới… chạy tiếp sang dòng sau.
  Future<void> _awaitLineFinished(int epoch) async {
    const tick = Duration(milliseconds: 120);
    // Đang tạm dừng thì ĐỨNG YÊN, kể cả khi nguồn âm đã tắt vì chính lệnh
    // pause: nếu không, giọng máy (flutter_tts) vừa bị cắt sẽ bị hiểu là
    // "đọc xong" và vòng lặp nhảy sang dòng kế trong lúc người dùng đang
    // tạm dừng. Đây chính là kiểu tự lướt dòng đã báo.
    while (_paused || _offlineResumeFuture != null) {
      if (_stopRequested || isStaleEpoch(epoch)) return;
      if (_paused) {
        await Future.delayed(tick);
        continue;
      }
      final replay = _offlineResumeFuture;
      if (replay != null) {
        try {
          await replay;
        } catch (_) {}
      }
    }
    // Offline speech futures complete only after the current sentence (or its
    // restart-after-pause) finishes; don't wait on AudioPlayer for them.
    if (_usingOfflineEngine) return;
    // Trần an toàn cho một dòng (dòng dài nhất của PDF vẫn dưới mức này).
    final deadline = DateTime.now().add(const Duration(minutes: 5));
    while (DateTime.now().isBefore(deadline)) {
      if (_stopRequested || isStaleEpoch(epoch)) return;
      if (_paused) {
        await Future.delayed(tick);
        continue;
      }
      final player = _audioPlayerOrNull;
      if (player == null) return; // chưa từng phát ⇒ không có gì để chờ
      final state = player.processingState;
      if (state == ProcessingState.completed ||
          state == ProcessingState.idle) {
        return;
      }
      await Future.delayed(tick);
    }
  }

  Future<void> speakRepeat(
    String text, {
    int times = 3,
    Duration pauseBetween = const Duration(milliseconds: 800),
    void Function(int current, int total)? onRepeat,
  }) async {
    if (_rejectBlockedPlayback()) return;
    _isSpeaking = true;
    _safeNotify();

    final epoch = _playbackEpoch;
    for (int i = 0; i < times; i++) {
      if (!_isSpeaking || isStaleEpoch(epoch)) break;
      onRepeat?.call(i + 1, times);
      await speak(text);
      await _waitForCompletion();
      if (isStaleEpoch(epoch)) break;
      if (_isSpeaking && i < times - 1) {
        await Future.delayed(pauseBetween);
      }
    }
  }

  // (THƯ-43 vòng 2) Tên đích không còn đặt theo kiểu "kiểm tra rồi ghi"
  // (dễ trùng khi chạy đồng thời): `reserveUniqueAudioFile` giữ độc quyền
  // từng tên — xem `audio_file_convert.dart`.

  /// Tổng hợp văn bản thành FILE âm thanh (không phát) — cho tính năng
  /// "lưu bài đọc thành âm thanh" ở Web Reader: file thu được có thể mở lại
  /// trong tab Nghe để học với tốc độ chậm / A-B loop.
  /// Theo thứ tự phát đã cấu hình, chỉ dùng engine xuất được file.
  /// Trả về đường dẫn file đầy đủ (có extension), null nếu
  /// thất bại. Dùng giọng/tốc độ/cao độ đang cài đặt của user.
  ///
  /// [outputExtension] (THƯ-43, 'mp3' | 'wav'): người dùng CHỦ ĐỘNG chọn
  /// định dạng. Null/chuỗi lạ ⇒ định dạng gốc của engine (VieNeu/Piper →
  /// WAV, Edge → MP3). Khi đã chọn mà engine cho định dạng khác (hoặc byte
  /// không qua được probe), file được chuyển đổi thật qua
  /// `audio_file_convert.dart`; chuyển đổi thất bại/thiếu encoder thì thử
  /// engine kế và cuối cùng trả null — KHÔNG bao giờ trả file WAV khi người
  /// dùng chọn MP3 (hay ngược lại). Mọi đầu ra đều qua thư mục tạm riêng
  /// của lượt + đặt chỗ độc quyền + probe (giải mã thử khi có FFmpeg);
  /// MP3 gốc của Edge chép nguyên khi qua probe (không mã hoá lại vô ích).
  Future<String?> synthesizeToFile(
    String text, {
    required String pathWithoutExtension,
    TtsReader? reader,
    String? language,
    String? outputExtension,
  }) async {
    await settingsReady;
    final trimmed = speechTextFor(text).trim();
    if (trimmed.isEmpty) return null;
    final wantExt = outputExtension?.toLowerCase().replaceFirst('.', '');
    final wanted = (wantExt == 'mp3' || wantExt == 'wav') ? wantExt : null;
    final lang = language == 'auto'
        ? (await AutoLanguageIdentifier.instance.detect(trimmed)).ttsLocale
        : language == null
            ? await _resolveLanguage(trimmed)
            : _normalizeRequestedLocale(language);
    final pref = preferenceFor(reader);
    final (_, candidates, edgeVoice) = await _route(lang, pref, reader != null);
    // Only these backends currently export audio bytes in a known file format.
    for (final candidate in candidates) {
      if (!_engineSupportsLanguage(candidate.id, lang)) continue;
      try {
        final TtsEngine engine;
        final String extension;
        var voice = pref?.voiceFor(candidate.id, lang);
        switch (candidate.id) {
          case 'vieneu_tts':
            final vieneu = VieneuTtsEngine.instance;
            voice = await vieneu.resolveVoiceId(
                voice ?? await getSelectedVieneuVoiceId());
            await vieneu.init(
                modelVariant: await getSelectedVieneuModelVariant(),
                voiceId: voice);
            engine = vieneu;
            extension = 'wav';
          case 'piper_tts':
            engine = PiperTtsEngine.instance;
            extension = 'wav';
          case 'edge_tts':
            engine = EdgeTtsEngine();
            voice ??= edgeVoice;
            extension = 'mp3';
          default:
            continue;
        }
        final result = await engine.synthesize(
            text: trimmed,
            language: lang,
            speed: _speed,
            pitch: _pitch,
            voiceId: voice);
        final audio = result.audioData;
        if (!result.isSuccess || audio == null || audio.isEmpty) continue;
        // THƯ-43 vòng 2 (Hub nghiệm thu): file tạm nằm trong thư mục job
        // RIÊNG của lượt này (không tên cố định cạnh file người dùng), đích
        // được đặt chỗ độc quyền trước khi chép vào — không ghi đè, không
        // xoá nhầm file của lượt khác. Đầu ra phải qua probe mới được
        // phát hành: mức `decoded` (giải mã thử) là chuẩn; mức
        // `headerOnly` (máy thiếu decoder — THƯ-43 vòng 5: phải báo đúng
        // mức, không coi là đã decode) chỉ chấp nhận khi file có header
        // đúng dạng và được ghi log tường minh là chưa xác minh.
        final targetExt = wanted ?? extension;
        Directory? jobDir;
        File? reserved;
        try {
          jobDir = await Directory.systemTemp.createTemp('tts_export_');
          final srcPath = '${jobDir.path}/src.$extension';
          await File(srcPath).writeAsBytes(audio, flush: true);

          String? producedTemp;
          if (wanted == null || wanted == extension) {
            // Chép nguyên byte engine (MP3 của Edge không mã hoá lại vô ích)
            // — nhưng vẫn phải qua probe như mọi đầu ra khác. Dùng bản
            // detailed để phân biệt mức: decoded thì phát hành thẳng;
            // headerOnly (thiếu decoder) phát hành kèm log "chưa xác minh
            // giải mã" — không báo cáo như đã decode (THƯ-43 vòng 5).
            final level =
                await probeAudioFileDetailed(srcPath, extension);
            if (level == AudioProbeResult.decoded) {
              producedTemp = srcPath;
            } else if (level == AudioProbeResult.headerOnly) {
              debugPrint('⚠️ TtsService: file $extension chỉ mới kiểm '
                  'header (máy thiếu FFmpeg để giải mã thử) — phát hành '
                  'ở mức CHƯA xác minh giải mã.');
              producedTemp = srcPath;
            }
          }
          if (producedTemp == null) {
            final expectedMs = extension == 'wav'
                ? wavDurationMsFromHeader(
                    audio.length > 64 ? audio.sublist(0, 64) : audio,
                    audio.length,
                  )
                : null;
            final dstPath = '${jobDir.path}/out.$targetExt';
            producedTemp = targetExt == 'mp3'
                ? await convertAudioToMp3(
                    inputPath: srcPath,
                    outputPath: dstPath,
                    expectedDurationMs: expectedMs,
                  )
                : await convertAudioToWav(
                    inputPath: srcPath,
                    outputPath: dstPath,
                    expectedDurationMs: expectedMs,
                  );
          }
          if (producedTemp == null) continue;
          reserved = await reserveUniqueAudioFile(
              '$pathWithoutExtension.$targetExt');
          if (await publishAudioToReserved(
              reserved: reserved, tempPath: producedTemp)) {
            final published = reserved.path;
            reserved = null; // finally không được xoá file vừa phát hành
            return published;
          }
          reserved = null; // publish đã dọn placeholder khi hỏng
        } catch (e) {
          debugPrint('TTS export (${candidate.id}): $e');
        } finally {
          if (reserved != null) {
            try {
              await reserved.delete();
            } catch (_) {}
          }
          if (jobDir != null) {
            try {
              await jobDir.delete(recursive: true);
            } catch (_) {}
          }
        }
        continue;
      } catch (e) {
        debugPrint('TTS export (${candidate.id}): $e');
      }
    }
    return null;
  }

  // ═══════════════════════════════════════
  // VOICES / STATUS / CACHE
  // ═══════════════════════════════════════

  Future<List<TtsVoice>> readerVoiceCatalog(String engine) async {
    switch (engine) {
      case 'piper_tts':
        return PiperTtsEngine.instance.getAvailableVoices('');
      case 'edge_tts':
        return EdgeTtsEngine.mergedCatalogVoices;
      case 'vieneu_tts':
        return VieneuTtsEngine.instance.getAvailableVoices('vi-VN');
      case 'offline_tts':
        return _offlineEngine.getAvailableVoices('');
      default:
        return const [];
    }
  }

  Future<List<TtsVoice>> getAvailableVoices([String? lang]) async {
    final effectiveLang = lang ?? _language;
    final voices = <TtsVoice>[];
    for (final engine in await _getOnlineEngines(effectiveLang)) {
      try {
        voices.addAll(await engine.getAvailableVoices(effectiveLang));
      } catch (_) {}
    }
    try {
      voices.addAll(await _offlineEngine.getAvailableVoices(effectiveLang));
    } catch (_) {}
    try {
      voices.addAll(
        await PiperTtsEngine.instance.getAvailableVoices(effectiveLang),
      );
    } catch (_) {}
    try {
      voices.addAll(
        await VieneuTtsEngine.instance.getAvailableVoices(effectiveLang),
      );
    } catch (_) {}
    return voices;
  }

  /// VieNeu-TTS chỉ đọc tiếng Việt (không đọc Pali/mūla gốc) — lọc theo
  /// trường ngôn ngữ của từng đoạn Tipiṭaka trước khi đưa vào engine này.
  bool _engineSupportsLanguage(String engineId, String lang) {
    if (engineId == 'vieneu_tts') return lang.startsWith('vi');
    return true;
  }

  Future<Map<String, bool>> checkEngineStatus() async {
    final status = <String, bool>{};
    final lang = _language == 'auto' ? 'vi-VN' : _language;
    for (final engine in await _getOnlineEngines(lang)) {
      try {
        status[engine.name] =
            await engine.isAvailable().timeout(const Duration(seconds: 5));
      } catch (_) {
        status[engine.name] = false;
      }
    }
    status[_offlineEngine.name] = await _offlineEngine.isAvailable();
    try {
      status[PiperTtsEngine.instance.name] =
          await PiperTtsEngine.instance.isAvailable();
    } catch (_) {
      status[PiperTtsEngine.instance.name] = false;
    }
    try {
      status[VieneuTtsEngine.instance.name] =
          await VieneuTtsEngine.instance.isAvailable();
    } catch (_) {
      status[VieneuTtsEngine.instance.name] = false;
    }
    return status;
  }

  Future<List<String>> get activeEngines async {
    final lang = _language == 'auto' ? 'vi-VN' : _language;
    return [
      ...(await _getOnlineEngines(lang)).map((e) => e.name),
      _offlineEngine.name,
      if (await VieneuTtsEngine.instance.isAvailable())
        VieneuTtsEngine.instance.name,
    ];
  }

  Future<double> getCacheSizeMB() => _cache.getCacheSizeMB();
  Future<int> getCacheCount() => _cache.getCacheCount();
  Future<void> clearCache() => _cache.clear();

  // ═══════════════════════════════════════
  // HELPERS
  // ═══════════════════════════════════════

  Future<bool> _playFile(String filePath, int epoch, String label,
      {double? playbackSpeed, String? spokenText}) async {
    try {
      _usingOfflineEngine = false; // ★ Đang dùng AudioPlayer
      if (isStaleEpoch(epoch)) return false;
      _ensurePlayerStateWatched();
      final loadedDuration = await _audioPlayer.setFilePath(filePath);
      if (isStaleEpoch(epoch)) return false;
      final effectiveSpeed = playbackSpeed ?? _speed;
      await _audioPlayer.setSpeed(effectiveSpeed);
      if (isStaleEpoch(epoch)) return false;
      _lastUsedEngine = label;
      _error = null;
      _isSpeaking = true;
      _safeNotify();
      if (isStaleEpoch(epoch)) return false;
      if (spokenText != null && spokenText.trim().isNotEmpty) {
        unawaited(TtsLipSyncCoordinator.instance.startMediaUtterance(
          text: spokenText,
          language: _detectedLanguage,
          epoch: epoch,
          isEpochValid: () => !isStaleEpoch(epoch) && !_stopRequested,
          positionStream: _audioPlayer.positionStream,
          durationStream: _audioPlayer.durationStream,
          filePath: filePath,
          mediaDurationMs: loadedDuration?.inMilliseconds,
          speed: effectiveSpeed,
        ));
      }
      await _audioPlayer.play();
      // PSRC-187: KHÔNG clear _isSpeaking ở đây — audio đang phát bất đồng bộ.
      // Trạng thái sẽ được tắt khi AudioPlayer báo completed qua
      // playerStateStream listener, hoặc khi stop() được gọi. Clear ngay sau
      // play() khiến FlutterTtsServiceImpl poll thoát sớm và chồng phát.
      return !isStaleEpoch(epoch);
    } catch (e) {
      if (isStaleEpoch(epoch)) return false;
      TtsLipSyncCoordinator.instance.onStopped();
      _error = 'Lỗi phát: $e';
      _isSpeaking = false;
      _safeNotify();
      return false;
    }
  }

  Future<bool> _playUrl(String url, int epoch, String label,
      {String? spokenText}) async {
    try {
      _usingOfflineEngine = false; // ★ Đang dùng AudioPlayer
      if (isStaleEpoch(epoch)) return false;
      _ensurePlayerStateWatched();
      final loadedDuration = await _audioPlayer.setUrl(url);
      if (isStaleEpoch(epoch)) return false;
      await _audioPlayer.setSpeed(_speed);
      if (isStaleEpoch(epoch)) return false;
      _lastUsedEngine = label;
      _error = null;
      _isSpeaking = true;
      _safeNotify();
      if (isStaleEpoch(epoch)) return false;
      if (spokenText != null && spokenText.trim().isNotEmpty) {
        unawaited(TtsLipSyncCoordinator.instance.startMediaUtterance(
          text: spokenText,
          language: _detectedLanguage,
          epoch: epoch,
          isEpochValid: () => !isStaleEpoch(epoch) && !_stopRequested,
          positionStream: _audioPlayer.positionStream,
          durationStream: _audioPlayer.durationStream,
          mediaDurationMs: loadedDuration?.inMilliseconds,
          speed: _speed,
          audioId: url,
        ));
      }
      await _audioPlayer.play();
      // PSRC-187: tương tự _playFile — không clear _isSpeaking ngay.
      return !isStaleEpoch(epoch);
    } catch (e) {
      if (isStaleEpoch(epoch)) return false;
      TtsLipSyncCoordinator.instance.onStopped();
      _error = 'Lỗi stream: $e';
      _isSpeaking = false;
      _safeNotify();
      return false;
    }
  }

  Future<void> waitForCompletion() => _waitForCompletion();

  /// Chờ lượt phát HIỆN TẠI chạy hết trước khi lệnh `speak()` kế tiếp được
  /// phép bắt đầu. `speak()` trả về khi âm MỚI BẮT ĐẦU phát (`play()` bất
  /// đồng bộ — xem `_playFile`/`_playUrl`) nên nhiều lệnh `speak()` nối tiếp
  /// sẽ cắt nhau qua `_silenceCurrentAudio` — chính là kiểu "tự lướt câu" đã
  /// báo ở trình đọc Tipiṭaka. Tab Đọc đã đi barrier này qua `speakLines`;
  /// reader Tipiṭaka dùng wrapper công khai này. Offline đã await bên trong
  /// `speak()` (`_usingOfflineEngine`) ⇒ trả ngay; stop/pause cũng thoát ngay.
  Future<void> awaitLineFinished() => _awaitLineFinished(_playbackEpoch);

  /// TPI-LEARN-002 F9 (#21) — tiến trình lượt phát hiện tại (0..1) của
  /// AudioPlayer (online/piper/file) — reader Tipiṭaka map sang index cụm
  /// karaoke (`karaokeClusterForProgress`) để highlight nhảy đúng vị trí
  /// đang đọc. Engine flutter_tts offline KHÔNG có timeline ⇒ stream im
  /// lặng; kiểm [playbackHasTimeline] sau `speak()` trước khi tin event.
  ///
  /// F9.1 — POLL getter `.position`/`.duration` bằng Timer thay vì bám
  /// `positionStream`: subject của just_audio có `onCancel → recreate`,
  /// đua với lip-sync, và cancel generator `async*` trên stream đó phải
  /// chờ event kế tiếp — có thể KHÔNG thoát kịp, chặn reader sau khi âm
  /// đoạn vừa xong (dấu phát sáng nhưng không chuyển đoạn). Getter
  /// `.position` tính từ `playbackEvent` — đồng bộ, không đụng subject.
  /// Generator thoát trong ≤120 ms sau cancel (dừng ở tick kế).
  Stream<double> get playbackProgress async* {
    while (true) {
      final player = _audioPlayerOrNull;
      if (player == null) {
        await Future.delayed(const Duration(milliseconds: 120));
        continue;
      }
      final total = player.duration;
      if (total != null && total.inMilliseconds > 0) {
        final position = player.position;
        yield (position.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);
      }
      await Future.delayed(const Duration(milliseconds: 120));
    }
  }

  /// F9 (#21) — `true` nếu lượt phát vừa chạy (speak() đã trả về) đi qua
  /// AudioPlayer ⇒ có timeline để đồng bộ karaoke; `false` = engine
  /// flutter_tts (speak() chặn tới khi đọc xong, không có event giữa chừng).
  bool get playbackHasTimeline => !_usingOfflineEngine;

  Future<void> _waitForCompletion() async {
    if (_usingOfflineEngine) return; // ★ Offline đã await trực tiếp rồi
    try {
      await _audioPlayer.playerStateStream
          .firstWhere((s) =>
              s.processingState == ProcessingState.completed ||
              s.processingState == ProcessingState.idle)
          .timeout(const Duration(seconds: 60));
    } catch (_) {}
  }

  /// YT-TTS-READ-001 — `TtsPriority.auto`: chọn ưu tiên theo **loại mạng**.
  ///
  /// * WiFi / Ethernet / VPN / desktop ⇒ `onlineFirst` (giọng tự nhiên, không
  ///   tốn data di động) — vẫn rớt về offline khi online lỗi.
  /// * Mạng di động ⇒ `offlineFirst` (phát ngay, không đốt data) — vẫn thử
  ///   online ở cuối chuỗi nếu offline không phát được.
  /// * Không có mạng ⇒ `offlineOnly` (khỏi chờ timeout 15s cho mỗi câu).
  ///
  /// Không phải `auto` thì trả nguyên `_priority`. Kết quả được cache 5 giây
  /// để đọc liên tiếp nhiều dòng không phải hỏi hệ thống từng câu — nhưng đủ
  /// ngắn để bật/tắt WiFi giữa phiên vẫn được nhận ra.
  TtsPriority? _autoCache;
  DateTime? _autoCachedAt;

  Future<TtsPriority> _effectivePriority() async {
    if (_priority != TtsPriority.auto) return _priority;
    final now = DateTime.now();
    final cachedAt = _autoCachedAt;
    if (_autoCache != null &&
        cachedAt != null &&
        now.difference(cachedAt) < const Duration(seconds: 5)) {
      return _autoCache!;
    }

    TtsPriority resolved;
    try {
      final result = await Connectivity().checkConnectivity();
      final noNetwork = result.isEmpty ||
          (result.length == 1 && result.contains(ConnectivityResult.none));
      if (noNetwork) {
        resolved = TtsPriority.offlineOnly;
      } else if (result.contains(ConnectivityResult.mobile)) {
        // Mạng di động (kể cả khi song song WiFi — ưu tiên tiết kiệm data).
        resolved = TtsPriority.offlineFirst;
      } else {
        resolved = TtsPriority.onlineFirst;
      }
    } catch (_) {
      // Không đọc được loại mạng (một số bản desktop): chọn offline trước và
      // vẫn giữ online ở cuối chuỗi — an toàn hơn là treo chờ mạng.
      resolved = TtsPriority.offlineFirst;
    }
    _autoCache = resolved;
    _autoCachedAt = now;
    debugPrint('🔊 [in4up-tts] auto → ${resolved.name}');
    return resolved;
  }

  Future<bool> _checkNetwork() async {
    try {
      final result = await Connectivity().checkConnectivity();
      // Desktop and corporate networks may expose only a VPN/other adapter.
      // Connectivity reports link types, not Internet reachability; the actual
      // TTS request remains the final check and already falls back on failure.
      final hasOnlineAdapter = result.any((r) =>
          r == ConnectivityResult.wifi ||
          r == ConnectivityResult.mobile ||
          r == ConnectivityResult.ethernet ||
          r == ConnectivityResult.vpn ||
          r == ConnectivityResult.other);
      if (hasOnlineAdapter) return true;
      // Only skip the request when the plugin explicitly reports no network.
      // Empty/unknown desktop results are not reliable enough to block Edge;
      // the bounded synthesize timeout remains the definitive reachability test.
      return result.isEmpty || !result.contains(ConnectivityResult.none);
    } catch (_) {
      // Some desktop builds have no connectivity implementation. Try the
      // request rather than silently disabling online TTS.
      return true;
    }
  }

  // ═══════════════════════════════════════
  // DISPOSE
  // ═══════════════════════════════════════

  @override
  void dispose() {
    _disposed = true; // ★ FIX: Đánh dấu đã dispose trước khi cleanup
    voicesRevision.dispose();
    _audioPlayerOrNull?.dispose();
    _offlineEngine.dispose();
    VieneuTtsEngine.instance.dispose();
    super.dispose();
  }
}

/// Một đoạn văn bản đã có sẵn âm thanh — file trong cache hoặc URL stream —
/// chờ tới lượt phát (PSRC-187, xem `TtsService._speakPreparedChunks`).
class _PreparedChunk {
  const _PreparedChunk.file(
    String this.path,
    this.label, {
    this.fromCache = false,
    this.spokenText,
  }) : url = null;

  const _PreparedChunk.url(
    String this.url,
    this.label, {
    this.spokenText,
  })  : path = null,
        fromCache = false;

  _PreparedChunk withSpokenText(String text) => path != null
      ? _PreparedChunk.file(path!, label, fromCache: fromCache, spokenText: text)
      : _PreparedChunk.url(url!, label, spokenText: text);

  /// File âm thanh (cache) — `null` khi là URL.
  final String? path;

  /// URL stream — `null` khi là file.
  final String? url;

  /// Nhãn engine hiện cho người dùng (`lastUsedEngine`).
  final String label;

  /// File lấy từ cache (phát hỏng thì được xoá + tổng hợp lại một lần).
  final bool fromCache;

  /// Đoạn văn bản gắn với chunk để dựng timeline khẩu hình Sara (PLAN-062).
  final String? spokenText;
}
