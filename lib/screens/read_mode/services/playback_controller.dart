// lib/screens/read_mode/services/playback_controller.dart
// Chỉ thay đổi type List<TextLine> → List<TextItem>

import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in4up/core/platform/safe_haptics.dart';

import '../../../core/language/app_ui_translations.dart';
import '../../../models/text_item.dart'; // ← THÊM
import '../models/playback_anchor.dart';
import '../models/playback_event.dart';
import '../models/playback_recipe.dart';
import '../models/playback_run_token.dart';
import '../models/playback_snapshot.dart';
import 'playback_engine.dart';
import 'tts_notification_service.dart';

class PlaybackController extends ChangeNotifier with WidgetsBindingObserver {
  final PlaybackEngine _engine;
  final SharedPreferences _prefs;
  final TtsNotificationService _notification;
  final String Function() _uiLocaleCode;

  static const askBeforeResumePreferenceKey =
      'read_resume_ask_before_playing';

  final ValueNotifier<int> activeLineNotifier = ValueNotifier(-1);
  final ValueNotifier<bool> isSourceNotifier = ValueNotifier(true);

  // READ-UI-120 P0: mặc định KHÔNG lệ thuộc bản dịch. Chế độ song ngữ là lựa
  // chọn của người dùng (hoặc preset), không phải điều kiện để bấm Play.
  // Máy đã lưu `playback_recipe` vẫn giữ nguyên lựa chọn cũ qua _loadRecipe.
  PlaybackRecipe _recipe = PlaybackRecipe.enOnly;
  PlaybackSnapshot? snapshot;
  String? _lastError;
  PlaybackRunToken? _activeToken;
  int _startRequestId = 0;
  Timer? _snapBackTimer;

  // ★ TextItem thay TextLine
  List<TextItem>? _currentLines;
  String? _currentFileId;
  String? _currentDocumentFingerprint;
  String _sourceLanguageCode = 'EN';
  String _targetLanguageCode = 'VI';
  bool _disposed = false;

  /// Tốc độ của phiên phát hiện tại (nguồn: `TextProvider.ttsSpeed`).
  double? _activeSpeed;
  bool _askBeforeResume = false;

  bool get isRunning => _activeToken != null;
  bool get askBeforeResume => _askBeforeResume;
  PlaybackRecipe get recipe => _recipe;
  String? get lastError => _lastError;

  PlaybackController(
    this._engine,
    this._prefs,
    this._notification,
    this._uiLocaleCode,
  ) {
    WidgetsBinding.instance.addObserver(this);
    _loadRecipe();
    _askBeforeResume =
        _prefs.getBool(askBeforeResumePreferenceKey) ?? false;
  }

  String _uiText(String sourceText) =>
      AppUITranslations.translate(sourceText, _uiLocaleCode());

