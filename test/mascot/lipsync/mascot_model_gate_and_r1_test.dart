// test/mascot/lipsync/mascot_model_gate_and_r1_test.dart
//
// LS-P1-2 — Unit + widget test cho Spike `S0-4` (`MascotModelGate` +
// `Sara3dWebViewStage` Push-Once Timeline, PLAN-062 D3/D5/D6, ADR-0066):
//   * Spy `HttpOverrides`: **0 HTTP request lúc bootstrap** (`MascotModelGate()`
//     + `inspectLocalModel()` + dựng `Sara3dWebViewStage` khi chưa tải model).
//   * Chính sách mạng:
//       - Offline → trả `offlineFallbackR0` (0 HTTP request).
//       - 4G / Cellular khi `allowCellular == false` → trả `requiresCellularConsent`
//         (0 HTTP request); khi `allowCellular == true` → tải và lưu `.glb`.
//       - Wi-Fi → tải, kiểm SHA-256 + header nhị phân `glTF` v2, ghi nguyên tử.
//   * Cổng an toàn RAM & File:
//       - RAM < 3 GB hoặc Linux/Web → khóa R1, giữ R0.
//       - File `.glb` cắt cụt / rác → phát hiện `corruptOrInvalidGlb` và lùi về R0.
//       - `didHaveMemoryPressure` lúc đang chạy R1 → hạ nóng ngay về `R0-Vector`.
//   * Giao thức Push-Once Timeline: 1 câu chỉ gọi `saraPushTimeline(...)` ĐÚNG
//     1 LẦN (không spam mỗi frame), pause/resume/stop gửi lệnh gọn, HTML nhúng
//     0 URL ngoài.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/mascot/lipsync/lipsync.dart';
import 'package:in4up/features/mascot/mascot_bubble_visibility.dart';

/// Sinh một file glTF 2.0 binary (`.glb`) tối thiểu hợp lệ chuẩn spec.
Uint8List _buildMinimalValidGlb() {
  final jsonBytes = utf8.encode(
    '{"asset":{"version":"2.0","generator":"in4up-sara-bodhi-cc0"}}',
  );
  // Chunk JSON trong glTF 2.0 phải căn bội số 4 byte (đệm bằng space 0x20).
  final pad = (4 - (jsonBytes.length % 4)) % 4;
  final chunkLen = jsonBytes.length + pad;
  final totalLen = 12 + 8 + chunkLen;

  final bd = ByteData(totalLen);
  bd.setUint32(0, kGlbMagicLittleEndian, Endian.little); // 'glTF'
  bd.setUint32(4, 2, Endian.little); // version 2
  bd.setUint32(8, totalLen, Endian.little);
  bd.setUint32(12, chunkLen, Endian.little);
  bd.setUint32(16, 0x4E4F534A, Endian.little); // 'JSON'

  final out = bd.buffer.asUint8List();
  out.setRange(20, 20 + jsonBytes.length, jsonBytes);
  for (var i = 0; i < pad; i++) {
    out[20 + jsonBytes.length + i] = 0x20;
  }
  return out;
}

class _SpyHttpOverrides extends HttpOverrides {
  final List<Uri> requestedUris = [];
  final HttpClient Function() _delegate;

  _SpyHttpOverrides(this._delegate);

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return _delegate();
  }
}

class _RealHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return super.createHttpClient(context);
  }
}

