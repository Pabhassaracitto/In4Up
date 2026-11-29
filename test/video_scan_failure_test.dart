import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/video/services/video_device_channel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('in4up/textlib');

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('unexpected scan failure is not mistaken for an empty folder', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      throw PlatformException(code: 'IO_ERROR');
    });
    await expectLater(VideoDeviceChannel.scanTree('content://test/tree/root'),
        throwsA(isA<VideoScanException>()));
  });

  test('content metadata preserves known values and treats errors as unknown', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'videoSourceMetadata');
      expect(call.arguments['uri'], 'content://provider/video');
      return {'sizeBytes': 123, 'modifiedMs': 456, 'other': 9};
    });
    expect(await VideoDeviceChannel.sourceMetadata('content://provider/video'),
        {'sizeBytes': 123, 'modifiedMs': 456});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => throw PlatformException(code: 'PERMISSION_LOST'));
    expect(await VideoDeviceChannel.sourceMetadata('content://provider/video'), isNull);
    expect(await VideoDeviceChannel.sourceMetadata('/local/video'), isNull);
  });

  test('an actually empty folder is a successful empty result', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async => <dynamic>[]);
    expect(await VideoDeviceChannel.scanTree('content://test/tree/root'), isEmpty);
  });
}
