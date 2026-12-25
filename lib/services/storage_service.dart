// lib/services/storage_service.dart
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../features/backup/services/local_backup_write_gate.dart';
import '../features/shadowing/models/shadowing_result.dart';
import '../models/audio_library_entry.dart';
import '../models/audio_playlist.dart';
import '../models/segment.dart';
import '../models/sound_chapter.dart';
import '../models/sound_loop_stat.dart';
import '../models/sound_mark.dart';
import '../models/shell_content_order.dart';
import '../models/read_content_source.dart';
import '../models/read_chrome_layout.dart';
import '../models/sound_transcript.dart';
import '../models/text_segment.dart';
import '../models/vad_settings.dart';

/// Source mặc định / gần nhất của workspace Nghe.
enum ListenContentSource {
  audioLibrary,
  youtube,
  videoLibrary;
}

/// Mode mặc định / gần nhất của workspace Hiểu.
enum UnderstandWorkspaceMode {
  sync,
  shadowing;
}

/// Service quản lý lưu trữ dữ liệu local với Hive
/// Singleton pattern - gọi StorageService() ở bất kỳ đâu
class StorageService {
  static final StorageService _instance = StorageService._internal();
  factory StorageService() => _instance;
  StorageService._internal();

  // Box names
  static const String _settingsBox = 'settings';
  static const String _audioSegmentsBox = 'audio_segments';
  static const String _textSegmentsBox = 'text_segments';
  static const String _savedPositionsBox = 'saved_positions';
  static const String _shadowingHistoryBox = 'shadowing_history';
  static const String _savedWordsBox = 'saved_words';
  static const String _dailyStatsBox = 'daily_stats';
  static const String _soundMarksBox = 'sound_marks';
  static const String _soundChaptersBox = 'sound_chapters';
  static const String _soundTranscriptsBox = 'sound_transcripts';
  static const String _soundLoopStatsBox = 'sound_loop_stats';
  static const String _audioLibraryBox = 'audio_library';
  static const String _audioPlaylistsBox = 'audio_playlists';
  // PLAN-042 (ADR-0022) — pháp thoại: catalog (metadata) và progress (tiến độ
  // nghe) TÁCH RIÊNG để quét lại Drive/thư mục không bao giờ xoá tiến độ.
  static const String _dharmaCatalogBox = 'dharma_catalog';
  static const String _dharmaProgressBox = 'dharma_progress';
  static const String _dharmaOverridesBox = 'dharma_overrides';

  bool _initialized = false;
  bool get isInitialized => _initialized;

  // ==================== INITIALIZATION ====================

  /// Khởi tạo Hive - gọi 1 lần trong main()
  Future<void> initialize() async {
    if (_initialized) return;

    try {
      await Hive.initFlutter();

      // Mở tất cả boxes
      await Future.wait([
        Hive.openBox(_settingsBox),
        Hive.openBox<String>(_audioSegmentsBox),
        Hive.openBox<String>(_textSegmentsBox),
        Hive.openBox<int>(_savedPositionsBox),
        Hive.openBox<String>(_shadowingHistoryBox),
        Hive.openBox<String>(_savedWordsBox),
        Hive.openBox(_dailyStatsBox),
        Hive.openBox<String>('web_reader_history'),
        Hive.openBox<String>('pdf_annotations'),
        Hive.openBox<String>(_soundMarksBox),
        Hive.openBox<String>(_soundChaptersBox),
        Hive.openBox<String>(_soundTranscriptsBox),
        Hive.openBox<String>(_soundLoopStatsBox),
        Hive.openBox<String>(_audioLibraryBox),
        Hive.openBox<String>(_audioPlaylistsBox),
        Hive.openBox<String>(_dharmaCatalogBox),
        Hive.openBox<String>(_dharmaProgressBox),
        Hive.openBox<String>(_dharmaOverridesBox),
      ]);

      _initialized = true;
      debugPrint('✅ StorageService initialized');
    } catch (e) {
      debugPrint('❌ StorageService init error: $e');
    }
  }

  // ==================== SETTINGS ====================

  Box get _settings => Hive.box(_settingsBox);

  /// Lưu setting
  Future<void> saveSetting(String key, dynamic value) async {
    await LocalBackupWriteGate.instance.put(_settings, key, value);
  }

  /// Đọc setting
  T? getSetting<T>(String key, {T? defaultValue}) {
    return _settings.get(key, defaultValue: defaultValue) as T?;
  }

  /// First-visit hint for the Memory Garden (missing key means unseen).
  bool getGardenOnboardingSeen() =>
      Hive.isBoxOpen(_settingsBox) &&
      (getSetting<bool>('garden_onboarding_seen_v1', defaultValue: false) ?? false);

  Future<void> markGardenOnboardingSeen() async {
    if (Hive.isBoxOpen(_settingsBox)) {
      await saveSetting('garden_onboarding_seen_v1', true);
    }
  }

  // --- Các setting cụ thể ---

  Future<void> saveLastMode(String modeName) async {
    await saveSetting('last_mode', modeName);
  }

  String getLastMode() {
    return getSetting<String>('last_mode', defaultValue: 'music') ?? 'music';
  }

  Future<void> saveFontSize(double size) async {
    await saveSetting('font_size', size);
  }

  double getFontSize() {
    return getSetting<double>('font_size', defaultValue: 18.0) ?? 18.0;
  }

  /// AUDIT v1.30.1 (mục 4) — giãn dòng của vùng đọc (Text Studio).
  ///
  /// Mặc định 1.6 = giá trị `height` đang hard-code trong `_ColoredWord`
  /// (colored_text_widget.dart) ⇒ người dùng chưa đụng slider thấy y nguyên
  /// bản cũ.
  Future<void> saveReaderLineHeight(double height) async {
    await saveSetting('reader_line_height', height);
  }