bool _isR0Paint(Widget w) =>
    w is CustomPaint && w.painter is SaraArticulatoryPainter;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('sara_r1_gate_');
    MascotBubbleVisibility.instance.debugReset(visible: true);
    MascotLipSyncSettings.instance.debugReset(
      reading: false,
      chat: true,
      practice: true,
      focusMode: false,
    );
  });

  tearDown(() {
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  group('MascotModelGate — 0 byte lúc bootstrap + Wi-Fi/4G/Offline + SHA-256', () {
    test('Spy HttpClient: khởi tạo + inspectLocalModel tốn ĐÚNG 0 HTTP request',
        () async {
      var httpCalls = 0;
      final spyOverrides = _SpyHttpOverrides(() {
        httpCalls++;
        throw StateError('Unexpected bootstrap HTTP call!');
      });

      await HttpOverrides.runZoned(() async {
        final gate = MascotModelGate(
          resolveModelDir: () async => tempDir,
          platformSupportsWebViewOverride: true,
          readRamBytes: () => 6 * 1024 * 1024 * 1024,
          httpClientFactory: () => HttpClient(),
        );
        final verdict = await gate.inspectLocalModel();
        expect(verdict.issue, MascotModelIssue.notInstalled);
        expect(verdict.canUseR1, isFalse);
      }, createHttpClient: spyOverrides.createHttpClient);

      expect(httpCalls, 0,
          reason: 'DoD D6: 0 byte / 0 HTTP request lúc bootstrap');
    });

    test('Offline & 4G chưa xin phép → chặn TRƯỚC KHI mở HTTP; Wi-Fi tải + kiểm SHA-256',
        () async {
      final validGlb = _buildMinimalValidGlb();
      final expectedSha = sha256.convert(validGlb).toString();

      // Local loopback server phục vụ đúng gói .glb hợp lệ để test HttpClient thật
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      var serverHits = 0;
      server.listen((req) async {
        serverHits++;
        req.response.statusCode = 200;
        req.response.add(validGlb);
        await req.response.close();
      });
      final modelUrl =
          Uri.parse('http://127.0.0.1:${server.port}/$kSaraBodhiGlbFileName');

      var currentNet = Mascot3dNetworkKind.offline;
      final gate = MascotModelGate(
        resolveModelDir: () async => tempDir,
        detectNetwork: () async => currentNet,
        platformSupportsWebViewOverride: true,
        readRamBytes: () => 6 * 1024 * 1024 * 1024,
        httpClientFactory: () => _RealHttpOverrides().createHttpClient(null),
      );

      // 1) Offline → giữ R0, 0 hit lên server
      final vOffline = await gate.downloadOnDemand(url: modelUrl);
      expect(vOffline.issue, MascotModelIssue.offlineFallbackR0);
      expect(serverHits, 0);

      // 2) 4G nhưng chưa có allowCellular → hỏi ý kiến user, 0 hit lên server
      currentNet = Mascot3dNetworkKind.cellular;
      final vCellBlocked = await gate.downloadOnDemand(
        url: modelUrl,
        allowCellular: false,
      );
      expect(vCellBlocked.issue, MascotModelIssue.requiresCellularConsent);
      expect(serverHits, 0);

      // 3) Wi-Fi nhưng sai SHA-256 → từ chối, không lưu file hỏng
      currentNet = Mascot3dNetworkKind.wifiOrWired;
      final vBadHash = await gate.downloadOnDemand(
        url: modelUrl,
        expectedSha256: 'deadbeef',
      );
      expect(vBadHash.issue, MascotModelIssue.checksumMismatch);
      expect(serverHits, 1);

      // 4) 4G với allowCellular: true + đúng SHA-256 → tải thành công & mở khóa R1
      currentNet = Mascot3dNetworkKind.cellular;
      final vOk = await gate.downloadOnDemand(
        url: modelUrl,
        expectedSha256: expectedSha,
        allowCellular: true,
      );
      expect(vOk.canUseR1, isTrue);
      expect(serverHits, 2);
      expect((await gate.inspectLocalModel()).canUseR1, isTrue);
    });

    test('RAM < 3 GB hoặc file .glb lỗi → khóa R1, lùi an toàn về R0', () async {
      // Ghi một file .glb bị cắt cụt / hỏng vào thư mục
      final corruptFile = File('${tempDir.path}/$kSaraBodhiGlbFileName');
      await corruptFile.writeAsBytes([0x67, 0x6C, 0x54, 0x46, 0x02, 0x00]);

      final gateCorrupt = MascotModelGate(
        resolveModelDir: () async => tempDir,
        platformSupportsWebViewOverride: true,
        readRamBytes: () => 8 * 1024 * 1024 * 1024,
      );
      final vCorrupt = await gateCorrupt.inspectLocalModel();
      expect(vCorrupt.issue, MascotModelIssue.corruptOrInvalidGlb);
      expect(vCorrupt.canUseR1, isFalse);

      // Ghi file hợp lệ nhưng máy chỉ có 2 GB RAM → khóa R1
      await corruptFile.writeAsBytes(_buildMinimalValidGlb());
      final gateLowRam = MascotModelGate(
        resolveModelDir: () async => tempDir,
        platformSupportsWebViewOverride: true,
        readRamBytes: () => 2 * 1024 * 1024 * 1024,
      );
      final vLowRam = await gateLowRam.inspectLocalModel();
      expect(vLowRam.issue, MascotModelIssue.lowRam);
      expect(vLowRam.canUseR1, isFalse);
    });
  });

  group('Sara3dWebViewStage — Push-Once Timeline & lùi nóng về R0', () {
    test('HTML tự thân không chứa bất kỳ URL http/https ngoài nào', () {
      final html = SaraPushOnceBridgeProtocol.buildSelfContainedHtml();
      expect(html.contains('http://'), isFalse);
      expect(html.contains('https://'), isFalse);
      expect(html.contains('saraPushTimeline'), isTrue);
    });

    testWidgets(
        'Push-Once đẩy timeline đúng 1 lần/câu; didHaveMemoryPressure hạ nóng về R0-Vector',
        (tester) async {
      final glbFile = File('${tempDir.path}/$kSaraBodhiGlbFileName');
      glbFile.writeAsBytesSync(_buildMinimalValidGlb());

      final gate = MascotModelGate(
        resolveModelDir: () async => tempDir,
        platformSupportsWebViewOverride: true,
        readRamBytes: () => 8 * 1024 * 1024 * 1024,
      );
      final coord = TtsLipSyncCoordinator();
      addTearDown(coord.dispose);

      final jsCalls = <String>[];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Sara3dWebViewStage(
              surface: MascotLipSyncSurface.chat,
              modelGate: gate,
              coordinator: coord,
              debugJsSink: jsCalls.add,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(
        find.byKey(const ValueKey('sara-r1-3d-stage-active')),
        findsOneWidget,
      );
      expect(
        jsCalls.where((s) => s.contains('saraLoadGlbBase64')).length,
        1,
      );

      // Phát một câu có nhiều viseme → chỉ đẩy saraPushTimeline ĐÚNG 1 LẦN
      const tl = VisemeTimeline(
        locale: 'vi-VN',
        audioId: 'r1-utt-1',
        durationMs: 450,
        provenance: LipSyncProvenance.pcmAnchored,
        events: [
          VisemeEvent(startMs: 0, endMs: 150, viseme: VisemeId.ss),
          VisemeEvent(startMs: 150, endMs: 300, viseme: VisemeId.ih),
          VisemeEvent(startMs: 300, endMs: 450, viseme: VisemeId.nn),
        ],
      );
      coord.debugInjectTimeline(tl);
      await tester.pump();

      // Pause + Resume + Stop gửi lệnh nhẹ, không đẩy lại timeline
      coord.onPaused();
      coord.onResumed();
      coord.onStopped();
      await tester.pump();

      expect(
        jsCalls.where((s) => s.contains('saraPushTimeline(')).length,
        1,
        reason: 'Push-Once: tuyệt đối không gửi lại timeline mỗi frame',
      );
      expect(jsCalls.any((s) => s.contains('saraPause()')), isTrue);
      expect(jsCalls.any((s) => s.contains('saraResume()')), isTrue);
      expect(jsCalls.any((s) => s.contains('saraStop()')), isTrue);

      // Áp lực bộ nhớ (ví dụ Piper vừa nạp model lớn) → hạ nóng tức thì về R0-Vector!
      gate.onMemoryPressure();
      await tester.pump();

      expect(
        find.byKey(const ValueKey('sara-r1-3d-stage-active')),
        findsNothing,
      );
      expect(
        find.byWidgetPredicate(_isR0Paint),
        findsOneWidget,
        reason: 'Khi thiếu RAM phải lùi nóng về R0-Vector ngay lập tức',
      );
    });
  });
}
