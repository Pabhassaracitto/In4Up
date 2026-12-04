import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
  final activity = File('android/app/src/main/kotlin/com/in4up/cabin/CabinCaptureRequestActivity.kt').readAsStringSync();
  final service = File('android/app/src/main/kotlin/com/in4up/cabin/CabinSystemAudioService.kt').readAsStringSync();

  test('capture has its own non-exported service and consent activity', () {
    expect(manifest, contains('com.in4up.cabin.CabinSystemAudioService'));
    expect(manifest, contains('com.in4up.cabin.CabinCaptureRequestActivity'));
    expect(activity, contains('manager.createScreenCaptureIntent()'));
    expect(activity, contains('CabinSystemAudioService.ACTION_START'));
  });

  test('overlay and channel require consent and stop on detach', () {
    final plugin = File('android/app/src/main/kotlin/com/in4up/cabin/CabinSystemAudioPlugin.kt').readAsStringSync();
    final main = File('android/app/src/main/kotlin/com/in4up/MainActivity.kt').readAsStringSync();
    expect(plugin, contains('Settings.canDrawOverlays(activity)'));
    expect(plugin, contains('CabinSystemAudioService.cancelRequest()'));
    // CABIN-BG-RESUME-001 P1-lite — 120 packet ≈ 12s buffer: app ẩn (Dart
    // bị throttle) không còn giết capture vì event_overflow.
    expect(plugin, contains('queued.incrementAndGet() > 120'));
    expect(plugin, contains('sink?.endOfStream()'));
    expect(activity, contains('CabinSystemAudioService.isCurrent(requestId)'));
    expect(service, contains('WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY'));
    expect(service, contains('removeView(it)'));
    expect(main, contains('cabinSystemAudioPlugin?.detach()'));
  });

  test('CABIN-BG-EXIT-001: engine detach giữa phiên thu GHI marker bg-exit', () {
    final plugin = File('android/app/src/main/kotlin/com/in4up/cabin/CabinSystemAudioPlugin.kt').readAsStringSync();
    final service = File('android/app/src/main/kotlin/com/in4up/cabin/CabinSystemAudioService.kt').readAsStringSync();
    // Marker chỉ ghi khi capture còn active (thoát app khi đang thu).
    expect(plugin, contains('CabinSystemAudioService.isActiveCapture()'));
    expect(plugin, contains('KEY_BG_EXIT_AT, System.currentTimeMillis()'));
    expect(plugin, contains('consumeBackgroundExitMarker'));
    expect(service, contains('@Synchronized fun isActiveCapture(): Boolean'));
    // Dart có API đọc+xoá marker (chỉ báo 1 lần).
    final capture = File('lib/features/cabin/services/cabin_android_capture.dart').readAsStringSync();
    expect(capture, contains('consumeBackgroundExitMarker'));
  });

  test('notification strings ship with all priority locales', () {
    for (final locale in ['values', 'values-vi', 'values-hi', 'values-zh', 'values-zh-rTW', 'values-si']) {
      final text = File('android/app/src/main/res/$locale/strings_cabin_audio.xml').readAsStringSync();
      for (final key in ['cabin_audio_channel', 'cabin_audio_notification_title', 'cabin_audio_notification_body', 'cabin_audio_stop']) {
        expect(text, contains('name="$key"'), reason: '$locale: $key');
      }
    }
  });

  test('caption overlay separates drag controls from the scrollable text', () {
    expect(service, contains('class CaptionScrollView'));
    expect(service, contains('View.MeasureSpec.AT_MOST'));
    expect(service, contains('header.setOnTouchListener'));
    expect(service, contains('header.performClick()'));
    expect(service, contains('scroll.visibility = if (expanded) View.VISIBLE else View.GONE'));
    expect(service, isNot(contains('window.setOnTouchListener')));
    expect(service, contains('applyExpanded()'));
  });

  test('caption toggle accessibility labels cover priority locales', () {
    for (final locale in [
      'values', 'values-vi', 'values-hi', 'values-zh', 'values-zh-rCN',
      'values-zh-rTW', 'values-si', 'values-my', 'values-th', 'values-ja',
    ]) {
      final text = File('android/app/src/main/res/$locale/strings_cabin_audio.xml')
          .readAsStringSync();
      expect(text, contains('name="cabin_caption_expand"'), reason: locale);
      expect(text, contains('name="cabin_caption_collapse"'), reason: locale);
    }
  });

  test('starts projection FGS before consuming consent and cleans up', () {
    expect(service.indexOf('startCaptureForeground()'),
        lessThan(service.indexOf('manager.getMediaProjection(resultCode, data)')));
    expect(service, contains('p.registerCallback(projectionCallback, main)'));
    expect(service, contains('setAudioPlaybackCaptureConfig(config)'));
    expect(service, contains('setSampleRate(16000)'));
    expect(service, contains('AudioFormat.CHANNEL_IN_MONO'));
    expect(service, contains('record?.release()'));
    expect(service, contains('projection?.stop()'));
    expect(service, contains('START_NOT_STICKY'));
  });
}
