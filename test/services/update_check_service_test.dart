// PSRC-UPDATE-001 — test cho service kiểm tra cập nhật.
//
// Dùng `MockClient` thay vì gọi GitHub thật: test không được phụ thuộc mạng,
// và quan trọng hơn — phải kiểm tra được những trường hợp KHÔNG THỂ tạo ra
// bằng release thật (mất mạng, API trả 403, release rỗng).
//
// `UpdateStore` được bơm bản giả trong bộ nhớ: `StorageService` là singleton
// Hive, không mở box nào trong unit test.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:in4up/services/app_version.dart';
import 'package:in4up/services/update_check_service.dart';

/// Kho lưu trong bộ nhớ — đủ để kiểm tra «bỏ qua» có được nhớ không.
class _MemoryStore implements UpdateStore {
  String? _skip;
  int? _lastCheck;

  @override
  String? get skippedVersion => _skip;

  @override
  Future<void> setSkippedVersion(String version) async => _skip = version;

  @override
  int? get lastCheckEpochMs => _lastCheck;

  @override
  Future<void> setLastCheckEpochMs(int epochMs) async => _lastCheck = epochMs;
}

/// Dựng một release như API GitHub trả về.
Map<String, dynamic> _release({
  required String tag,
  String? name,
  bool prerelease = false,
  bool draft = false,
  String body = '',
  List<String> assetNames = const [],
}) =>
    {
      'tag_name': tag,
      'name': name ?? tag,
      'prerelease': prerelease,
      'draft': draft,
      'body': body,
      'html_url': 'https://github.com/Pabhassaracitto/In4Up/releases/tag/$tag',
      'published_at': '2026-12-05T10:00:00Z',
      'assets': [
        for (final n in assetNames)
          {
            'name': n,
            'browser_download_url':
                'https://github.com/Pabhassaracitto/In4Up/releases/download/$tag/$n',
          }
      ],
    };

UpdateCheckService _service(
  List<Map<String, dynamic>> releases, {
  required String currentVersion,
  _MemoryStore? store,
  int statusCode = 200,
}) {
  final current = AppVersion.tryParse(currentVersion);
  return UpdateCheckService(
    store: store ?? _MemoryStore(),
    currentVersionOverride: () async => current,
    client: MockClient((req) async {
      if (statusCode != 200) {
        return http.Response('{"message":"rate limited"}', statusCode);
      }
      return http.Response.bytes(
        utf8.encode(jsonEncode(releases)),
        200,
        headers: {'content-type': 'application/json'},
      );
    }),
  );
}