  double getReaderLineHeight() {
    return getSetting<double>('reader_line_height', defaultValue: 1.6) ??
        1.6;
  }

  // READ-FONT-001 (owner 2026-11-24) — font chữ vùng đọc.
  //
  // `sans` = font hệ thống (mặc định, hành vi cũ). `serif` = Noto Serif đã
  // đóng gói sẵn cho Tipiṭaka, nên KHÔNG thêm KB nào vào APK. `dyslexic`
  // chưa có: xem ghi chú ở `ReadFontFamily` — không giả vờ hỗ trợ thứ chưa
  // đóng gói được.
  static const String readFontFamilyKey = 'read_font_family_v1';

  Future<void> saveReadFontFamily(String value) async {
    await saveSetting(readFontFamilyKey, value);
  }

  String getReadFontFamily() {
    return getSetting<String>(readFontFamilyKey, defaultValue: 'serif') ??
        'serif';
  }

  /// Independent of Tipiṭaka's SharedPreferences key. Absence preserves the
  /// legacy appearance until a reader explicitly selects a background.
  static const String readBackgroundKey = 'read_background_v1';

  Future<void> saveReadBackground(String? value) async {
    await saveSetting(readBackgroundKey, value);
  }

  String? getReadBackground() {
    final value = getSetting<dynamic>(readBackgroundKey);
    return value is String ? value : null;
  }

  Future<void> saveTtsSpeed(double speed) async {
    await saveSetting('tts_speed', speed);
  }

  double getTtsSpeed() {
    return getSetting<double>('tts_speed', defaultValue: 1.0) ?? 1.0;
  }

  Future<void> saveColorMode(String mode) async {
    await saveSetting('color_mode', mode);
  }

  String getColorMode() {
    return getSetting<String>('color_mode', defaultValue: 'difficulty') ?? 'difficulty';
  }

  Future<void> saveIpaDisplayMode(String mode) async {
    await saveSetting('ipa_display_mode', mode);
  }

  String getIpaDisplayMode() {
    return getSetting<String>('ipa_display_mode', defaultValue: 'hidden') ??
        'hidden';
  }

  // ── READ-GRAM-001 P2 — nhãn cấu trúc câu ──────────────────────────────
  //
  // Key `sentence_structure_settings_v1` gói CẢ HAI thứ vào một JSON để lần
  // sau thêm lựa chọn không phải đẻ key mới. Mặc định: mode = `hidden`
  // (owner chốt 2026-09-24 §10.3: nhãn cấp dòng mặc định OFF).
  static const String sentenceStructureSettingsKey =
      'sentence_structure_settings_v1';

  Future<void> saveSentenceStructureMode(String mode) async {
    final hienTai = getSentenceStructureSettingsJson();
    final map = Map<String, dynamic>.from(hienTai)
      ..['mode'] = mode;
    await saveSetting(sentenceStructureSettingsKey, jsonEncode(map));
  }

