// lib/features/tts/vieneu_render/vieneu_render_keep_alive.dart
//
// PSRC-VIENEU-RENDER · ADR-0083 — cầu Dart ↔ `VieneuRenderService` (Android
// foreground service). Ngoài Android hoặc khi kênh native vắng mặt (test,
// desktop) mọi lệnh là no-op: việc tạo vẫn chạy, chỉ thiếu thông báo tiến độ.

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class VieneuRenderKeepAlive {
  VieneuRenderKeepAlive({MethodChannel? channel, bool? enabled})
      : _channel = channel ?? const MethodChannel(channelName),
        _enabled = enabled ?? (!kIsWeb && Platform.isAndroid);

  static const String channelName = 'in4up/vieneu_render';

  final MethodChannel _channel;
  final bool _enabled;
  VoidCallback? _onCancel;

  /// Bật lớp bảo vệ; [onCancel] được gọi khi người dùng bấm Huỷ trên thông báo
  /// (hoặc Android 15 hết hạn mức thời gian foreground).
  Future<void> start({
    required String title,
    required String text,
    required String cancelLabel,
    required VoidCallback onCancel,
  }) async {
    if (!_enabled) return;
    _onCancel = onCancel;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'cancelRequested') _onCancel?.call();
      return null;
    });
    await _invoke('start', <String, Object?>{
      'title': title,
      'text': text,
      'cancelLabel': cancelLabel,
    });
  }

  Future<void> update({required String text, required int done, required int total}) async {
    if (!_enabled) return;
    await _invoke('update', <String, Object?>{'text': text, 'done': done, 'total': total});
  }

  Future<void> stop() async {
    if (!_enabled) return;
    _onCancel = null;
    _channel.setMethodCallHandler(null);
    await _invoke('stop', null);
  }

  Future<void> _invoke(String method, Object? args) async {
    try {
      await _channel.invokeMethod<Object?>(method, args);
    } on MissingPluginException {
      // Bản build không kèm plugin ⇒ chạy không có thông báo.
    } on PlatformException catch (e) {
      debugPrint('⚠️ VieNeu render keep-alive $method: ${e.message}');
    }
  }
}
