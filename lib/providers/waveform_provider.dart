// lib/providers/waveform_provider.dart
// ★ CHỈ SỬA 1 CHỖ: method loadWaveform()

import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:just_waveform/just_waveform.dart' as jw;

import '../models/audio_marker.dart';
import '../models/waveform_source.dart';

/// Kết quả MỘT lần trích xuất: mẫu + nguồn THẬT hay ước lượng.
///
/// Tách khỏi IO để test thuần tiêm được (`WaveformProvider(extractor: ...)`)
/// mà không cần plugin `just_waveform`, không cần FFmpeg, không cần file.
typedef WaveformExtraction = ({List<double> samples, bool real});

/// Bộ trích xuất (mặc định: `just_waveform` qua isolate). Trả `real: false`
/// khi rơi vào sóng ước lượng — KHÔNG được giả vờ là dữ liệu thật.
typedef WaveformExtractor = Future<WaveformExtraction> Function(String path);

class WaveformProvider extends ChangeNotifier {
  /// THƯ-53: trần mẫu cứng — mỗi mẫu là 1 `double`; 4000 mẫu ≈ 32 KB và đủ
  /// mịn cho mọi bề rộng panel của app. Chặn trần để không phình RAM khi file
  /// dài hoặc khi retry liên tục.
  static const int maxSamples = 4000;

  WaveformProvider({@visibleForTesting WaveformExtractor? extractor})
      : _extract = extractor ?? _extractInIsolate;

  final WaveformExtractor _extract;

  /// Mặc định: giải mã ở ISOLATE riêng (không chặn UI). Test thuần tiêm
  /// [extractor] để không cần plugin/isolate.
  static Future<WaveformExtraction> _extractInIsolate(String path) =>
      Isolate.run(() => _extractWaveformSamples(path));

  List<double> _waveformData = [];
  bool _isLoading = false;
  String? _currentFilePath;
  Duration _audioDuration = Duration.zero;
  WaveformSource _source = WaveformSource.none;

