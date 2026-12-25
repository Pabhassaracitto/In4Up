// lib/providers/player/player_loop_mixin.dart

import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../audio/audio_player_service.dart';
import '../../models/loop_advance.dart';
import '../../models/playback_state.dart';
import '../../models/repeat_mode.dart';
import '../../services/storage_service.dart';
import '../player_provider.dart'; // For ModeSettings

enum TrackRepeatResult { repeated, completed, cancelled }

mixin PlayerLoopMixin on ChangeNotifier {
  // Dependencies required from PlayerProvider
  AudioPlaybackPort get audioService;
  StorageService get storage;
  String? get currentSongPath;
  bool get wantsPlayback;
  ModeSettings get modeSettings;
  int get currentSegmentIndex;
  PlaybackState get state;

  int get totalLoopsToday;
  set totalLoopsToday(int value);

  void playNextSegment();
  Future<void> seek(Duration position);

  // State variables
  Duration? _loopStart;
  Duration? _loopEnd;
  Duration? _pendingLoopA;
  bool _isLooping = false;
  int _loopCount = 0;
  int _maxLoopCount = 0;

  /// LISTEN-REPEAT-001 — trạng thái lặp ba chiều, MỘT nguồn sự thật cho cả
  /// nút trên thanh điều khiển và engine. Sống riêng với A–B nên nó sống sót
  /// qua đổi bài / đổi hàng đợi / xoá vòng A–B; chỉ đổi khi người dùng
  /// chuyển trạng thái (hoặc phiên lặp hữu hạn kết thúc). KHÔNG lưu qua lần
  /// mở lại app — giống cài đặt số lần lặp cũ (setLoopCount không lưu).
  RepeatMode _repeatMode = RepeatMode.off;
  bool _hasHandledCompletion = false;
  int _repeatGeneration = 0;

  /// LISTEN-AB-CONTEXT-001 (THƯ-39) — chế độ nút "lặp tiếp" (Tự động / Theo
  /// câu / Theo khoảng) cho MỘT phiên nghe. Chỉ nằm trong bộ nhớ: không lưu
  /// qua khởi động lại (chưa có thỏa thuận lưu vĩnh viễn), sống sót qua đổi
  /// bài như [RepeatMode] vì đó là lựa chọn của phiên, không phải của bài.
  LoopAdvanceMode _loopAdvanceMode = LoopAdvanceMode.auto;

  double _gapDuration = 0.0;
  bool _isWaitingGap = false;
  Timer? _gapTimer;
  bool _loopTransitioning = false;

  // Getters
  Duration? get loopStart => _loopStart;
  Duration? get loopEnd => _loopEnd;
  Duration? get pendingLoopA => _pendingLoopA;
  bool get hasCompletedLoop => _loopStart != null && _loopEnd != null;
  bool get isLooping => _isLooping;
  int get loopCount => _loopCount;
  int get maxLoopCount => _maxLoopCount;

  /// Trạng thái lặp ba chiều (LISTEN-REPEAT-001) — đầu đọc duy nhất cho UI.
  RepeatMode get repeatMode => _repeatMode;

  /// Chế độ nút lặp tiếp (THƯ-39) — đầu đọc duy nhất cho UI.
  LoopAdvanceMode get loopAdvanceMode => _loopAdvanceMode;

  /// Bộ đếm cũ `repeatTrack` giờ là alias của [RepeatMode.one]: "lặp bài
  /// hiện tại khi hết bài". Giữ tên để caller cũ (điều phối hoàn thành) không
  /// phải đổi hợp đồng.
  bool get repeatTrack => _repeatMode == RepeatMode.one;
  double get gapDuration => _gapDuration;
  bool get isWaitingGap => _isWaitingGap;
  bool get hasLoop => _loopStart != null && _loopEnd != null;

  /// PSRC-179 — "khoảng lặng" CHỈ có MỘT nguồn sự thật là [gapDuration].
  ///
  /// Trước đây tồn tại thêm một biến `_silenceDuration` riêng: popup A–B ở tab
  /// Nghe ghi vào đó, còn sheet "Thêm" (`ABLoopControls` → `setGapDuration`)
  /// ghi vào `gapDuration` — mà chỉ `gapDuration` được engine dùng để chờ giữa
  /// hai vòng (`checkLoopPosition`). Nên bấm chips ở popup ngoài KHÔNG có tác
  /// dụng gì, và hai chỗ hiển thị hai giá trị khác nhau. Nay đọc/ghi chung một
  /// biến; getter/setter cũ giữ lại để caller cũ không phải sửa.
  Duration get silenceDuration =>
      Duration(milliseconds: (_gapDuration * 1000).round());

  Duration? get loopDuration {
    if (_loopStart == null || _loopEnd == null) return null;
    return _loopEnd! - _loopStart!;
  }

  double get loopProgress {
    if (_maxLoopCount <= 0) return 0.0;
    if (_loopCount.isNaN || _maxLoopCount.isNaN) return 0.0;
    return (_loopCount / _maxLoopCount).clamp(0.0, 1.0);
  }

  bool get hasHandledCompletion => _hasHandledCompletion;
  set hasHandledCompletion(bool value) {
    _hasHandledCompletion = value;
  }

  void restoreLoopSettings(double savedGapDuration) {
    _gapDuration = savedGapDuration;
  }

  void updateLoopSettings({required double defaultGap, required int defaultLoop}) {
    if (!_isLooping) {
      _gapDuration = defaultGap;
      _maxLoopCount = defaultLoop;
      notifyListeners();
    }
  }

  void setLoopPointA(Duration position) {
    _pendingLoopA = position;
    _loopStart = position;
    _loopEnd = null;
    notifyListeners();
  }

  void setLoopPointB(Duration position) {
    if (_pendingLoopA == null) {
      setLoopPointA(position);
      return;
    }
    final a = _pendingLoopA!;
    if (position <= a) {
      _loopStart = position;
      _loopEnd = a;
    } else {
      _loopStart = a;
      _loopEnd = position;
    }
    _pendingLoopA = null;
    _isLooping = true;
    notifyListeners();
  }

  void clearLoopPoints() {
    _pendingLoopA = null;
    // `_repeatTrack` cũ bị xoá ở đây; nay chế độ lặp [RepeatMode] sống riêng
    // với A–B nên xoá mốc A–B không tắt lặp bài (một nguồn sự thật).
    clearLoop();
  }

  /// Chuyển trạng thái lặp ba chiều bằng một chạm (LISTEN-REPEAT-001).
  ///
  /// Hợp đồng:
  /// * [RepeatMode.off] — huỷ callback lặp đang chờ (nếu có), hết bài đi
  ///   tiếp hàng đợi / dừng ở bài cuối như mặc định.
  /// * [RepeatMode.one] — bắt đầu phiên lặp VÔ HẠN: mọi số lần hữu hạn cũ
  ///   được dọn (trừ khi A–B đang sở hữu bộ đếm — xem [setLoopCount]).
  /// * [RepeatMode.all] — hết bài cuối quay về đầu hàng đợi.
  ///
  /// Trạng thái KHÔNG lưu qua mở lại app (giữ nguyên thực trạng: số lần lặp
  /// cũ cũng không lưu).
  void setRepeatMode(RepeatMode mode) {
    if (mode == _repeatMode) return;
    _applyRepeatMode(mode);
    notifyListeners();
  }

  /// Vòng một chạm: tắt → một bài → toàn danh sách → tắt.
  void cycleRepeatMode() => setRepeatMode(_repeatMode.next);

  void _applyRepeatMode(RepeatMode mode) {
    final previous = _repeatMode;
    _repeatMode = mode;
    if (!_isLooping &&
        previous != mode &&
        (previous == RepeatMode.one || mode == RepeatMode.off)) {
      // Đang có delay/khoảng lặng của lặp bài đang chờ (callback cũ của
      // RepeatMode.one) ⇒ huỷ khi chế độ đổi: one→all hay one→off đều không
      // được replay bài đã hết. `_repeatOrAdvance` nhận `cancelled` và xử lý
      // lại theo chế độ MỚI (đi tiếp / quay vòng / dừng). Không đụng khi A–B
      // đang chạy (_isLooping): gapTimer khi đó thuộc về A–B.
      cancelRepeatWait();
    }
    if (_loopStart == null) {
      // Không có A–B đang chạy ⇒ `_maxLoopCount` thuộc về lặp bài:
      // vào/ra "một bài" là bắt đầu/kết thúc một phiên (dọn bộ đếm cũ).
      // Khi A–B đang chạy thì `_maxLoopCount` là số lần lặp A–B — không đụng.
      if ((mode == RepeatMode.one) != (previous == RepeatMode.one)) {
        _maxLoopCount = 0;
        _loopCount = 0;
      }
    }
  }

  /// Chọn số lần lặp bài — setter cũ của menu "Thêm" (chips Tắt/1×/3×/5×/∞).
  ///
  /// Một nguồn sự thật: mọi giá trị != 0 đều nghĩa là lặp bài hiện tại
  /// ([RepeatMode.one]); 0 là tắt ([RepeatMode.off]). Số hữu hạn là lớp phủ
  /// đếm trong [handleRepeatTrack] — đạt giới hạn thì phiên kết thúc, về
  /// [RepeatMode.off] và chuyển bài (đúng hành vi cũ, test tích hợp giữ nguyên).
  /// Số âm (-1, "∞" cũ) và 0 là vô hạn/thoát theo quy ước `_maxLoopCount > 0`.
  void setLoopCount(int count) {
    // Áp chế độ TRƯỚC, ghi số lần SAU — _applyRepeatMode(one) dọn bộ đếm.
    final next = count == 0 ? RepeatMode.off : RepeatMode.one;
    _applyRepeatMode(next);
    _maxLoopCount = count;
    if (count == 0) cancelRepeatWait(); // lặp tắt ⇒ hủy callback đang chờ
    debugPrint('🔁 setLoopCount: max=$_maxLoopCount repeatMode=$_repeatMode '
        'loopStart=$_loopStart');
    notifyListeners();
  }

  void setLoopStart() {
    _loopStart = state.position;
    notifyListeners();
  }

  void setLoopEnd() {
    if (_loopStart == null) return;
    _loopEnd = state.position;

    if (_loopEnd! <= _loopStart!) {
      final temp = _loopStart;
      _loopStart = _loopEnd;
      _loopEnd = temp;
    }

    _isLooping = true;
    _loopCount = 0;

    if (_gapDuration == 0) {
      _gapDuration = modeSettings.defaultGapDuration;
    }
    if (_maxLoopCount == 0) {
      _maxLoopCount = modeSettings.defaultLoopCount;
    }

    notifyListeners();
  }

  /// Returns whether to repeat, advance the queue, or ignore a cancelled
  /// callback. A delayed gap must never restart a different song or undo pause.
  Future<TrackRepeatResult> handleRepeatTrack() async {
    final source = currentSongPath;
    final generation = _repeatGeneration;
    // `_repeatTrack` cũ đã lược khỏi đây: mọi đường tắt trạng thái lặp
    // (tắt lặp, đổi bài, dừng) đều đi qua cancelRepeatWait — tức là bump
    // `_repeatGeneration` — nên chỉ cần kiểm nguồn + generation + ý định phát.
    bool stillCurrent() => source != null &&
        source == currentSongPath &&
        generation == _repeatGeneration &&
        wantsPlayback;

    if (!stillCurrent()) return TrackRepeatResult.cancelled;

    totalLoopsToday++;
    storage.incrementLoopCount();

    if (_maxLoopCount > 0) {
      _loopCount++;
      if (_loopCount >= _maxLoopCount) {
        // Phiên lặp hữu hạn kết thúc: về lặp tắt rồi chuyển bài — đúng
        // hợp đồng cũ của chips 1×/3×/5× (không phải "lặp một bài" vô hạn).
        _repeatMode = RepeatMode.off;
        _loopCount = 0;
        _maxLoopCount = 0;
        notifyListeners();
        return TrackRepeatResult.completed;
      }
    }

    if (_gapDuration > 0 &&
        !_gapDuration.isNaN &&
        !_gapDuration.isInfinite) {
      _isWaitingGap = true;
      notifyListeners();
      await audioService.pause();
      if (!stillCurrent()) return TrackRepeatResult.cancelled;

      final gapMs = (_gapDuration * 1000).clamp(0.0, 30000.0).toInt();
      await Future.delayed(Duration(milliseconds: gapMs));
      if (!stillCurrent()) return TrackRepeatResult.cancelled;
      _isWaitingGap = false;
    }

    await audioService.seek(Duration.zero);
    if (!stillCurrent()) return TrackRepeatResult.cancelled;
    await Future.delayed(const Duration(milliseconds: 150));
    if (!stillCurrent()) return TrackRepeatResult.cancelled;
    await audioService.play();
    if (!stillCurrent()) return TrackRepeatResult.cancelled;

    _hasHandledCompletion = false;
    notifyListeners();
    return TrackRepeatResult.repeated;
  }

  void setLoop(
    Duration start,
    Duration end, {
    int repeatCount = 0,
    double? gapSeconds,
    bool startImmediately = true,
  }) {
    if (end <= start) {
      _loopStart = end;
      _loopEnd = start;
    } else {
      _loopStart = start;
      _loopEnd = end;
    }

    _maxLoopCount =
        repeatCount > 0 ? repeatCount : modeSettings.defaultLoopCount;
    _gapDuration = gapSeconds ?? modeSettings.defaultGapDuration;
    _isLooping = true;
    _loopCount = 0;

    if (startImmediately) seek(start);
    notifyListeners();
  }

  void setMaxLoopCount(int count) {
    _maxLoopCount = count;
    notifyListeners();
  }

  /// THƯ-39 — đặt chế độ nút lặp tiếp cho phiên nghe hiện tại. Chỉ đổi lựa
  /// chọn: không seek, không đổi vùng A–B, không lưu xuống đĩa.
  void setLoopAdvanceMode(LoopAdvanceMode mode) {
    if (mode == _loopAdvanceMode) return;
    _loopAdvanceMode = mode;
    notifyListeners();
  }

  Duration? get _knownDuration =>
      state.duration > Duration.zero ? state.duration : null;

  /// THƯ-39 — xem trước căn cứ lần bấm lặp tiếp tới mà không di chuyển vùng.
  /// UI dùng kết quả này cho nhãn nút + dòng trạng thái nên nhãn luôn khớp
  /// hành vi (cùng phép tính thuần [computeNextLoopRegion]).
  ///
  /// [lineStarts] phải là mốc của BÀI ĐANG PHÁT tại thời điểm xem/bấm —
  /// caller lấy từ UnderstandProvider hiện hành; đổi bài thì provider đã
  /// clear nên mốc bài cũ không lọt sang bài mới qua đường này.
  LoopAdvanceResult? previewNextLoopAdvance(
    List<Duration> lineStarts, {
    bool markersComplete = true,
  }) {
    final a = _loopStart;
    final b = _loopEnd;
    if (a == null || b == null) return null;
    return previewNextLoopRegion(
      a: a,
      b: b,
      lineStarts: lineStarts,
      duration: _knownDuration,
      mode: _loopAdvanceMode,
      markersComplete: markersComplete,
    );
  }

  /// THƯ-39 — đường PLAYER production của nút lặp tiếp: tính vùng kế tiếp
  /// từ mốc [lineStarts] của bài đang phát rồi áp qua [setLoop] khi di
  /// chuyển được; khi không (câu cuối / cuối file / thiếu mốc ở chế độ Theo
  /// câu / vùng chưa hợp lệ) giữ nguyên vùng và trả kết quả để UI báo rõ lý
  /// do theo `basis`.
  ///
  /// Nghiệm thu Hub (2026-12-24):
  ///  * Số lần lặp và khoảng lặng người dùng đã chọn được GIỮ NGUYÊN khi
  ///    nhảy vùng ([setLoop] mặc định sẽ ghi đè mất nếu không truyền lại);
  ///    bộ đếm vòng của ĐOẠN MỚI bắt đầu lại từ 0 — mỗi vùng lặp là một
  ///    phiên đếm riêng.
  ///  * Mọi callback khoảng lặng đang chờ/đang chạy bị vô hiệu hóa TRƯỚC
  ///    khi tính, kể cả khi kết quả không di chuyển: seek/play muộn của
  ///    callback cũ không bao giờ ghi đè vùng/vị trí mới hay tự phát lại
  ///    khi người dùng đang pause/đổi bài. Đang chờ gap mà bấm lặp tiếp
  ///    thì phát tiếp từ A của vùng mới (hành vi cũ qua `toggleLoopPause`,
  ///    nay đi qua generation mới nên an toàn).
  LoopAdvanceResult advanceLoopToNext(
    List<Duration> lineStarts, {
    bool markersComplete = true,
  }) {
    final a = _loopStart;
    final b = _loopEnd;
    if (a == null || b == null) {
      return LoopAdvanceResult(
        start: a ?? Duration.zero,
        end: b ?? Duration.zero,
        usedLyrics: false,
        reachedEnd: true,
        basis: LoopAdvanceBasis.invalidRegion,
        mode: _loopAdvanceMode,
        hasValidSentenceMarkers:
            sanitizeLoopLineStarts(lineStarts, duration: _knownDuration)
                .isNotEmpty,
      );
    }

    // Vô hiệu hóa callback khoảng lặng đang chờ/đang seek dở (kể cả từ
    // toggleLoopPause) trước khi tính: generation tăng ⇒ callback cũ tự
    // ngừng ở mốc kiểm tra tiếp theo và kéo lại đúng A hiện tại nếu seek
    // cũ hoàn tất muộn (xem _onGapEnded) — không play sai, không seek ngược.
    final wasGapActive = _isWaitingGap || _loopTransitioning;
    cancelGapTimer();

    final result = computeNextLoopRegion(
      a: a,
      b: b,
      lineStarts: lineStarts,
      duration: _knownDuration,
      mode: _loopAdvanceMode,
      markersComplete: markersComplete,
    );
    if (!result.reachedEnd) {
      // Giữ nguyên lựa chọn số lần/gap của người dùng. setLoop quy đổi
      // repeatCount <= 0 thành mặc định của mode nên khôi phục đúng giá
      // trị đã lưu (0 = vô hạn) ngay sau khi áp vùng mới; _loopCount do
      // setLoop reset về 0 = quy ước bộ đếm của đoạn mới.
      final savedMaxLoopCount = _maxLoopCount;
      final savedGapDuration = _gapDuration;
      setLoop(
        result.start,
        result.end,
        repeatCount: savedMaxLoopCount,
        gapSeconds: savedGapDuration,
        startImmediately: false,
      );
      _maxLoopCount = savedMaxLoopCount;
      _gapDuration = savedGapDuration;
      if (wasGapActive && wantsPlayback) {
        // Nghiệm thu Hub: seek tới A mới phải XONG trước khi play — play
        // ngay không await seek có thể phát tại vị trí cũ. Chuỗi seek→play
        // kiểm generation/bài/ý định phát tại lúc seek xong: pause hay đổi
        // bài trong lúc seek đang treo thì không tự phát lại.
        final generation = _repeatGeneration;
        final source = currentSongPath;
        unawaited(seek(result.start).then((_) {
          if (generation == _repeatGeneration &&
              source == currentSongPath &&
              wantsPlayback) {
            unawaited(audioService.play());
          }
        }));
      } else {
        unawaited(seek(result.start));
      }
    } else if (wasGapActive && wantsPlayback) {
      // Không di chuyển được: kết thúc khoảng lặng một cách an toàn dưới
      // generation MỚI (callback cũ đã bị vô hiệu ở trên) — seek về A hiện
      // tại rồi phát tiếp; pause/đổi bài sẽ bị stillCurrent chặn.
      unawaited(_onGapEnded(_repeatGeneration, currentSongPath));
    }
    return result;
  }

  void setGapDuration(double seconds) {
    _gapDuration = (seconds.isNaN ? 0.0 : seconds).clamp(0.0, 30.0);
    storage.saveGapDuration(_gapDuration);
    notifyListeners();
  }

  void setSilenceDuration(Duration duration) {
    // Đi qua `setGapDuration` (không set thẳng biến) để có đủ: clamp 0–30 s,
    // lưu StorageService và notifyListeners — giống hệt sheet "Thêm".
    final seconds = duration.inMilliseconds / 1000.0;
    if (silenceDuration.inMilliseconds == duration.inMilliseconds) return;
    setGapDuration(seconds);
  }

  void checkLoopPosition(Duration currentPosition, Duration previousPosition) {
    if (!_isLooping || _loopEnd == null || _loopStart == null ||
        _loopTransitioning) return;

    if (currentPosition >= _loopEnd!) {
      _loopCount++;
      totalLoopsToday++;
      storage.incrementLoopCount();

      if (_maxLoopCount > 0 && _loopCount >= _maxLoopCount) {
        _onLoopCompleted();
        return;
      }

      if (_gapDuration > 0) {
        _startGapWait();
      } else {
        final source = currentSongPath;
        final generation = _repeatGeneration;
        final start = _loopStart!;
        _loopTransitioning = true;
        unawaited(seek(start).whenComplete(() {
          if (generation == _repeatGeneration && source == currentSongPath) {
            _loopTransitioning = false;
          } else if (source != null &&
              source == currentSongPath &&
              _isLooping &&
              _loopStart != null &&
              _loopStart != start) {
            // Seek vòng cũ hoàn tất muộn sau khi advance đổi vùng: kéo lại
            // đúng A hiện tại thay vì lặng lẽ đứng ở A cũ (cùng quy ước với
            // _onGapEnded — nghiệm thu Hub điểm 2).
            unawaited(seek(_loopStart!));
          }
        }));
      }
    }
  }

  void _startGapWait() {
    _isWaitingGap = true;
    unawaited(audioService.pause());
    notifyListeners();

    _gapTimer?.cancel();
    final generation = _repeatGeneration;
    final source = currentSongPath;
    _gapTimer = Timer(
      Duration(milliseconds: (_gapDuration * 1000).round()),
      () => unawaited(_onGapEnded(generation, source)),
    );
  }

  Future<void> _onGapEnded(int generation, String? source) async {
    bool stillCurrent() => _isLooping && wantsPlayback && source != null &&
        source == currentSongPath && generation == _repeatGeneration;
    if (!stillCurrent() || _loopStart == null) return;
    final start = _loopStart!;
    _gapTimer = null;
    _isWaitingGap = false;
    _loopTransitioning = true;
    await seek(start);
    if (!stillCurrent()) {
      // Bị vô hiệu giữa chừng (advance / pause / đổi bài / xóa lặp): seek
      // cũ có thể vừa ghi đè vị trí mới hơn khi hoàn tất muộn. Nếu vẫn cùng
      // bài và A–B còn đó thì kéo lại đúng A hiện tại; tuyệt đối không tự
      // phát lại — chỉ đường phát hiện tại (generation mới) được quyết định.
      if (source != null &&
          source == currentSongPath &&
          _isLooping &&
          _loopStart != null &&
          _loopStart != start) {
        unawaited(seek(_loopStart!));
      }
      if (generation == _repeatGeneration) _loopTransitioning = false;
      return;
    }
    _loopTransitioning = false;
    await audioService.play();
    if (stillCurrent()) notifyListeners();
  }

  void _onLoopCompleted() {
    if (modeSettings.autoAdvanceSegments && currentSegmentIndex >= 0) {
      playNextSegment();
    } else {
      clearLoop();
    }
  }

  void clearLoop() {
    _gapTimer?.cancel();
    _gapTimer = null;
    cancelRepeatWait();
    _pendingLoopA = null;
    _loopStart = null;
    _loopEnd = null;
    _isLooping = false;
    _loopCount = 0;
    _maxLoopCount = 0;
    _isWaitingGap = false;
    // Chế độ lặp [RepeatMode] KHÔNG bị xoá ở đây: đổi bài / đổi hàng đợi /
    // kết thúc A–B đều đi qua clearLoop, mà lặp một bài/toàn danh sách là
    // trạng thái phiên của người dùng — sống sót qua các sự kiện đó.
    _hasHandledCompletion = false;
    notifyListeners();
  }

  void toggleLoopPause() {
    if (_isWaitingGap) {
      _gapTimer?.cancel();
      unawaited(_onGapEnded(_repeatGeneration, currentSongPath));
    }
  }

  void skipToNextLoop() {
    if (!_isLooping || _loopStart == null) return;
    _gapTimer?.cancel();
    _isWaitingGap = false;
    _loopCount++;
    if (_maxLoopCount > 0 && _loopCount >= _maxLoopCount) {
      _onLoopCompleted();
    } else {
      seek(_loopStart!);
    }
  }

  /// Invalidate the asynchronous whole-track repeat delay without clearing
  /// the user's repeat setting (for example, when they press Pause).
  void cancelRepeatWait() {
    _repeatGeneration++;
    _gapTimer?.cancel();
    _gapTimer = null;
    _loopTransitioning = false;
    _isWaitingGap = false;
  }

  void cancelGapTimer() {
    _gapTimer?.cancel();
    _gapTimer = null;
    cancelRepeatWait();
  }
}