  // ── Lifecycle ─────────────────────────────────────────────

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
        if (_currentFileId != null) _saveAnchor(_currentFileId!);
        break;
      case AppLifecycleState.detached:
        _forceStop();
        break;
      default:
        break;
    }
  }

  // ── Public API ────────────────────────────────────────────

  Future<void> start(
    List<TextItem> lines, {
    required String fileId,
    required String sourceLanguageCode,
    required String targetLanguageCode,
    PlaybackAnchor? anchor,
    String? documentFingerprint,
    // READ-UI-120 P0: tốc độ do `TextProvider.ttsSpeed` (key `tts_speed`)
    // sở hữu. Controller chỉ nhận giá trị này cho phiên phát, KHÔNG lưu riêng
    // nữa ⇒ đọc 1 dòng và đọc cả bài luôn dùng cùng một tốc độ.
    double? speed,
    // Cho phép phát nguồn thay cho `viOnly` khi bản dịch chưa có, mà không
    // ghi đè lựa chọn recipe bền vững của người dùng.
    PlaybackRecipe? recipeOverride,
  }) async {
    if (_disposed) return;

    _currentLines = lines;
    _currentFileId = fileId;
    _currentDocumentFingerprint =
        documentFingerprint ?? anchor?.documentFingerprint;
    _sourceLanguageCode = sourceLanguageCode;
    _targetLanguageCode = targetLanguageCode;
    _lastError = null;
    _activeSpeed = speed;
    final runRecipe = recipeOverride ?? _recipe;
    if (speed != null) {
      // Giữ `recipe.speed` làm bản phản chiếu trong phiên để engine,
      // pattern builder và LiveStatus không bị lệch số.
      _recipe = _recipe.copyWith(speed: speed);
    }

    final startRequestId = ++_startRequestId;
    _activeToken = null;
    _engine.stop();
    await Future.delayed(const Duration(milliseconds: 80));
    if (_disposed || startRequestId != _startRequestId) return;

    final token = PlaybackRunToken(DateTime.now().microsecondsSinceEpoch);
    _activeToken = token;

    unawaited(_notification.activate(
      title: _uiText('In4Up đang phát'),
      subtitle: _uiText(
        anchor != null
            ? 'Tiếp tục từ câu ${anchor.lineIndex + 1}'
            : 'Bắt đầu từ đầu',
      ),
    ));

    _safeNotify();

    await _engine.play(
      token: token,
      lines: lines,
      recipe: speed == null
          ? runRecipe
          : runRecipe.copyWith(speed: speed),
      sourceLanguageCode: _sourceLanguageCode,
      targetLanguageCode: _targetLanguageCode,
      resumeFrom: anchor,
      onEvent: (e) {
        if (_disposed) return;
        if (_activeToken?.id != token.id) return;
        _handleEvent(e);
      },
      onDone: () {
        if (_disposed) return;
        if (_activeToken?.id != token.id) return;
        _cleanupAfterRun();
      },
      onError: (err) {
        if (_disposed) return;
        if (_activeToken?.id != token.id) return;
        _lastError = err.message;
        debugPrint(
          '[PlaybackController] $_lastError${err.cause == null ? '' : ': ${err.cause}'}',
        );
        _cleanupAfterRun();
      },
    );
  }

  void stop({required String fileId}) {
    _saveAnchor(fileId);
    _forceStop();
  }

  Future<void> skip(int delta) async {
    if (_currentLines == null || snapshot == null) return;
    final target = (snapshot!.line + delta).clamp(0, _currentLines!.length - 1);

    final fileId = _currentFileId!;
    _saveAnchor(fileId);
    ++_startRequestId;
    _activeToken = null;
    _engine.stop();
    await Future.delayed(const Duration(milliseconds: 80));

    final anchor = PlaybackAnchor(
      fileId: fileId,
      lineIndex: target,
      lineRepeatIndex: 0,
      savedAt: DateTime.now(),
      documentFingerprint: _currentDocumentFingerprint,
    );
    await start(
      _currentLines!,
      fileId: fileId,
      sourceLanguageCode: _sourceLanguageCode,
      targetLanguageCode: _targetLanguageCode,
      anchor: anchor,
      documentFingerprint: _currentDocumentFingerprint,
      speed: _activeSpeed,
    );
  }

  /// READ-UI-120 P0: đồng bộ tốc độ từ nguồn sự thật duy nhất. Không còn
  /// `recipe.speed` do UI tự tăng giảm (hai key `tts_speed` /
  /// `playback_recipe` từng ghi đè nhau trong cùng phiên TTS).
  Future<void> syncSpeed(double speed) async {
    final clamped = speed.clamp(0.25, 2.0).toDouble();
    if ((clamped - _recipe.speed).abs() < 0.01) return;
    _activeSpeed = clamped;
    _recipe = _recipe.copyWith(speed: clamped);
    await _engine.updateSpeed(clamped);
    await _persistRecipe();
    _safeNotify();
  }

  /// Giữ lại cho các caller cũ (swipe/knob), nay đi qua [syncSpeed].
  Future<void> adjustSpeed(double delta) async {
    final newSpeed = (_recipe.speed + delta).clamp(0.5, 2.0).toDouble();
    if ((newSpeed - _recipe.speed).abs() < 0.01) return;
    await syncSpeed(newSpeed);
    SafeHaptics.lightImpact();
  }

  Future<void> updateRecipe(PlaybackRecipe r) async {
    _recipe = r;
    await _persistRecipe();
    _safeNotify();
  }

  Future<void> setAskBeforeResume(bool enabled) async {
    if (_askBeforeResume == enabled) return;
    _askBeforeResume = enabled;
    _safeNotify();
    await _prefs.setBool(askBeforeResumePreferenceKey, enabled);
  }

  void scheduleSnapBack(VoidCallback onSnap) {
    _snapBackTimer?.cancel();
    _snapBackTimer = Timer(const Duration(milliseconds: 2500), () {
      if (!_disposed) onSnap();
    });
  }

  void cancelSnapBack() => _snapBackTimer?.cancel();

  void clearError() {
    if (_lastError == null) return;
    _lastError = null;
    _safeNotify();
  }

  PlaybackAnchor? loadAnchor(String fileId) {
    final raw = _prefs.getString('anchor_$fileId');
    if (raw == null) return null;
    try {
      return PlaybackAnchor.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> clearAnchor(String fileId) => _prefs.remove('anchor_$fileId');

  // ── Private ───────────────────────────────────────────────

  void _handleEvent(PlaybackEvent event) {
    snapshot = event.snapshot;

    switch (event.type) {
      case PlaybackEventType.lineStart:
        SafeHaptics.lightImpact();
        activeLineNotifier.value = event.snapshot.line;
        isSourceNotifier.value = event.snapshot.isSource;
        unawaited(_notification.updateNotification(
          title: _uiText(
            'Câu ${event.snapshot.line + 1}/${event.snapshot.totalLines}',
          ),
          subtitle: _uiText(event.snapshot.statusText),
        ));
        break;

      case PlaybackEventType.languageSwitch:
        SafeHaptics.selectionClick();
        isSourceNotifier.value = event.snapshot.isSource;
        break;

      case PlaybackEventType.phase:
        isSourceNotifier.value = event.snapshot.isSource;
        break;
    }

    _safeNotify();
  }

  void _saveAnchor(String fileId) {
    if (snapshot == null) return;
    final anchor = PlaybackAnchor(
      fileId: fileId,
      lineIndex: snapshot!.line,
      lineRepeatIndex: snapshot!.lineRepeat,
      savedAt: DateTime.now(),
      documentFingerprint: _currentDocumentFingerprint,
    );
    _prefs.setString('anchor_$fileId', jsonEncode(anchor.toJson()));
  }

  void _forceStop() {
    ++_startRequestId;
    _activeToken = null;
    _engine.stop();
    _cleanupAfterRun();
  }

  void _cleanupAfterRun() {
    _activeToken = null;
    _snapBackTimer?.cancel();
    activeLineNotifier.value = -1;
    isSourceNotifier.value = true;
    unawaited(_notification.deactivate());
    _safeNotify();
  }

  Future<void> _persistRecipe() async {
    await _prefs.setString(
      'playback_recipe',
      jsonEncode(_recipe.toJson()),
    );
  }

  void _loadRecipe() {
    final raw = _prefs.getString('playback_recipe');
    if (raw == null) return;
    try {
      _recipe = PlaybackRecipe.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    } catch (_) {}
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _snapBackTimer?.cancel();
    _engine.stop();
    activeLineNotifier.dispose();
    isSourceNotifier.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
