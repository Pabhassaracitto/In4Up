// lib/features/mascot/mascot_proactive_service.dart
//
// MASCOT-006 — Tầng nối luật quản gia chủ động vào provider THẬT (PLAN-053
// §6.1): chụp snapshot từ Text/Player/Vocabulary/Focus rồi chạy
// `mascot_proactive_rules.dart` (thuần, đã test với snapshot giả).
//
// SINGLETON (giống `AiServiceFacade`): widget chip tự lắng nghe qua
// AnimatedBuilder — KHÔNG lookup Provider (harness widget test pump MainShell
// không có provider — bài học run 45577189591). Provider ở main.dart chỉ là
// điểm attach — gắn sau khi các provider học tập đã đăng ký.

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../providers/focus_provider.dart';
import '../../providers/player_provider.dart';
import '../../providers/text_provider.dart';
import '../../providers/vocabulary_provider.dart';
import '../../services/storage_service.dart';
import 'mascot_proactive_rules.dart';

/// Chip gợi ý tự biến mất sau khoảng này (UI cùng dùng để vẽ).
const Duration kMascotProactiveChipVisibleFor = Duration(seconds: 15);

class MascotProactiveService extends ChangeNotifier {
  MascotProactiveService._();

  static final MascotProactiveService instance = MascotProactiveService._();

  TextProvider? _text;
  PlayerProvider? _player;
  VocabularyProvider? _vocab;
  FocusProvider? _focus;
  bool _attached = false;

  bool _enabled = true;
  DateTime? _lastChipAt;
  String? _summaryShownDate;

  MascotProactiveHint? _currentHint;

  /// Số phiên bản chip — UI dựa vào đây để restart timer tự ẩn.
  int get chipVersion => _chipVersion;
  int _chipVersion = 0;

  /// Gợi ý đang chờ hiện (null = không có / đang cooldown).
  MascotProactiveHint? get currentHint => _currentHint;

  /// «Tổng kết hôm nay» đang chờ (ưu tiên hơn chip gợi ý thường).
  bool get summaryPending => _summaryPending;
  bool _summaryPending = false;

  /// Bật/tắt gợi ý chủ động (Cài đặt — MASCOT-006).
  bool get enabled => _enabled;

  Future<void> setEnabled(bool value) async {
    if (_enabled == value) return;
    _enabled = value;
    await StorageService()
        .saveSetting('mascot_proactive_enabled_v1', value);
    if (!value) {
      _currentHint = null;
      _summaryPending = false;
      _chipVersion++;
    } else {
      _evaluate();
    }
    notifyListeners();
  }

  /// Gắn provider thật — gọi MỘT LẦN từ main.dart sau khi provider đăng ký.
  void attach({
    required TextProvider text,
    required PlayerProvider player,
    required VocabularyProvider vocab,
    required FocusProvider focus,
  }) {
    if (_attached) return;
    _attached = true;
    _text = text;
    _player = player;
    _vocab = vocab;
    _focus = focus;
    text.addListener(_onDataChanged);
    player.addListener(_onDataChanged);
    vocab.addListener(_onDataChanged);
    focus.addListener(_onDataChanged);
    _loadPrefs();
    _evaluate();
  }

  /// Gọi sau frame đầu (main_shell initState post-frame): kiểm tra «Tổng kết
  /// hôm nay» — chỉ một lần mỗi ngày.
  Future<void> onAppReady() async {
    if (!_attached) return;
    final now = DateTime.now();
    if (!shouldShowMascotDailySummary(
      snapshot: _buildSnapshot(),
      summaryShownForDate: _summaryShownDate,
      now: now,
    )) {
      return;
    }
    _summaryPending = true;
    _chipVersion++;
    notifyListeners();
  }