void main() {
  group('phát hiện bản mới', () {
    test('bản cao hơn ⇒ available', () async {
      final r = await _service(
        [_release(tag: '1.37.0')],
        currentVersion: '1.36.1+41',
      ).check();
      expect(r.status, UpdateStatus.available);
      expect(r.release!.version.short, '1.37.0');
      expect(r.hasUpdate, isTrue);
    });

    test('cùng bản ⇒ upToDate', () async {
      final r = await _service(
        [_release(tag: '1.36.1')],
        currentVersion: '1.36.1+41',
      ).check();
      expect(r.status, UpdateStatus.upToDate);
      expect(r.hasUpdate, isFalse);
    });

    test('bản phát hành CŨ hơn máy ⇒ upToDate, không "báo nâng cấp xuống"',
        () async {
      final r = await _service(
        [_release(tag: '1.35.0')],
        currentVersion: '1.36.1+41',
      ).check();
      expect(r.status, UpdateStatus.upToDate);
    });

    test('cùng số phiên bản khác số build ⇒ KHÔNG báo (quyết định có chủ đích)',
        () async {
      final r = await _service(
        [_release(tag: '1.36.1')],
        currentVersion: '1.36.1+41',
      ).check();
      expect(r.status, UpdateStatus.upToDate,
          reason: 'không bắt người dùng tải 200 MB cho thay đổi không thấy được');
    });

    test('chọn bản cao nhất trong danh sách, không phải bản đầu tiên', () async {
      final r = await _service(
        [
          _release(tag: '1.36.2'),
          _release(tag: '1.38.0'),
          _release(tag: '1.37.0'),
        ],
        currentVersion: '1.36.1+41',
      ).check();
      expect(r.release!.version.short, '1.38.0');
    });
  });

  group('kênh phát hành', () {
    test('đang chạy bản chính thức ⇒ BỎ QUA pre-release', () async {
      // Nhắc người dùng thường nâng lên beta là đẩy họ vào bản chưa chín.
      final r = await _service(
        [
          _release(tag: '1.40.0-beta.1', prerelease: true),
          _release(tag: '1.37.0'),
        ],
        currentVersion: '1.36.1+41',
      ).check();
      expect(r.release!.version.short, '1.37.0',
          reason: 'phải chọn 1.37.0 chính thức, không phải 1.40.0-beta.1');
    });

    test('đang chạy beta ⇒ ĐƯỢC thấy pre-release', () async {
      final r = await _service(
        [_release(tag: '1.40.0-beta.1', prerelease: true)],
        currentVersion: '1.39.0-beta.2+50',
      ).check();
      expect(r.status, UpdateStatus.available);
      expect(r.release!.version.short, '1.40.0');
    });

    test('bỏ qua bản draft', () async {
      final r = await _service(
        [
          _release(tag: '9.9.9', draft: true),
          _release(tag: '1.37.0'),
        ],
        currentVersion: '1.36.1+41',
      ).check();
      expect(r.release!.version.short, '1.37.0');
    });
  });

  group('«Bỏ qua bản này» được nhớ', () {
    test('đã bỏ qua ⇒ status skipped, không phải available', () async {
      final store = _MemoryStore();
      await store.setSkippedVersion('1.37.0');
      final r = await _service(
        [_release(tag: '1.37.0')],
        currentVersion: '1.36.1+41',
        store: store,
      ).check();
      expect(r.status, UpdateStatus.skipped);
      expect(r.hasUpdate, isFalse,
          reason: 'đã bỏ qua thì không hiện sheet nữa');
    });

    test('bản MỚI HƠN bản đã bỏ qua ⇒ vẫn báo', () async {
      // Đây là điểm cốt lõi của «bỏ qua»: im bản đã chọn, KHÔNG im vĩnh viễn.
      final store = _MemoryStore();
      await store.setSkippedVersion('1.37.0');
      final r = await _service(
        [_release(tag: '1.38.0')],
        currentVersion: '1.36.1+41',
        store: store,
      ).check();
      expect(r.status, UpdateStatus.available);
    });

    test('xoá bỏ qua ⇒ nhắc lại được', () async {
      final store = _MemoryStore();
      final svc = _service(
        [_release(tag: '1.37.0')],
        currentVersion: '1.36.1+41',
        store: store,
      );
      await svc.skipVersion('1.37.0');
      expect(store.skippedVersion, '1.37.0');
      await svc.clearSkip();
      expect(store.skippedVersion, isEmpty);
    });
  });

  group('lỗi mạng không làm sập gì', () {
    test('HTTP 403 ⇒ unknown, có ghi lỗi, không ném', () async {
      final r = await _service(
        [],
        currentVersion: '1.36.1+41',
        statusCode: 403,
      ).check();
      expect(r.status, UpdateStatus.unknown);
      expect(r.error, isNotNull);
      expect(r.hasUpdate, isFalse);
    });

    test('danh sách rỗng ⇒ unknown', () async {
      final r = await _service([], currentVersion: '1.36.1+41').check();
      expect(r.status, UpdateStatus.unknown);
    });

    test('không đọc được phiên bản hiện tại ⇒ unknown, không ném', () async {
      final svc = UpdateCheckService(
        store: _MemoryStore(),
        currentVersionOverride: () async => null,
        client: MockClient((_) async => http.Response('[]', 200)),
      );
      final r = await svc.check();
      expect(r.status, UpdateStatus.unknown);
      expect(r.current, isNull);
    });
  });

  group('tải APK', () {
    test('ưu tiên APK arm64', () async {
      final r = await _service(
        [
          _release(tag: '1.37.0', assetNames: [
            'in4up-Android-armeabi-v7a-1.37.0.apk',
            'in4up-Android-arm64-v8a-1.37.0.apk',
            'in4up-Windows-1.37.0.zip',
          ])
        ],
        currentVersion: '1.36.1+41',
      ).check();
      expect(r.release!.apkUrl, contains('arm64'));
    });

    test('không có APK ⇒ apkUrl null, vẫn có pageUrl', () async {
      final r = await _service(
        [_release(tag: '1.37.0', assetNames: ['in4up-Linux-1.37.0.tar.gz'])],
        currentVersion: '1.36.1+41',
      ).check();
      expect(r.release!.apkUrl, isNull);
      expect(r.release!.pageUrl, contains('/releases/tag/1.37.0'));
    });
  });

  group('changelog', () {
    test('giữ nguyên khi ngắn', () async {
      final r = await _service(
        [_release(tag: '1.37.0', body: 'Sửa lỗi phát âm.')],
        currentVersion: '1.36.1+41',
      ).check();
      expect(r.release!.notes, 'Sửa lỗi phát âm.');
    });

    test('cắt ở ranh giới DÒNG, không cắt giữa từ', () async {
      final long = List.generate(60, (i) => 'Dòng thay đổi số $i.').join('\n');
      final r = await _service(
        [_release(tag: '1.37.0', body: long)],
        currentVersion: '1.36.1+41',
      ).check();
      final notes = r.release!.notes;
      expect(notes.length, lessThan(700));
      expect(notes.endsWith('…'), isTrue);
      // Dấu … nằm CUỐI DÒNG NGUYÊN VẸN, không cắt giữa câu: dòng cuối phải
      // là một dòng thay đổi trọn vẹn + dấu …, không phải nửa câu cụt.
      final lastLine = notes.split('\n').last;
      expect(lastLine, endsWith('…'));
      expect(lastLine, matches(RegExp(r'^Dòng thay đổi số \d+\.…$')),
          reason: 'dòng cuối phải trọn một mục, không phải nửa câu');
    });
  });
}
