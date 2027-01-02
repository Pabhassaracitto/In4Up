// PLAN-065 §14 Phase 4b (S1) — phát một clip âm thanh gắn vào nút
// mindmap ngay trên nút (biểu tượng loa, chạm = nghe, chạm lại = dừng).
//
// Kỷ luật INV 1: KHÔNG đụng engine/Rust (S5). Đây là player riêng, hẹp
// như [ShadowingSampleAudio] — chỉ cần load/play/stop một clip, để
// load/play/cancel chạy được trên host test mà không cần thiết bị/plugin
// âm thanh thật. Implementation thật dùng `just_audio` ĐÃ CÓ trong
// pubspec (cùng AudioPlayer mà multilingual_audio_service dùng).
//
// "fake ref trỏ file không tồn tại" → setSource trả false ⇒ controller
// báo lỗi nhẹ (SnackBar), KHÔNG crash, không hiện trạng thái phát.
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show ChangeNotifier, unawaited;
import 'package:just_audio/just_audio.dart';

/// Biên giới phát một clip — hẹp, test-able (test cung cấp fake port).
abstract interface class MindNodeAudioPort {
  /// Nạp tệp [path] vào player. Trả false khi tệp không tồn tại/không
  /// đọc được (báo lỗi nhẹ, không ném).
  Future<bool> setSource(String path);

  Future<void> play();

  Future<void> stop();

  Future<void> dispose();

  /// Thay đổi trạng thái đang phát (true = đang phát). Controller subscribe
  /// để đổi icon (volume_up ⇄ pause) và dừng tự động khi hết clip.
  Stream<bool> get playingStream;
}

/// Implementation thật: just_audio. Kiểm `File.existsSync` trước khi nạp
/// để tệp mất/hỏng báo lỗi nhẹ ngay, không để player chật vật với
/// đường dẫn hỏng.
class _JustAudioNodeAudio implements MindNodeAudioPort {
  _JustAudioNodeAudio() : _player = AudioPlayer();

  final AudioPlayer _player;

  @override
  Future<bool> setSource(String path) async {
    try {
      if (!File(path).existsSync()) return false;
      await _player.setFilePath(path);
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> play() async {
    try {
      await _player.play();
    } catch (_) {
      // Nhà cung cấp native lỗi ⇒ bỏ qua, trạng thái được cập nhật qua
      // playingStream. Không crash màn hình.
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _player.stop();
    } catch (_) {
      // như trên.
    }
  }

  @override
  Stream<bool> get playingStream => _player.playerStateStream.map(
        (state) =>
            state.processingState == ProcessingState.ready && state.playing,
      );

  @override
  Future<void> dispose() async {
    try {
      await _player.dispose();
    } catch (_) {
      // dispose lỗi không cần report.
    }
  }
}

/// Điều phối phát một clip cho nút mindmap: giữ active ref, trạng thái
/// đang phát, toggle play/stop đúng khuôn (phát lại = dừng). ChangeNotifier
/// để UI đổi icon khi trạng thái thay đổi (kể cả khi clip phát xong tự dừng).
class MindNodeAudioController extends ChangeNotifier {
  /// Private constructor: nhận port đã có, subscribe playingStream một lần.
  MindNodeAudioController._(this._port) {
    // Subscribe ở thân constructor (không phải field initializer) — field
    // initializer chạy trước khi `this` sẵn, không gọi notifyListeners.
    _sub = _port.playingStream.listen((playing) {
      _isPlaying = playing;
      notifyListeners();
    });
  }

  /// Public constructor: port mặc định là just_audio; test cung cấp fake.
  MindNodeAudioController({MindNodeAudioPort? port})
      : this._(port ?? _JustAudioNodeAudio());

  final MindNodeAudioPort _port;
  late final StreamSubscription<bool> _sub;

  String? _activeRef;
  bool _isPlaying = false;

  bool get isPlaying => _isPlaying;
  String? get activeRef => _activeRef;
  bool get hasActive => _activeRef != null;

  /// Phát [ref]. Trả true nếu tệp nạp được (đang phát hoặc chờ phát);
  /// trả false nếu không mở được tệp (báo lỗi nhẹ, không crash). Nếu
  /// đang phát đúng [ref] thì dừng và trả false (toggle).
  Future<bool> toggle(String ref) async {
    if (_activeRef == ref && _isPlaying) {
      await stop();
      return false;
    }
    return play(ref);
  }

  /// Phát [ref], dừng clip đang phát trước. Trả false khi tệp không
  /// nạp được (setSource false) — UI báo lỗi nhẹ.
  Future<bool> play(String ref) async {
    await _port.stop();
    _activeRef = ref;
    final ok = await _port.setSource(ref);
    if (!ok) {
      _activeRef = null;
      _isPlaying = false;
      notifyListeners();
      return false;
    }
    await _port.play();
    return true;
  }

  /// Dừng clip đang phát (không clear active ref — chạm lại có thể phát
  /// tiếp từ đầu).
  Future<void> stop() async {
    await _port.stop();
  }

  @override
  void dispose() {
    _sub.cancel();
    unawaited(_port.dispose());
    super.dispose();
  }
}