  void _loadPrefs() {
    try {
      _enabled = StorageService()
              .getSetting<bool>('mascot_proactive_enabled_v1',
                  defaultValue: true) ??
          true;
      final ms = StorageService()
          .getSetting<int>('mascot_proactive_last_chip_ms_v1');
      if (ms != null) {
        _lastChipAt = DateTime.fromMillisecondsSinceEpoch(ms);
      }
      _summaryShownDate =
          StorageService().getSetting<String>('mascot_summary_date_v1');
    } catch (e) {
      debugPrint('🔔 MASCOT-006: đọc prefs lỗi $e');
    }
  }

  MascotProactiveSnapshot _buildSnapshot() {
    final text = _text;
    final player = _player;
    final vocab = _vocab;
    final focus = _focus;
    String? reading;
    final doc = text?.currentDocument;
    if (doc != null && doc.title.trim().isNotEmpty) {
      reading = doc.title.trim();
    } else {
      final path = text?.currentTextPath?.trim();
      if (path != null && path.isNotEmpty) {
        reading = path.replaceAll('\\', '/').split('/').last.trim();
      }
    }
    return MascotProactiveSnapshot(
      readingTitle: (reading == null || reading.isEmpty) ? null : reading,
      listeningTitle: player?.currentSongTitle,
      dueWordCount: vocab?.dueCount ?? 0,
      streakDays: focus?.streak ?? 0,
      activeToday: focus?.activeToday ?? false,
      isPlaying: player?.isPlaying ?? false,
      isFocusMode: false, // chưa có phiên focus riêng — giữ chỗ chính sách
      enabled: _enabled,
    );
  }

  void _onDataChanged() => _evaluate();

  void _evaluate() {
    if (!_attached || !_enabled) return;
    final now = DateTime.now();
    if (_summaryPending) return; // chip tổng kết đang chờ — giữ ưu tiên

    final hint = evaluateMascotProactiveHint(_buildSnapshot());
    if (hint == null) {
      if (_currentHint != null) {
        _currentHint = null;
        _chipVersion++;
        notifyListeners();
      }
      return;
    }
    // Cùng loại gợi ý với chip đang hiện ⇒ không nhấp nháy lại.
    if (_currentHint != null && _currentHint!.kind == hint.kind) {
      return;
    }
    if (!canShowMascotProactiveChip(lastShownAt: _lastChipAt, now: now)) {
      return;
    }
    _currentHint = hint;
    _lastChipAt = now;
    _chipVersion++;
    unawaited(StorageService().saveSetting(
      'mascot_proactive_last_chip_ms_v1',
      now.millisecondsSinceEpoch,
    ));
    notifyListeners();
  }

  /// Người dùng đã xử lý chip tổng kết (chạm xem HOẶC bỏ qua) — không lặp
  /// lại trong ngày.
  Future<void> markSummaryHandled() async {
    if (!_summaryPending) return;
    _summaryPending = false;
    _summaryShownDate = mascotDayKey(DateTime.now());
    _chipVersion++;
    try {
      await StorageService()
          .saveSetting('mascot_summary_date_v1', _summaryShownDate!);
    } catch (e) {
      debugPrint('🔔 MASCOT-006: lưu ngày tổng kết lỗi $e');
    }
    notifyListeners();
  }

  /// Chip gợi ý thường bị người dùng bỏ qua — bump cooldown để không hiện
  /// lại ngay.
  Future<void> dismissCurrentHint() async {
    if (_currentHint == null) return;
    _currentHint = null;
    _lastChipAt = DateTime.now();
    _chipVersion++;
    try {
      await StorageService().saveSetting(
        'mascot_proactive_last_chip_ms_v1',
        _lastChipAt!.millisecondsSinceEpoch,
      );
    } catch (_) {}
    notifyListeners();
  }

  @override
  void dispose() {
    _text?.removeListener(_onDataChanged);
    _player?.removeListener(_onDataChanged);
    _vocab?.removeListener(_onDataChanged);
    _focus?.removeListener(_onDataChanged);
    super.dispose();
  }
}