  /// Số hiệu yêu cầu tải hiện tại — TĂNG mỗi lần `loadWaveform`/`reset`/dispose.
  ///
  /// HUB rà 2027-01-02 (lần 3): so **đường dẫn** thôi là không đủ. Trình tự
  /// `A₁ → B → A₂` (A₂ cùng path với A₁) làm A₁ về muộn trùng path ⇒ ghi đè
  /// dữ liệu của A₂ và trả `_isLoading` sai. Mỗi yêu cầu phải có số hiệu riêng
  /// và chỉ yêu cầu MỚI NHẤT được ghi vào state.
  int _requestGeneration = 0;
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _requestGeneration++; // vô hiệu hoá mọi yêu cầu đang treo
    super.dispose();
  }

  /// Yêu cầu có còn hiệu lực để ghi state không (đúng số hiệu, đúng path,
  /// chưa dispose, chưa `reset`).
  bool _isCurrentRequest(int generation, String path) =>
      !_disposed && generation == _requestGeneration && _currentFilePath == path;

  double _zoomLevel = 1.0;
  double _scrollOffset = 0.0;
  static const double minZoom = 1.0;
  static const double maxZoom = 100.0;

  Duration? _selectionStart;
  Duration? _selectionEnd;
  bool _isSelecting = false;

  final List<AudioMarker> _markers = [];
  AudioMarker? _selectedMarker;
  AudioMarker? _draggingMarker;

  // Getters
  List<double> get waveformData => _waveformData;
  bool get isLoading => _isLoading;

  /// Nguồn của sóng đang hiển thị (`none` / `real` / `placeholder`).
  ///
  /// UI dùng cờ này để **không giả vờ** sóng ước lượng là dữ liệu thật; mặc
  /// định cũ (`displayWaveform` vẫn trả sóng ước lượng) KHÔNG đổi.
  WaveformSource get source => _source;

  /// Có dữ liệu THẬT của bài đang phát hay không.
  bool get hasRealData => _source == WaveformSource.real;

  /// Đang hiển thị sóng ước lượng (sinh giả) — cần gắn nhãn/mờ ở UI.
  bool get isPlaceholder => _source == WaveformSource.placeholder;

  String? get currentFilePath => _currentFilePath;
  Duration get audioDuration => _audioDuration;
  double get zoomLevel => _zoomLevel;
  double get scrollOffset => _scrollOffset;
  Duration? get selectionStart => _selectionStart;
  Duration? get selectionEnd => _selectionEnd;
  bool get isSelecting => _isSelecting;
  bool get hasSelection => _selectionStart != null && _selectionEnd != null;
  List<AudioMarker> get markers => List.unmodifiable(_markers);
  AudioMarker? get selectedMarker => _selectedMarker;
  AudioMarker? get draggingMarker => _draggingMarker;

  List<double> get displayWaveform =>
      _waveformData.isNotEmpty ? _waveformData : _placeholderWaveform;

  static final List<double> _placeholderWaveform =
      _generateFakeWaveformStatic(500);

  // ==================== WAVEFORM LOADING ====================

  /// ★ FIX: Load waveform từ file audio — sửa guard condition
  Future<void> loadWaveform(String filePath, Duration duration) async {
    if (_disposed) return;
    final normalizedPath = filePath.replaceAll("\\", "/");

    // ★ FIX: Guard chặt hơn — chỉ skip khi CÓ data VÀ duration khớp VÀ path khớp
    final alreadyLoaded = _currentFilePath == normalizedPath &&
        _waveformData.isNotEmpty &&
        _audioDuration == duration &&
        duration > Duration.zero; // ★ THÊM: duration phải > 0 mới coi là loaded

    if (alreadyLoaded) {
      debugPrint('⏭️ Waveform already loaded for: $normalizedPath');
      return;
    }

    // ★ FIX: Nếu đang loading cùng file thì skip (tránh duplicate request)
    if (_isLoading && _currentFilePath == normalizedPath) {
      debugPrint('⏳ Waveform already loading for: $normalizedPath');
      return;
    }

    // MỖI lần gọi = MỘT yêu cầu mới; mọi yêu cầu cũ mất hiệu lực ngay đây.
    final generation = ++_requestGeneration;
    final changedTrack = _currentFilePath != normalizedPath;

    // Bắt đầu yêu cầu mới ⇒ state về `none`: không giữ nhãn real/placeholder
    // của dữ liệu cũ trong lúc đang tải dữ liệu khác (HUB: "đừng gắn sai
    // nguồn khi đang tải").
    _waveformData = [];
    _source = WaveformSource.none;
    if (changedTrack) _audioDuration = Duration.zero;

    _isLoading = true;
    _currentFilePath = normalizedPath;
    _audioDuration = duration;
    notifyListeners();

    debugPrint('🔄 Loading waveform: $normalizedPath (duration: $duration)');

    WaveformExtraction? extraction;
    try {
      extraction = await _extract(normalizedPath);
    } catch (e) {
      debugPrint('❌ Waveform load error: $e');
      extraction = null;
    }

    // Yêu cầu đã bị vượt (yêu cầu mới hơn / reset / dispose) ⇒ KHÔNG ghi.
    if (!_isCurrentRequest(generation, normalizedPath)) return;

    final realSamples = extraction == null
        ? const <double>[]
        : _resample(extraction.samples, maxSamples);
    if (realSamples.isEmpty) {
      // Không có mẫu dùng được ⇒ sóng ước lượng, nói thật nguồn.
      _waveformData = _resample(_generateFakeWaveform(1000), maxSamples);
      _source = WaveformSource.placeholder;
    } else {
      _waveformData = realSamples;
      _source =
          extraction!.real ? WaveformSource.real : WaveformSource.placeholder;
    }
    _isLoading = false;
    notifyListeners();
    debugPrint('✅ Waveform loaded: ${_waveformData.length} samples '
        '(${_source.debugLabel})');
  }

  /// Giảm mẫu về ≤ [limit] khoảng ĐỀU NHAU trên toàn bộ file, giữ PEAK mỗi
  /// khoảng.
  ///
  /// Vì sao không `sublist(0, 4000)`: cắt cụt chỉ giữ phần ĐẦU file rồi trải
  /// phần đó trên TOÀN bộ `duration` ⇒ sóng lệch thời gian và mất đoạn cuối
  /// (HUB rà 2027-01-02 lần 3). Lấy mẫu đều giữ được xung ở đầu/giữa/cuối.
  ///
  /// Hợp đồng: bỏ mẫu KHÔNG hữu hạn (NaN/∞), kẹp `0..1`; trả `[]` khi không
  /// còn mẫu dùng được (caller tự quyết placeholder).
  static List<double> _resample(List<double> samples, int limit) {
    if (limit <= 0) return const <double>[];
    final clean = <double>[];
    for (final value in samples) {
      if (!value.isFinite) continue;
      clean.add(value.clamp(0.0, 1.0).toDouble());
    }
    if (clean.isEmpty) return const <double>[];
    if (clean.length <= limit) return List<double>.unmodifiable(clean);

    final reduced = List<double>.filled(limit, 0);
    for (var bucket = 0; bucket < limit; bucket++) {
      final from = (bucket * clean.length / limit).floor();
      var to = ((bucket + 1) * clean.length / limit).floor();
      if (to <= from) to = from + 1;
      var peak = 0.0;
      for (var index = from; index < to; index++) {
        if (clean[index] > peak) peak = clean[index];
      }
      reduced[bucket] = peak;
    }
    return List<double>.unmodifiable(reduced);
  }

  // ═══════════════ PHẦN CÒN LẠI GIỮ NGUYÊN 100% ═══════════════

  static Future<WaveformExtraction> _extractWaveformSamples(
      String filePath) async {
    try {
      final file = File(filePath);
      if (!await file.exists()) {
        return (samples: _resample(_generateFakeWaveformStatic(1000), maxSamples),
                  real: false);
      }

      final waveformFile = File('$filePath.waveform');
      jw.Waveform? waveform;

      final progressStream = jw.JustWaveform.extract(
        audioInFile: File(filePath),
        waveOutFile: waveformFile,
        zoom: const jw.WaveformZoom.pixelsPerSecond(100),
      );

      await for (final progress in progressStream) {
        if (progress.waveform != null) {
          waveform = progress.waveform;
        }
      }

      try {
        if (await waveformFile.exists()) await waveformFile.delete();
      } catch (_) {}

      if (waveform == null || waveform.data.isEmpty) {
        return (samples: _resample(_generateFakeWaveformStatic(1000), maxSamples),
                  real: false);
      }

      const targetSamples = 2000;
      final data = waveform.data;
      int maxAmp = 1;
      for (final v in data) {
        final abs = v.abs();
        if (abs > maxAmp) maxAmp = abs;
      }

      final step = max(1, data.length ~/ targetSamples);
      final samples = <double>[];

      for (int i = 0; i < data.length; i += step) {
        double peak = 0.0;
        for (int j = i; j < min(i + step, data.length); j++) {
          final n = data[j].abs() / maxAmp;
          if (n > peak) peak = n;
        }
        samples.add(peak.clamp(0.02, 1.0));
      }

      for (int i = 1; i < samples.length - 1; i++) {
        samples[i] = (samples[i - 1] + samples[i] * 2 + samples[i + 1]) / 4;
      }

      // Mẫu THẬT từ chính file đang phát.
      return (samples: _resample(samples, maxSamples), real: true);
    } catch (e) {
      return (samples: _resample(_generateFakeWaveformStatic(1000), maxSamples),
                  real: false);
    }
  }

  static List<double> _generateFakeWaveformStatic(int count) {
    final random = Random(42);
    final samples = <double>[];
    for (int i = 0; i < count; i++) {
      double v = sin(i * 0.1) * 0.3 +
          sin(i * 0.05) * 0.2 +
          (random.nextDouble() - 0.5) * 0.4;
      v = v.abs().clamp(0.05, 1.0);
      if (i % 100 > 80) v *= 0.3;
      samples.add(v);
    }
    return samples;
  }

  List<double> _generateFakeWaveform(int count) {
    final random = Random(42);
    List<double> samples = [];

    for (int i = 0; i < count; i++) {
      double value = 0;
      value += sin(i * 0.1) * 0.3;
      value += sin(i * 0.05) * 0.2;
      value += sin(i * 0.02) * 0.1;
      value += (random.nextDouble() - 0.5) * 0.4;
      value = (value.abs()).clamp(0.05, 1.0);

      if (i % 100 > 80) {
        value *= 0.3;
      }

      samples.add(value);
    }

    return samples;
  }

  // ==================== ZOOM & SCROLL ====================

  void setZoom(double zoom) {
    _zoomLevel = zoom.clamp(minZoom, maxZoom);
    _clampScrollOffset();
    notifyListeners();
  }

  void zoomIn() {
    setZoom(_zoomLevel * 1.5);
  }

  void zoomOut() {
    setZoom(_zoomLevel / 1.5);
  }

  void zoomToFit() {
    _zoomLevel = 1.0;
    _scrollOffset = 0.0;
    notifyListeners();
  }

  void zoomToRegion(Duration start, Duration end) {
    if (_audioDuration.inMilliseconds == 0) return;
    final startRatio = start.inMilliseconds / _audioDuration.inMilliseconds;
    final endRatio = end.inMilliseconds / _audioDuration.inMilliseconds;
    final regionSize = endRatio - startRatio;
    if (regionSize > 0) {
      _zoomLevel = (1.0 / regionSize).clamp(minZoom, maxZoom);
      _scrollOffset = startRatio;
      _clampScrollOffset();
      notifyListeners();
    }
  }

  void setScrollOffset(double offset) {
    _scrollOffset = offset;
    _clampScrollOffset();
    notifyListeners();
  }

  void scrollBy(double delta) {
    _scrollOffset += delta;
    _clampScrollOffset();
    notifyListeners();
  }

  void _clampScrollOffset() {
    final maxOffset = 1.0 - (1.0 / _zoomLevel);
    _scrollOffset = _scrollOffset.clamp(0.0, max(0.0, maxOffset));
  }

  Duration positionToDuration(double position, double viewWidth) {
    if (_audioDuration.inMilliseconds == 0 || viewWidth == 0) {
      return Duration.zero;
    }
    final viewPosition = position / viewWidth;
    final visibleRange = 1.0 / _zoomLevel;
    final audioPosition = _scrollOffset + (viewPosition * visibleRange);
    final ms = (audioPosition * _audioDuration.inMilliseconds).round();
    return Duration(milliseconds: ms.clamp(0, _audioDuration.inMilliseconds));
  }

  double durationToPosition(Duration duration, double viewWidth) {
    if (_audioDuration.inMilliseconds == 0 || viewWidth == 0) {
      return 0;
    }
    final audioPosition =
        duration.inMilliseconds / _audioDuration.inMilliseconds;
    final visibleRange = 1.0 / _zoomLevel;
    final viewPosition = (audioPosition - _scrollOffset) / visibleRange;
    return viewPosition * viewWidth;
  }

  // ==================== SELECTION ====================
  void startSelection(Duration time) {
    _selectionStart = time;
    _selectionEnd = null;
    _isSelecting = true;
    notifyListeners();
  }

  void updateSelection(Duration time) {
    if (_isSelecting) {
      _selectionEnd = time;
      notifyListeners();
    }
  }

  void endSelection() {
    _isSelecting = false;
    if (_selectionStart != null && _selectionEnd != null) {
      if (_selectionEnd! < _selectionStart!) {
        final temp = _selectionStart;
        _selectionStart = _selectionEnd;
        _selectionEnd = temp;
      }
    }
    notifyListeners();
  }

  void clearSelection() {
    _selectionStart = null;
    _selectionEnd = null;
    _isSelecting = false;
    notifyListeners();
  }

  AudioMarker? createMarkerFromSelection({
    required String label,
    MarkerType type = MarkerType.region,
    Color? color,
  }) {
    if (_selectionStart == null) return null;

    final marker = AudioMarker(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      startTime: _selectionStart!,
      endTime: _selectionEnd,
      label: label,
      type: _selectionEnd != null ? type : MarkerType.point,
      color: color ?? type.defaultColor,
    );

    _markers.add(marker);
    _markers.sort((a, b) => a.startTime.compareTo(b.startTime));
    clearSelection();
    notifyListeners();
    return marker;
  }

  // ==================== MARKERS ====================
  AudioMarker addMarker({
    required Duration startTime,
    Duration? endTime,
    String label = '',
    MarkerType type = MarkerType.point,
    Color? color,
  }) {
    final marker = AudioMarker(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      startTime: startTime,
      endTime: endTime,
      label: label,
      type: endTime != null ? MarkerType.region : type,
      color: color ?? type.defaultColor,
    );

    _markers.add(marker);
    _markers.sort((a, b) => a.startTime.compareTo(b.startTime));
    notifyListeners();
    return marker;
  }

  void removeMarker(String id) {
    _markers.removeWhere((m) => m.id == id);
    if (_selectedMarker?.id == id) {
      _selectedMarker = null;
    }
    notifyListeners();
  }

  void updateMarker(
    String id, {
    Duration? startTime,
    Duration? endTime,
    String? label,
    Color? color,
    MarkerType? type,
  }) {
    final index = _markers.indexWhere((m) => m.id == id);
    if (index == -1) return;

    _markers[index] = _markers[index].copyWith(
      startTime: startTime,
      endTime: endTime,
      label: label,
      color: color,
      type: type,
    );

    _markers.sort((a, b) => a.startTime.compareTo(b.startTime));
    notifyListeners();
  }

  void selectMarker(AudioMarker? marker) {
    _selectedMarker = marker;
    notifyListeners();
  }

  void startDraggingMarker(AudioMarker marker) {
    _draggingMarker = marker;
    notifyListeners();
  }

  void endDraggingMarker() {
    _draggingMarker = null;
    notifyListeners();
  }

  AudioMarker? findMarkerAtPosition(Duration time, {double tolerance = 50}) {
    final toleranceDuration = Duration(
      milliseconds:
          (_audioDuration.inMilliseconds / _waveformData.length * tolerance)
              .round(),
    );

    for (final marker in _markers) {
      if (marker.isRegion) {
        if (time >= marker.startTime && time <= marker.endTime!) {
          return marker;
        }
      } else {
        if ((time - marker.startTime).abs() < toleranceDuration) {
          return marker;
        }
      }
    }

    return null;
  }

  List<AudioMarker> getMarkersInRange(Duration start, Duration end) {
    return _markers.where((m) {
      if (m.isRegion) {
        return m.startTime < end && m.endTime! > start;
      } else {
        return m.startTime >= start && m.startTime <= end;
      }
    }).toList();
  }

  void clearMarkers() {
    _markers.clear();
    _selectedMarker = null;
    notifyListeners();
  }

  List<Map<String, dynamic>> exportMarkers() {
    return _markers.map((m) => m.toJson()).toList();
  }

  void importMarkers(List<dynamic> data) {
    _markers.clear();
    for (final item in data) {
      _markers.add(AudioMarker.fromJson(item));
    }
    _markers.sort((a, b) => a.startTime.compareTo(b.startTime));
    notifyListeners();
  }

  // ==================== CLEANUP ====================
  void reset() {
    // Yêu cầu đang treo KHÔNG được ghi vào state sau khi reset.
    _requestGeneration++;
    _isLoading = false;
    _source = WaveformSource.none;
    _waveformData = [];
    _currentFilePath = null;
    _audioDuration = Duration.zero;
    _zoomLevel = 1.0;
    _scrollOffset = 0.0;
    clearSelection();
    clearMarkers();
    notifyListeners();
  }
}