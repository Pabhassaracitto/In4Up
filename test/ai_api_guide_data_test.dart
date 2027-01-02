// test/ai_api_guide_data_test.dart
//
// THƯ 60 (AI-API-GUIDE-001) — lớp dữ liệu thuần của sổ "Hướng dẫn lấy API":
// 4 nhóm, link chính thức, điều kiện free/trial/paid, hạn mức & quyền riêng tư.
// Không gọi mạng, không khởi tạo provider/sync.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/screens/settings/ai_api_guide_data.dart';
import 'package:in4up_ai/in4up_ai.dart';

void main() {
  group('AI-API-GUIDE-001 — 4 nhóm hướng dẫn', () {
    test('đúng 4 nhóm theo thứ tự THƯ 60, mỗi nhóm có ít nhất 1 nguồn', () {
      expect(
        aiApiGuideGroups.map((g) => g.kind).toList(),
        [
          AiApiGuideGroupKind.cloud,
          AiApiGuideGroupKind.gateway,
          AiApiGuideGroupKind.local,
          AiApiGuideGroupKind.devTools,
        ],
      );
      for (final g in aiApiGuideGroups) {
        expect(g.title, isNotEmpty, reason: g.kind.name);
        expect(g.entries, isNotEmpty, reason: g.kind.name);
      }
    });

    test('mọi link là https chính thức và parse được', () {
      for (final g in aiApiGuideGroups) {
        for (final e in g.entries) {
          expect(e.name, isNotEmpty);
          expect(e.summary, isNotEmpty, reason: e.name);
          for (final raw in [e.url, if (e.docUrl != null) e.docUrl!]) {
            final uri = Uri.tryParse(raw);
            expect(uri, isNotNull, reason: '$e.name → $raw');
            expect(uri!.scheme, 'https', reason: '$e.name → $raw');
            expect(uri.host, isNotEmpty, reason: '$e.name → $raw');
          }
        }
      }
    });

    test('chỉ 3 preset hiện có được gắn hành động điền form; các nguồn khác chỉ tham khảo',
        () {
      final presetIds = aiProviderPresets.map((p) => p.id).toSet();
      final linked = <String>{};
      for (final g in aiApiGuideGroups) {
        for (final e in g.entries) {
          if (e.presetId != null) {
            expect(presetIds, contains(e.presetId), reason: e.name);
            expect(e.steps, isNotNull, reason: e.name);
            expect(e.steps, contains('Kiểm tra kết nối'), reason: e.name);
            linked.add(e.presetId!);
          } else {
            expect(e.steps, isNull,
                reason: 'Nguồn tham khảo không nên bịa bước lấy key: ${e.name}');
          }
        }
      }
      expect(linked, presetIds);
      expect(aiProviderPresets.length, 3);
      expect(aiProviderPresets.map((p) => p.id).toList(),
          ['gemini', 'groq', 'openrouter']);
    });

    test('mỗi preset giữ nguyên link lấy key chính thức', () {
      for (final p in aiProviderPresets) {
        final entry = aiApiGuideGroups
            .expand((g) => g.entries)
            .firstWhere((e) => e.presetId == p.id);
        expect(entry.url, p.signupUrl, reason: p.id);
      }
    });

    test('có đủ nguồn đã đối chiếu + cảnh báo điều kiện, không hứa quota cố định',
        () {
      final all = aiApiGuideGroups.expand((g) => g.entries).toList();
      final names = all.map((e) => e.name).toSet();
      expect(names, containsAll([
        'Google AI Studio (Gemini)',
        'Groq',
        'Cloudflare Workers AI',
        'OpenRouter',
        'Kilo (kilo-auto/free)',
        'Ollama',
        'NVIDIA NIM',
        'Cerebras',
        'API.airforce',
      ]));
      // Không đưa nguồn chưa có bằng chứng chính thức đủ kiểm chứng.
      expect(names.any((n) => n.contains('Agnes') || n.contains('OpenCode')),
          isFalse);

      for (final g in aiApiGuideGroups) {
        for (final e in g.entries) {
          expect(e.summary.length, greaterThan(40), reason: e.name);
          expect(e.summary, contains('·'), reason: 'Thiếu phân loại free/trial: ${e.name}');
        }
      }
      expect(kAiApiGuideBillingCaveat, contains('có thể thay đổi'));
      expect(kAiApiGuidePrivacyCaveat, contains('không cam kết'));
      expect(kAiApiGuideFailoverCaveat, contains('tối đa 3 provider'));
      expect(kAiApiGuideFailoverCaveat, contains('60 giây'));
      expect(kAiApiGuideFailoverCaveat, contains('Retry-After'));
    });

    test('mô tả lưu trữ/key sync phản ánh đúng SharedPreferences + Firebase',
        () {
      // Đối chiếu thực tế: AiProviderStore lưu qua SharedPreferences và
      // ai_settings_cloud_sync.dart đẩy payload có apiKey lên Firebase.
      final screen =
          File('lib/screens/settings/ai_providers_screen.dart').readAsStringSync();
      final overrides =
          File('lib/core/language/priority_ui_overrides.dart').readAsStringSync();
      for (final src in [screen, overrides]) {
        expect(src, isNot(contains('Key chỉ lưu trên máy bạn')));
      }
      expect(screen, contains('Key lưu trên máy qua SharedPreferences'));
      expect(screen, contains('apiKey được đồng bộ lên Firebase'));
      expect(screen, contains('Không cam kết mã hóa đầu-cuối'));
      expect(overrides, contains('Key lưu trên máy qua SharedPreferences'));
    });
  });
}
