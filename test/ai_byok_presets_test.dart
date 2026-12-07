// test/ai_byok_presets_test.dart
//
// AI-BYOK-001 — "Dẫn đường tự lấy API key": preset + chuẩn hoá/kiểm tra key.
//
// Mục tiêu (owner 2026-12-07): người dùng KHÔNG bị giới hạn chat quá nhanh
// vì không biết lấy key ở đâu / dán sai key / chưa biết kiểm tra key.
//
// Phần test ở đây là LỚP THUẦN (không mạng, không Firebase) — chốt hợp đồng:
//   • preset có trang lấy key + model mặc định;
//   • key dán từ điện thoại (dính dòng/dấu cách/nháy kép) được chuẩn hoá;
//   • key sai định dạng được NHẬN DIỆN (cảnh báo, không chặn).

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up_ai/in4up_ai.dart';

void main() {
  group('AI-BYOK-001 — preset dẫn đường lấy key', () {
    test('có đúng 3 hãng "lấy key trong 1 phút" (không rối)', () {
      expect(aiProviderPresets.length, 3);
      final ids = aiProviderPresets.map((p) => p.id).toSet();
      expect(ids, {'gemini', 'groq', 'openrouter'});
    });

    test('mỗi preset có trang tạo key + model chat mặc định', () {
      for (final p in aiProviderPresets) {
        expect(p.signupUrl, startsWith('https://'), reason: p.id);
        expect(p.baseUrl, startsWith('https://'), reason: p.id);
        expect(p.defaultChatModel, isNotNull, reason: p.id);
        expect(p.defaultChatModel, isNotEmpty, reason: p.id);
        expect(p.freeTierFriendly, isTrue, reason: p.id);
      }
    });

    test('tìm preset theo baseUrl (bỏ trailing /, không phân biệt hoa thường)',
        () {
      final p = aiProviderPresetForUrl('https://api.groq.com/openai/v1/');
      expect(p?.id, 'groq');
      final q = aiProviderPresetForUrl('HTTPS://API.GROQ.COM/openai/v1');
      expect(q?.id, 'groq');
      expect(aiProviderPresetForUrl('http://192.168.1.10:11434/v1'), isNull);
      expect(aiProviderPresetById('openrouter')?.id, 'openrouter');
      expect(aiProviderPresetById('khong-ton-tai'), isNull);
    });
  });

  group('AI-BYOK-001 — chuẩn hoá key dán từ điện thoại', () {
    test('bỏ khoảng trắng đầu/cuối', () {
      expect(normalizeApiKey('  gsk_abc123  '), 'gsk_abc123');
    });

    test('bỏ xuống dòng / khoảng trắng bên trong', () {
      expect(normalizeApiKey('AIza\n  0123456789'), 'AIza0123456789');
    });

    test('bỏ dấu nháy kép bọc ngoài', () {
      expect(normalizeApiKey('"gsk_abc123"'), 'gsk_abc123');
      expect(normalizeApiKey("'gsk_abc123'"), 'gsk_abc123');
    });

    test('bỏ tiền tố Bearer bị copy nhầm', () {
      expect(normalizeApiKey('Bearer gsk_abc123'), 'gsk_abc123');
      expect(normalizeApiKey('bearer  gsk_abc123'), 'gsk_abc123');
    });

    test('key sạch thì giữ nguyên', () {
      expect(normalizeApiKey('sk-or-v1-abcdef'), 'sk-or-v1-abcdef');
    });
  });

  group('AI-BYOK-001 — nhận diện key sai định dạng (cảnh báo, KHÔNG chặn)', () {
    test('key rỗng ⇒ empty (server nhà không cần key)', () {
      expect(classifyApiKey('   '), AiKeyFormatIssue.empty);
    });

    test('dán nhầm URL ⇒ looksLikeUrl', () {
      expect(
        classifyApiKey('https://console.groq.com/keys'),
        AiKeyFormatIssue.looksLikeUrl,
      );
    });

    test('đúng mẫu của hãng ⇒ ok', () {
      final groq = aiProviderPresetById('groq')!;
      expect(
        classifyApiKey('gsk_1234567890abcdefghij', preset: groq),
        AiKeyFormatIssue.ok,
      );
      final gemini = aiProviderPresetById('gemini')!;
      expect(
        classifyApiKey('AIzaSy0123456789abcdefghijklmnopqrstuvw',
            preset: gemini),
        AiKeyFormatIssue.ok,
      );
      final openrouter = aiProviderPresetById('openrouter')!;
      expect(
        classifyApiKey('sk-or-v1-0123456789abcdefghij', preset: openrouter),
        AiKeyFormatIssue.ok,
      );
    });

    test('sai mẫu của hãng ⇒ wrongPrefix (vẫn cho lưu)', () {
      final groq = aiProviderPresetById('groq')!;
      expect(
        classifyApiKey('AIzaSy0123456789abcdefghijklmnopqrstuvw',
            preset: groq),
        AiKeyFormatIssue.wrongPrefix,
      );
    });

    test('không có preset ⇒ không phán xét (ok)', () {
      expect(
        classifyApiKey('bat-ky-lua-la'),
        AiKeyFormatIssue.ok,
      );
    });
  });
}
