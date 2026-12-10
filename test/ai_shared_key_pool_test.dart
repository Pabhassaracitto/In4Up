// test/ai_shared_key_pool_test.dart — AI-BYOK-001
//
// Kho API dùng chung: admin phát hành MÔ TẢ (relay + model), mọi tài khoản
// dùng qua relay của owner — key thật của admin KHÔNG bao giờ xuống máy.
//
// Test phần THUẦN: quyền admin, (de)serialize, chuyển thành provider cục bộ.
// Không gọi Firestore (cần network + rules thật).

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/services/ai_shared_key_pool.dart';
import 'package:in4up_ai/in4up_ai.dart';

void main() {
  group('AI-BYOK-001 — đường dẫn Firestore của kho dùng chung', () {
    // Lỗi thật đã xảy ra (phát hiện 2026-12-10): `docPath` khai
    // `'config/ai_shared_pool/current'` — 3 ĐOẠN. Với Firestore SDK, số đoạn lẻ
    // nghĩa là đoạn cuối là COLLECTION ⇒ `doc(docPath)` trả về collection
    // reference ⇒ `.get()/.set()/.delete()` ném lỗi ở máy thật, trong khi toàn
    // bộ test vẫn xanh vì chỉ kiểm phần parse. Không có test nào bắt được.
    test('docPath phải có SỐ ĐOẠN CHẴN (collection/document)', () {
      final segments = AiSharedKeyPool.docPath
          .split('/')
          .where((s) => s.isNotEmpty)
          .toList();
      expect(segments.length.isEven, isTrue,
          reason: 'docPath = "${AiSharedKeyPool.docPath}" có ${segments.length} '
              'đoạn — số LẺ nghĩa là đoạn cuối là collection, không thể là document.');
      expect(segments.length, greaterThanOrEqualTo(2));
    });

    test('docPath = collectionPath/docId, khớp khối rules 2 đoạn 3a', () {
      expect(AiSharedKeyPool.collectionPath, 'config');
      expect(AiSharedKeyPool.docId, 'ai_shared_pool');
      expect(AiSharedKeyPool.docPath, 'config/ai_shared_pool');
      expect(AiSharedKeyPool.docPath,
          '${AiSharedKeyPool.collectionPath}/${AiSharedKeyPool.docId}');
    });


    test('thiết kế trong docs cũng khai 2 đoạn — code và tài liệu không lệch', () {
      // Chỉ soi KHAI BÁO thật, không soi chú thích: chính tệp này và tệp lib
      // có nhắc lại đường dẫn cũ trong comment giải thích ("bản cũ khai …"),
      // nên `contains` thô sẽ tự đỏ oan — đúng cái bẫy đã gặp ở
      // audit_2026_10_20_ui_compact_test.dart.
      for (final f in <String>[
        'docs/project/AI_BYOK_QUOTA_PLAN.md',
        'docs/Bangiao/DIEN-RULE-O-DAU-2026-12-10.md',
      ]) {
        final src = File(f).readAsStringSync();
        expect(src.contains('config/ai_shared_pool'), isTrue, reason: f);
      }

      // Trong code: dòng KHAI BÁO `docPath = …` phải là 2 đoạn.
      final lib =
          File('lib/services/ai_shared_key_pool.dart').readAsStringSync();
      final dong = lib
          .split('\n')
          .where((l) =>
              l.contains('docPath =') && l.trimLeft().startsWith('static const'))
          .toList();
      expect(dong, isNotEmpty,
          reason: 'không tìm thấy dòng khai báo `static const String docPath`.');
      for (final l in dong) {
        expect(l.contains('ai_shared_pool/current'), isFalse,
            reason: 'dòng khai báo còn đường dẫn 3 đoạn: ${l.trim()}');
      }
    });
  });
  group('AI-BYOK-001 — quyền admin', () {
    test('email admin mặc định được quyền (không phân biệt hoa thường)', () {
      expect(isAiAdminEmail('be.you8778@gmail.com'), isTrue);
      expect(isAiAdminEmail('BE.YOU8778@GMAIL.COM'), isTrue);
      expect(isAiAdminEmail('  be.you8778@gmail.com  '), isTrue);
    });

    test('tài khoản khác / chưa đăng nhập ⇒ KHÔNG có quyền', () {
      expect(isAiAdminEmail('someone@example.com'), isFalse);
      expect(isAiAdminEmail(''), isFalse);
      expect(isAiAdminEmail(null), isFalse);
    });

    test('danh sách admin mặc định không rỗng', () {
      expect(kBuiltinAiAdminEmails, contains('be.you8778@gmail.com'));
      expect(aiAdminEmails, isNotEmpty);
    });
  });

  group('AI-BYOK-001 — mô tả provider dùng chung (KHÔNG chứa key)', () {
    test('JSON round-trip giữ nguyên field', () {
      const shared = AiSharedProvider(
        label: 'API dùng chung',
        relayBaseUrl: 'https://example.cloudfunctions.net/aiSharedRelay',
        chatModel: 'openrouter/free',
        publishedAtMs: 1000,
        expiresAtMs: 2000,
      );
      final back = AiSharedProvider.fromJson(shared.toJson())!;
      expect(back.label, shared.label);
      expect(back.relayBaseUrl, shared.relayBaseUrl);
      expect(back.chatModel, shared.chatModel);
      expect(back.publishedAtMs, 1000);
      expect(back.expiresAtMs, 2000);
    });

    test('doc thiếu label/relay ⇒ không đọc được (null)', () {
      expect(AiSharedProvider.fromJson({'relayBaseUrl': 'https://x/v1'}), isNull);
      expect(AiSharedProvider.fromJson({'label': 'x'}), isNull);
    });

    test('KHÔNG bao giờ có trường apiKey trong JSON (không phát tán key)', () {
      const shared = AiSharedProvider(
        label: 'API dùng chung',
        relayBaseUrl: 'https://example.cloudfunctions.net/aiSharedRelay',
        chatModel: 'openrouter/free',
      );
      final json = shared.toJson();
      expect(json.containsKey('apiKey'), isFalse);
      expect(json.values.join('|').contains('sk-'), isFalse);
    });

    test('provider dùng chung: isShared + authMode = ID token, KHÔNG có key', () {
      const shared = AiSharedProvider(
        label: 'API dùng chung',
        relayBaseUrl: 'https://example.cloudfunctions.net/aiSharedRelay',
        chatModel: 'openrouter/free',
      );
      final config = shared.toProviderConfig();
      expect(config.id, kAiSharedProviderId);
      expect(config.isShared, isTrue);
      expect(config.enabled, isTrue);
      // Không có key trên máy — xác thực bằng ID token Firebase của user.
      expect(config.apiKey, isNull);
      expect(config.authMode, AiProviderAuthMode.firebaseIdToken);
      expect(config.baseUrl, shared.relayBaseUrl);
    });

    test('relay phải là https (không gửi token qua http)', () {
      const http = AiSharedProvider(
        label: 'x',
        relayBaseUrl: 'http://example.cloudfunctions.net/relay',
        chatModel: 'm',
      );
      expect(http.hasValidRelay, isFalse);
      const https = AiSharedProvider(
        label: 'x',
        relayBaseUrl: 'https://example.cloudfunctions.net/relay',
        chatModel: 'm',
      );
      expect(https.hasValidRelay, isTrue);
    });

    test('thiếu model ⇒ provider vô dụng (hasUsableModel = false)', () {
      const noModel = AiSharedProvider(
        label: 'x',
        relayBaseUrl: 'https://example.cloudfunctions.net/relay',
      );
      expect(noModel.hasUsableModel, isFalse);
      const ok = AiSharedProvider(
        label: 'x',
        relayBaseUrl: 'https://example.cloudfunctions.net/relay',
        chatModel: 'm',
      );
      expect(ok.hasUsableModel, isTrue);
    });

    test('đã hết hạn ⇒ isExpired = true', () {
      final expired = AiSharedProvider(
        label: 'Cũ',
        relayBaseUrl: 'https://example.cloudfunctions.net/relay',
        expiresAtMs: DateTime.now().millisecondsSinceEpoch - 1000,
      );
      expect(expired.isExpired, isTrue);

      final alive = AiSharedProvider(
        label: 'Mới',
        relayBaseUrl: 'https://example.cloudfunctions.net/relay',
        expiresAtMs: DateTime.now().millisecondsSinceEpoch + 60000,
      );
      expect(alive.isExpired, isFalse);
    });
  });

  group('AI-BYOK-001 — authMode của provider', () {
    test('mặc định là BYOK (apiKey) và JSON tương thích ngược', () {
      const provider = AiProviderConfig(
        id: 'p1',
        label: 'P1',
        baseUrl: 'https://api.example.com/v1',
        chatModel: 'm',
      );
      expect(provider.authMode, AiProviderAuthMode.apiKey);
      // Bản cũ (không có field authMode) ⇒ vẫn đọc được, mặc định apiKey.
      final decoded = AiProviderConfig.fromJson(provider.toJson());
      expect(decoded.authMode, AiProviderAuthMode.apiKey);
      expect(decoded.isShared, isFalse);
    });

    test('authMode firebaseIdToken được ghi/đọc lại', () {
      const provider = AiProviderConfig(
        id: 'shared',
        label: 'Shared',
        baseUrl: 'https://example.cloudfunctions.net/relay',
        chatModel: 'm',
        isShared: true,
        authMode: AiProviderAuthMode.firebaseIdToken,
      );
      final json = provider.toJson();
      expect(json['authMode'], 'firebaseIdToken');
      expect(json.containsKey('apiKey'), isFalse);
      final decoded = AiProviderConfig.fromJson(json);
      expect(decoded.authMode, AiProviderAuthMode.firebaseIdToken);
      expect(decoded.isShared, isTrue);
    });
  });
}