  /// Toàn bộ cài đặt đã lưu (map rỗng nếu chưa có / hỏng).
  Map<String, dynamic> getSentenceStructureSettingsJson() {
    final raw = getSetting<String>(sentenceStructureSettingsKey);
    if (raw == null || raw.isEmpty) return <String, dynamic>{};
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
    } catch (_) {
      // Dữ liệu hỏng ⇒ coi như chưa có, KHÔNG ném lỗi: cài đặt hỏng không
      // được làm sập màn Đọc.
      return <String, dynamic>{};
    }
  }

  /// Chế độ nhãn cấu trúc câu đã lưu; mặc định `hidden`.
  String getSentenceStructureMode() {
    final map = getSentenceStructureSettingsJson();
    final v = map['mode'];
    return v is String && v.isNotEmpty ? v : 'hidden';
  }

  Future<void> saveIpaSaveSource(String source) async {
    await saveSetting('ipa_save_source', source);
  }

  String getIpaSaveSource() {
    return getSetting<String>('ipa_save_source', defaultValue: 'auto') ?? 'auto';
  }

  Future<void> saveIpaColorByType(bool value) async {
    await saveSetting('ipa_color_by_type', value);
  }

  bool getIpaColorByType() {
    return getSetting<bool>('ipa_color_by_type', defaultValue: false) ?? false;
  }

  Future<void> saveIpaFadeKnown(bool value) async {
    await saveSetting('ipa_fade_known', value);
  }

  bool getIpaFadeKnown() {
    return getSetting<bool>('ipa_fade_known', defaultValue: false) ?? false;
  }

  /// READ-IPA-006: panel màu IPA đang mở hay không.
  Future<void> saveIpaLegendVisible(bool value) async {
    await saveSetting('ipa_legend_visible', value);
  }

  bool getIpaLegendVisible() {
    return getSetting<bool>('ipa_legend_visible', defaultValue: false) ?? false;
  }

  /// READ-IPA-006: trạng thái bật/tắt từng loại màu IPA (default bật hết).
  /// Lưu dạng JSON string (an toàn với Hive typed-cast).
  Future<void> saveIpaColorVisibility(Map<String, dynamic> json) async {
    await saveSetting('ipa_color_visibility', jsonEncode(json));
  }

  String? getIpaColorVisibilityJson() {
    return getSetting<String>('ipa_color_visibility');
  }

  Future<void> saveShowTranslation(bool show) async {
    await saveSetting('show_translation', show);
  }

  bool getShowTranslation() {
    return getSetting<bool>('show_translation', defaultValue: true) ?? true;
  }

  Future<void> saveTranslationTargetLanguage(String code) async {
    await saveSetting('translation_target_language', code);
  }

  String getTranslationTargetLanguage() {
    return getSetting<String>(
          'translation_target_language',
          defaultValue: 'VI',
        ) ??
        'VI';
  }

  Future<void> saveLastPlaybackSpeed(double speed) async {
    await saveSetting('last_playback_speed', speed);
  }

  double getLastPlaybackSpeed() {
    return getSetting<double>('last_playback_speed', defaultValue: 1.0) ?? 1.0;
  }

  Future<void> saveGapDuration(double gap) async {
    await saveSetting('gap_duration', gap);
  }

  double getGapDuration() {
    return getSetting<double>('gap_duration', defaultValue: 0.0) ?? 0.0;
  }

  Future<void> saveLastAudioPath(String path) async {
    await saveSetting('last_audio_path', path);
  }

  String? getLastAudioPath() {
    return getSetting<String>('last_audio_path');
  }

  Future<void> saveLastTextPath(String path) async {
    await saveSetting('last_text_path', path);
  }

  String? getLastTextPath() {
    return getSetting<String>('last_text_path');
  }

  // ==================== WRITING DRAFTS ====================

  String _writingDraftKey(String id) => 'writing_draft_v1_$id';

  Future<void> saveWritingDraft(String id, String text) async {
    if (!_initialized) return;
    final normalized = text.trim();
    if (normalized.isEmpty) {
      await LocalBackupWriteGate.instance.delete(_settings, _writingDraftKey(id));
      return;
    }
    await LocalBackupWriteGate.instance.put(_settings, _writingDraftKey(id), text);
  }

  String? getWritingDraft(String id) {
    if (!_initialized) return null;
    return _settings.get(_writingDraftKey(id)) as String?;
  }

  Future<void> deleteWritingDraft(String id) async {
    if (!_initialized) return;
    await LocalBackupWriteGate.instance.delete(_settings, _writingDraftKey(id));
  }

  Future<void> saveShadowingRepeatCount(int count) async {
    await saveSetting('shadowing_repeat_count', count);
  }

  int getShadowingRepeatCount() {
    return getSetting<int>('shadowing_repeat_count', defaultValue: 3) ?? 3;
  }

  Future<void> saveShadowingPlaybackSpeed(double speed) async {
    await saveSetting('shadowing_playback_speed', speed);
  }

  double getShadowingPlaybackSpeed() {
    return getSetting<double>('shadowing_playback_speed', defaultValue: 1.0) ??
        1.0;
  }

  Future<void> saveShadowingPresetLabel(String? label) async {
    if (label == null || label.trim().isEmpty) {
      await LocalBackupWriteGate.instance.delete(_settings, 'shadowing_preset_label');
      return;
    }
    await saveSetting('shadowing_preset_label', label.trim());
  }

  String? getShadowingPresetLabel() {
    return getSetting<String>('shadowing_preset_label');
  }

  Future<void> saveShadowingCustomPresets(
      List<Map<String, dynamic>> presets) async {
    await saveSetting('shadowing_custom_presets', presets);
  }

  List<Map<String, dynamic>> getShadowingCustomPresets() {
    final raw = _settings.get('shadowing_custom_presets');
    if (raw is List) {
      return raw
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    return const [];
  }

  Future<void> saveShellCompactMode(bool value) async {
    await saveSetting('shell_compact_mode', value);
  }

  bool getShellCompactMode() {
    return getSetting<bool>('shell_compact_mode', defaultValue: false) ?? false;
  }

  // ── GLASS-TAB-003: mức đậm nền + công tắc gương ────────────────────────
  //
  // Lưu dạng TÊN enum (`standard`/`deep`/`soft`) chứ không lưu index: sau này
  // thêm mức mới vào giữa thì index xô lệch và người dùng đột nhiên đổi nền.

  Future<void> saveBackgroundDarkness(String levelName) async {
    await saveSetting('background_darkness', levelName);
  }

  String getBackgroundDarknessName() {
    return getSetting<String>('background_darkness',
            defaultValue: 'standard') ??
        'standard';
  }

  Future<void> saveShellAutoHideModeSwitch(bool value) async {
    await saveSetting('shell_auto_hide_mode_switch', value);
  }

  bool getShellAutoHideModeSwitch() {
    return getSetting<bool>('shell_auto_hide_mode_switch', defaultValue: false) ??
        false;
  }

  Future<void> saveShellLongPressModeSwitch(bool value) async {
    await saveSetting('shell_long_press_mode_switch', value);
  }

  bool getShellLongPressModeSwitch() {
    return getSetting<bool>('shell_long_press_mode_switch', defaultValue: false) ??
        false;
  }

  /// Feature flag hexagon_v1 — bật/tắt view mastery hexagram (P3, ADR-0020 §3).
  Future<void> saveHexagonV1Flag(bool value) async {
    await saveSetting('hexagon_v1', value);
  }

  bool getHexagonV1Flag() {
    return getSetting<bool>('hexagon_v1', defaultValue: false) ?? false;
  }

  Future<void> saveShellRememberLastSubMode(bool value) async {
    await saveSetting('shell_remember_last_sub_mode', value);
  }

  bool getShellRememberLastSubMode() {
    return getSetting<bool>('shell_remember_last_sub_mode', defaultValue: true) ??
        true;
  }

  // ── READ-UI-120: chrome tab Đọc theo NHÓM (audit v1.20.0) ───────────
  // Một JSON string là nguồn sự thật duy nhất; 3 key riêng theo nhóm là bản
  // chiếu để debug / migrate từng nhóm mà không phải giải mã cả blob. Mọi
  // lần ghi đều đi qua [saveReadChromeLayout] nên hai bên không thể lệch.
  static const String readChromeLayoutKey = 'read_chrome_layout_v1';

  static String readChromeGroupKey(String groupId) =>
      'read_chrome_group_${groupId}_v1';

  Future<void> saveReadChromeLayout(ReadChromeLayout layout) async {
    await saveSetting(readChromeLayoutKey, layout.encode());
    for (final group in ReadChromeGroupId.values) {
      await saveSetting(group.storageKey, group.stateOf(layout).name);
    }
  }

  ReadChromeLayout getReadChromeLayout() {
    if (!isInitialized) return ReadChromeLayout.defaults;
    var layout = ReadChromeLayout.decode(
      getSetting<Object?>(readChromeLayoutKey),
    );
    for (final group in ReadChromeGroupId.values) {
      final raw = getSetting<Object?>(group.storageKey);
      if (raw is! String || raw.isEmpty) continue;
      final state = readEnumFromName(
        ReadChromeGroupState.values,
        raw,
        group.stateOf(layout),
        nameOf: (v) => v.name,
      );
      layout = group.withState(layout, state);
    }
    return layout;
  }

  /// READ-UI-120 P0: migrate tốc độ TTS cũ (lưu trong `playback_recipe` của
  /// SharedPreferences) sang nguồn sự thật duy nhất `tts_speed` của Hive.
  /// Chỉ chạy 1 lần; người dùng đã chỉnh tốc độ ở màn Cài đặt thì giữ nguyên.
  Future<void> migrateLegacyPlaybackSpeed(double legacySpeed) async {
    if (!isInitialized) return;
    final migrated =
        getSetting<bool>('read_legacy_playback_speed_migrated_v1',
            defaultValue: false) ??
            false;
    if (migrated) return;
    final current = getSetting<double>('tts_speed', defaultValue: 1.0) ?? 1.0;
    if ((current - 1.0).abs() < 0.01 && (legacySpeed - 1.0).abs() >= 0.01) {
      await saveSetting('tts_speed', legacySpeed.clamp(0.25, 2.0).toDouble());
    }
    await saveSetting('read_legacy_playback_speed_migrated_v1', true);
  }

  /// Cờ "đã migrate sang Đọc-trước-Nghe" (chỉ chạy 1 lần / thiết bị).
  static const String _contentOrderReadFirstMigrationKey =
      'shell_content_order_read_first_v1';

  /// Persist the order of the two primary content workspaces.
  ///
  /// The same value is consumed by bottom navigation and by the Scaffold
  /// drawer mapping. Keeping it in one setting prevents an order change from
  /// crossing the Listen and Read libraries.
  Future<void> saveShellContentOrder(ShellContentOrder order) async {
    await saveSetting('shell_content_order_v1', order.storageValue);
    // Người dùng đã tự chọn ⇒ đánh dấu đã migrate để không bị ép lại.
    await saveSetting(_contentOrderReadFirstMigrationKey, true);
  }

  ShellContentOrder getShellContentOrder() {
    // MIGRATION 1 LẦN (owner 2026-10-25: "chuyển tab Đọc ra trước tab Nghe").
    //
    // Máy đã cài bản cũ ĐÃ LƯU 'listenRead' ⇒ chỉ đổi default trong
    // `shellContentOrderFromStorage` là KHÔNG đủ: thiết bị đó vẫn Nghe-trước.
    // Lần đầu chạy bản này, ép về `readListen` rồi ghi cờ; từ lần sau lựa chọn
    // của người dùng (đổi trong Cài đặt → Giao diện shell) được tôn trọng
    // tuyệt đối, không bị migrate đè nữa.
    final migrated = _settings.get(_contentOrderReadFirstMigrationKey);
    if (migrated != true) {
      // Ghi bền (fire-and-forget) để lần mở app sau không migrate lại.
      unawaited(saveShellContentOrder(ShellContentOrder.readListen));
      return ShellContentOrder.readListen;
    }
    final raw = _settings.get('shell_content_order_v1');
    return shellContentOrderFromStorage(raw);
  }

  static const String _readContentSourceKey = 'read_content_source_v1';
  static const String _defaultReadContentSourceKey =
      'default_read_content_source_v1';
  static const String _listenContentSourceKey = 'listen_content_source_v1';
  static const String _defaultListenContentSourceKey =
      'default_listen_content_source_v1';
  static const String _understandWorkspaceModeKey =
      'understand_workspace_mode_v1';
  static const String _defaultUnderstandWorkspaceModeKey =
      'default_understand_workspace_mode_v1';

  Future<void> saveReadContentSource(ReadContentSource source) async {
    await saveSetting(_readContentSourceKey, source.name);
  }

  ReadContentSource getReadContentSource({ReadContentSource? fallback}) {
    return _readContentSourceFromStorage(
      _settings.get(_readContentSourceKey),
      fallback ?? getDefaultReadContentSource(),
    );
  }

  Future<void> saveDefaultReadContentSource(ReadContentSource source) async {
    await saveSetting(_defaultReadContentSourceKey, source.name);
  }

  ReadContentSource getDefaultReadContentSource() {
    return _readContentSourceFromStorage(
      _settings.get(_defaultReadContentSourceKey),
      ReadContentSource.document,
    );
  }

  Future<void> saveListenContentSource(ListenContentSource source) async {
    await saveSetting(_listenContentSourceKey, source.name);
  }

  ListenContentSource getListenContentSource({ListenContentSource? fallback}) {
    return _listenContentSourceFromStorage(
      _settings.get(_listenContentSourceKey),
      fallback ?? getDefaultListenContentSource(),
    );
  }

  Future<void> saveDefaultListenContentSource(
    ListenContentSource source,
  ) async {
    await saveSetting(_defaultListenContentSourceKey, source.name);
  }

  ListenContentSource getDefaultListenContentSource() {
    return _listenContentSourceFromStorage(
      _settings.get(_defaultListenContentSourceKey),
      ListenContentSource.audioLibrary,
    );
  }

  Future<void> saveUnderstandWorkspaceMode(
    UnderstandWorkspaceMode mode,
  ) async {
    await saveSetting(_understandWorkspaceModeKey, mode.name);
  }

  UnderstandWorkspaceMode getUnderstandWorkspaceMode({
    UnderstandWorkspaceMode? fallback,
  }) {
    return _understandWorkspaceModeFromStorage(
      _settings.get(_understandWorkspaceModeKey),
      fallback ?? getDefaultUnderstandWorkspaceMode(),
    );
  }

  Future<void> saveDefaultUnderstandWorkspaceMode(
    UnderstandWorkspaceMode mode,
  ) async {
    await saveSetting(_defaultUnderstandWorkspaceModeKey, mode.name);
  }

  UnderstandWorkspaceMode getDefaultUnderstandWorkspaceMode() {
    return _understandWorkspaceModeFromStorage(
      _settings.get(_defaultUnderstandWorkspaceModeKey),
      UnderstandWorkspaceMode.sync,
    );
  }

  ReadContentSource _readContentSourceFromStorage(
    Object? raw,
    ReadContentSource fallback,
  ) {
    if (raw is! String) return fallback;
    for (final source in ReadContentSource.values) {
      if (source.name == raw) return source;
    }
    return fallback;
  }

  ListenContentSource _listenContentSourceFromStorage(
    Object? raw,
    ListenContentSource fallback,
  ) {
    if (raw is! String) return fallback;
    for (final source in ListenContentSource.values) {
      if (source.name == raw) return source;
    }
    return fallback;
  }

  UnderstandWorkspaceMode _understandWorkspaceModeFromStorage(
    Object? raw,
    UnderstandWorkspaceMode fallback,
  ) {
    if (raw is! String) return fallback;
    for (final mode in UnderstandWorkspaceMode.values) {
      if (mode.name == raw) return mode;
    }
    return fallback;
  }

  Future<void> saveShellListenSubMode(int index) async {
    await saveSetting('shell_listen_sub_mode', index);
  }

  int getShellListenSubMode() {
    return getSetting<int>('shell_listen_sub_mode', defaultValue: 0) ?? 0;
  }

  Future<void> saveShellReadSubMode(int index) async {
    await saveSetting('shell_read_sub_mode', index);
  }

  int getShellReadSubMode() {
    return getSetting<int>('shell_read_sub_mode', defaultValue: 0) ?? 0;
  }

  Future<void> saveShellLongPressHintSeen(bool value) async {
    await saveSetting('shell_long_press_hint_seen', value);
  }

  bool getShellLongPressHintSeen() {
    return getSetting<bool>('shell_long_press_hint_seen', defaultValue: false) ??
        false;
  }

  Future<void> saveShellModeChipHintSeen(bool value) async {
    await saveSetting('shell_mode_chip_hint_seen', value);
  }

  bool getShellModeChipHintSeen() {
    return getSetting<bool>('shell_mode_chip_hint_seen', defaultValue: false) ??
        false;
  }

  Future<void> recordQuickActionUsage(String id) async {
    final countKey = 'quick_action_count_$id';
    final lastKey = 'quick_action_last_$id';
    final current = (_settings.get(countKey, defaultValue: 0) as int?) ?? 0;
    await LocalBackupWriteGate.instance.put(_settings, countKey, current + 1);
    await LocalBackupWriteGate.instance.put(_settings, lastKey, DateTime.now().millisecondsSinceEpoch);
  }

  int getQuickActionUsageCount(String id) {
    return (_settings.get('quick_action_count_$id', defaultValue: 0) as int?) ?? 0;
  }

  int getQuickActionLastUsedMillis(String id) {
    return (_settings.get('quick_action_last_$id', defaultValue: 0) as int?) ?? 0;
  }

  // ==================== AUDIO SEGMENTS ====================

  Box<String> get _audioSegments => Hive.box<String>(_audioSegmentsBox);

  /// Lưu audio segment
  Future<void> saveAudioSegment(Segment segment) async {
    final json = jsonEncode(segment.toJson());
    await _audioSegments.put(segment.id, json);
  }

  /// Lưu nhiều audio segments
  Future<void> saveAllAudioSegments(List<Segment> segments) async {
    final entries = <String, String>{};
    for (final segment in segments) {
      entries[segment.id] = jsonEncode(segment.toJson());
    }
    await _audioSegments.putAll(entries);
  }

  /// Đọc tất cả audio segments
  List<Segment> getAllAudioSegments() {
    final segments = <Segment>[];
    for (final json in _audioSegments.values) {
      try {
        final map = jsonDecode(json) as Map<String, dynamic>;
        segments.add(Segment.fromJson(map));
      } catch (e) {
        debugPrint('Error parsing audio segment: $e');
      }
    }
    return segments;
  }

  /// Đọc audio segments theo audio path
  List<Segment> getAudioSegmentsForFile(String audioPath) {
    return getAllAudioSegments()
        .where((s) => s.audioPath == audioPath)
        .toList();
  }

  /// Xóa audio segment
  Future<void> deleteAudioSegment(String id) async {
    await _audioSegments.delete(id);
  }

  /// Xóa tất cả audio segments
  Future<void> clearAllAudioSegments() async {
    await _audioSegments.clear();
  }

  // ==================== SOUND MARKS (Điểm âm thanh) ====================

  Box<String> get _soundMarks => Hive.box<String>(_soundMarksBox);

  /// Lưu / cập nhật một điểm đánh dấu âm thanh
  Future<void> saveSoundMark(SoundMark mark) async {
    await _soundMarks.put(mark.id, jsonEncode(mark.toJson()));
  }

  /// Lưu nhiều điểm
  Future<void> saveAllSoundMarks(List<SoundMark> marks) async {
    final entries = <String, String>{};
    for (final mark in marks) {
      entries[mark.id] = jsonEncode(mark.toJson());
    }
    await _soundMarks.putAll(entries);
  }

  /// Đọc tất cả điểm
  List<SoundMark> getAllSoundMarks() {
    final marks = <SoundMark>[];
    for (final json in _soundMarks.values) {
      try {
        final map = jsonDecode(json) as Map<String, dynamic>;
        marks.add(SoundMark.fromJson(map));
      } catch (e) {
        debugPrint('Error parsing sound mark: $e');
      }
    }
    return marks;
  }

  /// Đọc điểm theo file audio
  List<SoundMark> getSoundMarksForFile(String audioPath) {
    return getAllSoundMarks()
        .where((m) => m.audioPath == audioPath)
        .toList();
  }

  /// Xóa một điểm
  Future<void> deleteSoundMark(String id) async {
    await _soundMarks.delete(id);
  }

  // ==================== SOUND CHAPTERS (Mục lục âm thanh) ====================

  Box<String> get _soundChapters => Hive.box<String>(_soundChaptersBox);

  /// Lưu / cập nhật một chương / mục
  Future<void> saveSoundChapter(SoundChapter chapter) async {
    await _soundChapters.put(chapter.id, jsonEncode(chapter.toJson()));
  }

  /// Đọc tất cả chương / mục
  List<SoundChapter> getAllSoundChapters() {
    final chapters = <SoundChapter>[];
    for (final json in _soundChapters.values) {
      try {
        final map = jsonDecode(json) as Map<String, dynamic>;
        chapters.add(SoundChapter.fromJson(map));
      } catch (e) {
        debugPrint('Error parsing sound chapter: $e');
      }
    }
    return chapters;
  }

  /// Đọc chương / mục theo file audio
  List<SoundChapter> getSoundChaptersForFile(String audioPath) {
    return getAllSoundChapters()
        .where((c) => c.audioPath == audioPath)
        .toList();
  }

  /// Xóa một chương / mục
  Future<void> deleteSoundChapter(String id) async {
    await _soundChapters.delete(id);
  }

  // ==================== SOUND TRANSCRIPTS (Bản ghi nội dung) ====================

  Box<String> get _soundTranscripts => Hive.box<String>(_soundTranscriptsBox);

  /// Lưu transcript theo audio path
  Future<void> saveSoundTranscript(SoundTranscript transcript) async {
    await _soundTranscripts.put(
      transcript.audioPath,
      jsonEncode(transcript.toJson()),
    );
  }

  /// Đọc transcript của một file
  SoundTranscript? getSoundTranscript(String audioPath) {
    final json = _soundTranscripts.get(audioPath);
    if (json == null) return null;
    try {
      return SoundTranscript.fromJson(
        jsonDecode(json) as Map<String, dynamic>,
      );
    } catch (e) {
      debugPrint('Error parsing sound transcript: $e');
      return null;
    }
  }

  /// Đọc toàn bộ transcript (cho tìm kiếm ở thư viện)
  Map<String, SoundTranscript> getAllSoundTranscripts() {
    final result = <String, SoundTranscript>{};
    for (final entry in _soundTranscripts.toMap().entries) {
      try {
        result[entry.key] = SoundTranscript.fromJson(
          jsonDecode(entry.value) as Map<String, dynamic>,
        );
      } catch (e) {
        debugPrint('Error parsing sound transcript: $e');
      }
    }
    return result;
  }

  // ==================== SOUND LOOP STATS (Thói quen lặp) ====================

  Box<String> get _soundLoopStats => Hive.box<String>(_soundLoopStatsBox);

  /// Lưu / cập nhật thống kê lặp
  Future<void> saveSoundLoopStat(SoundLoopStat stat) async {
    await _soundLoopStats.put(stat.id, jsonEncode(stat.toJson()));
  }

  /// Đọc tất cả thống kê lặp
  List<SoundLoopStat> getAllSoundLoopStats() {
    final stats = <SoundLoopStat>[];
    for (final json in _soundLoopStats.values) {
      try {
        stats.add(
          SoundLoopStat.fromJson(jsonDecode(json) as Map<String, dynamic>),
        );
      } catch (e) {
        debugPrint('Error parsing sound loop stat: $e');
      }
    }
    return stats;
  }

  // ==================== VAD SETTINGS (Cài đặt tách đoạn) ====================

  /// Lưu cài đặt tách đoạn VAD (dạng JSON trong settings box)
  Future<void> saveVadSettings(VadSettings settings) async {
    await saveSetting('soundlist_vad_settings', jsonEncode(settings.toJson()));
  }

  VadSettings getVadSettings() {
    final raw = getSetting<String>('soundlist_vad_settings');
    if (raw == null) return const VadSettings();
    try {
      return VadSettings.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    } catch (_) {
      return const VadSettings();
    }
  }

  // ==================== AUDIO LIBRARY (Thư viện âm thanh — P1) ====================

  Box<String> get _audioLibrary => Hive.box<String>(_audioLibraryBox);

  /// Lưu toàn bộ chỉ mục thư viện (thay thế).
  Future<void> saveAllAudioLibraryEntries(List<AudioLibraryEntry> entries) async {
    final map = <String, String>{};
    for (final e in entries) {
      map[e.libraryId] = _jsonEncodeEntry(e);
    }
    await _audioLibrary.putAll(map);
  }

  /// Lưu / cập nhật một entry.
  Future<void> saveAudioLibraryEntry(AudioLibraryEntry entry) async {
    await _audioLibrary.put(entry.libraryId, _jsonEncodeEntry(entry));
  }

  /// Đọc toàn bộ chỉ mục.
  List<AudioLibraryEntry> getAllAudioLibraryEntries() {
    final entries = <AudioLibraryEntry>[];
    for (final json in _audioLibrary.values) {
      try {
        entries.add(
          AudioLibraryEntry.fromJson(jsonDecode(json) as Map<String, dynamic>),
        );
      } catch (e) {
        debugPrint('Error parsing audio library entry: $e');
      }
    }
    return entries;
  }

  /// Xóa một entry.
  Future<void> deleteAudioLibraryEntry(String libraryId) async {
    await _audioLibrary.delete(libraryId);
  }

  String _jsonEncodeEntry(AudioLibraryEntry entry) => jsonEncode(entry.toJson());

  // ==================== AUDIO PLAYLISTS (Playlist thủ công) ====================

  Box<String> get _audioPlaylists => Hive.box<String>(_audioPlaylistsBox);

  /// Lưu / cập nhật một playlist.
  Future<void> saveAudioPlaylist(AudioPlaylist playlist) async {
    await _audioPlaylists.put(playlist.id, jsonEncode(playlist.toJson()));
  }

  /// Đọc toàn bộ playlist (sắp xếp theo updatedAt mới → cũ).
  List<AudioPlaylist> getAllAudioPlaylists() {
    final list = <AudioPlaylist>[];
    for (final json in _audioPlaylists.values) {
      try {
        list.add(
          AudioPlaylist.fromJson(jsonDecode(json) as Map<String, dynamic>),
        );
      } catch (e) {
        debugPrint('Error parsing audio playlist: $e');
      }
    }
    list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return list;
  }

  /// Xóa một playlist.
  Future<void> deleteAudioPlaylist(String id) async {
    await _audioPlaylists.delete(id);
  }

  // ==================== TEXT SEGMENTS ====================

  Box<String> get _textSegments => Hive.box<String>(_textSegmentsBox);

  /// Lưu text segment
  Future<void> saveTextSegment(TextSegment segment) async {
    final json = jsonEncode(segment.toJson());
    await _textSegments.put(segment.id, json);
  }

  /// Lưu nhiều text segments
  Future<void> saveAllTextSegments(List<TextSegment> segments) async {
    final entries = <String, String>{};
    for (final segment in segments) {
      entries[segment.id] = jsonEncode(segment.toJson());
    }
    await _textSegments.putAll(entries);
  }

  /// Đọc tất cả text segments
  List<TextSegment> getAllTextSegments() {
    final segments = <TextSegment>[];
    for (final json in _textSegments.values) {
      try {
        final map = jsonDecode(json) as Map<String, dynamic>;
        segments.add(TextSegment.fromJson(map));
      } catch (e) {
        debugPrint('Error parsing text segment: $e');
      }
    }
    return segments;
  }

  /// Xóa text segment
  Future<void> deleteTextSegment(String id) async {
    await _textSegments.delete(id);
  }

  /// Xóa tất cả text segments
  Future<void> clearAllTextSegments() async {
    await _textSegments.clear();
  }

  // ==================== SAVED POSITIONS ====================

  Box<int> get _positions => Hive.box<int>(_savedPositionsBox);

  /// Lưu vị trí phát của file audio (milliseconds)
  Future<void> savePosition(String audioPath, int positionMs) async {
    if (positionMs > 5000) {
      // Chỉ lưu nếu > 5 giây
      await _positions.put(audioPath, positionMs);
    }
  }

  /// Đọc vị trí đã lưu
  int? getSavedPosition(String audioPath) {
    return _positions.get(audioPath);
  }

  /// Xóa vị trí đã lưu
  Future<void> clearPosition(String audioPath) async {
    await _positions.delete(audioPath);
  }

  /// Xóa tất cả vị trí
  Future<void> clearAllPositions() async {
    await _positions.clear();
  }

  /// Lấy tất cả files đã phát (có saved position)
  Map<String, int> getAllSavedPositions() {
    final result = <String, int>{};
    for (final key in _positions.keys) {
      final keyStr = key.toString();
      final val = _positions.get(key);
      if (val != null) result[keyStr] = val;
    }
    return result;
  }

  // ==================== SHADOWING HISTORY ====================

  Box<String> get _shadowingHistory => Hive.box<String>(_shadowingHistoryBox);

  /// Lưu kết quả shadowing
  Future<void> saveShadowingResult(ShadowingResult result) async {
    final json = jsonEncode(result.toJson());
    await _shadowingHistory.put(result.id, json);
  }

  /// Đọc tất cả kết quả shadowing
  List<Map<String, dynamic>> getAllShadowingResults() {
    final results = <Map<String, dynamic>>[];
    for (final json in _shadowingHistory.values) {
      try {
        results.add(jsonDecode(json) as Map<String, dynamic>);
      } catch (e) {
        debugPrint('Error parsing shadowing result: $e');
      }
    }
    return results;
  }

  /// Đọc kết quả shadowing gần nhất
  Map<String, dynamic>? getLatestShadowingResult() {
    if (_shadowingHistory.isEmpty) return null;
    try {
      final lastJson = _shadowingHistory.values.last;
      return jsonDecode(lastJson) as Map<String, dynamic>;
    } catch (e) {
      return null;
    }
  }

  /// Xóa lịch sử shadowing
  Future<void> clearShadowingHistory() async {
    await _shadowingHistory.clear();
  }

  // ==================== SAVED WORDS ====================

  Box<String> get _words => Hive.box<String>(_savedWordsBox);

  /// Lưu từ vựng
  Future<void> saveWord(String word, Map<String, dynamic> data) async {
    await LocalBackupWriteGate.instance.put(_words, word.toLowerCase(), jsonEncode(data));
  }

  /// Đọc từ vựng
  Map<String, dynamic>? getWord(String word) {
    final json = _words.get(word.toLowerCase());
    if (json == null) return null;
    try {
      return jsonDecode(json) as Map<String, dynamic>;
    } catch (e) {
      return null;
    }
  }

  /// Đọc tất cả từ đã lưu
  List<Map<String, dynamic>> getAllSavedWords() {
    final words = <Map<String, dynamic>>[];
    for (final json in _words.values) {
      try {
        words.add(jsonDecode(json) as Map<String, dynamic>);
      } catch (e) {
        debugPrint('Error parsing saved word: $e');
      }
    }
    return words;
  }

  /// Xóa từ
  Future<void> deleteWord(String word) async {
    await LocalBackupWriteGate.instance.delete(_words, word.toLowerCase());
  }

  /// Kiểm tra từ đã lưu chưa
  bool isWordSaved(String word) {
    return _words.containsKey(word.toLowerCase());
  }

  // ==================== DAILY STATS ====================

  Box get _stats => Hive.box(_dailyStatsBox);

  String get _todayKey {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  /// Cập nhật thống kê ngày
  Future<void> incrementLoopCount() async {
    final key = '${_todayKey}_loops';
    final current = _stats.get(key, defaultValue: 0) as int;
    await _stats.put(key, current + 1);
  }

  /// Cập nhật thời gian nghe
  Future<void> addListeningTime(int seconds) async {
    final key = '${_todayKey}_listening_seconds';
    final current = _stats.get(key, defaultValue: 0) as int;
    await _stats.put(key, current + seconds);
  }

  /// Lấy thống kê ngày
  Map<String, dynamic> getDailyStats({String? date}) {
    final key = date ?? _todayKey;
    return {
      'date': key,
      'loops': _stats.get('${key}_loops', defaultValue: 0) as int,
      'listeningSeconds':
          _stats.get('${key}_listening_seconds', defaultValue: 0) as int,
    };
  }

  /// Lấy thống kê 7 ngày gần nhất
  List<Map<String, dynamic>> getWeeklyStats() {
    final stats = <Map<String, dynamic>>[];
    final now = DateTime.now();
    for (int i = 6; i >= 0; i--) {
      final date = now.subtract(Duration(days: i));
      final key =
          '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      stats.add(getDailyStats(date: key));
    }
    return stats;
  }

  // ==================== CLEANUP ====================

  /// Xóa tất cả dữ liệu
  Future<void> clearAll() async {
    await LocalBackupWriteGate.instance.clear(_settings);
    await _audioSegments.clear();
    await _textSegments.clear();
    await _positions.clear();
    await _shadowingHistory.clear();
    await LocalBackupWriteGate.instance.clear(_words);
    await _stats.clear();
    debugPrint('🗑️ All storage cleared');
  }

  /// Đóng Hive
  Future<void> close() async {
    await Hive.close();
    _initialized = false;
  }

  // ── READ-FOCUS-002 (IN4-30): vị trí phần TIÊU ĐỀ khi ở chế độ Focus ──
  //
  // 'hidden' = ẩn hẳn (hành vi cũ: Focus ẩn trọn thanh trên).
  // 'top'    = chỉ giữ phần tiêu đề ở TRÊN vùng đọc.
  // 'bottom' = chỉ giữ phần tiêu đề ở DƯỚI vùng đọc.
  static const String readFocusTitleHidden = 'hidden';
  static const String readFocusTitleTop = 'top';
  static const String readFocusTitleBottom = 'bottom';

  String getReadFocusTitlePosition() {
    final v = getSetting<String>('read_focus_title_position',
        defaultValue: readFocusTitleHidden);
    if (v == readFocusTitleTop || v == readFocusTitleBottom) return v!;
    return readFocusTitleHidden;
  }

  Future<void> saveReadFocusTitlePosition(String value) async {
    await saveSetting('read_focus_title_position', value);
  }

  // ── READ-ALIGN-001: căn lề văn bản tab Đọc (mặc định GIỮA) ─────────────
  static const String readTextAlignCenter = 'center';
  static const String readTextAlignLeft = 'left';

  /// Giá trị đã lưu; rỗng ⇒ '' để provider tự dùng mặc định (giữa).
  String getReadTextAlign() =>
      getSetting<String>('read_text_align', defaultValue: '') ?? '';

  Future<void> saveReadTextAlign(String value) async {
    await saveSetting('read_text_align', value);
  }

  /// Debug: in thông tin storage
  void debugInfo() {
    debugPrint('=== StorageService Debug ===');
    debugPrint('Settings: ${_settings.length} entries');
    debugPrint('Audio Segments: ${_audioSegments.length}');
    debugPrint('Text Segments: ${_textSegments.length}');
    debugPrint('Saved Positions: ${_positions.length}');
    debugPrint('Shadowing History: ${_shadowingHistory.length}');
    debugPrint('Saved Words: ${_words.length}');
    debugPrint('Today Stats: ${getDailyStats()}');
    debugPrint('===========================');
  }
}
