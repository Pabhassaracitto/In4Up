// test/ai_provider_quota_failover_test.dart — AI-BYOK-001
//
// Chủ đề: user KHÔNG bị "giới hạn chat quá nhanh" vì provider hết hạn quota
// (HTTP 429) vẫn bị thử lại liên tục.
//
// Chốt 3 hành vi:
//   1. 429 ⇒ provider nghỉ LÂU (quota cooldown) khác lỗi tạm thường (1 phút).
//   2. Provider đang nghỉ bị LOẠI khỏi `resolveProvider` ⇒ lượt chat kế tự
//      chuyển sang provider kế (đúng ý owner: "khi cái này đạt giới hạn thì
//      cho cái này vô").
//   3. Provider DÙNG CHUNG (kho API của admin) là lớp dự phòng cuối —
//      key riêng của user được ưu tiên trước.

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up_ai/in4up_ai.dart';
import 'package:shared_preferences/shared_preferences.dart';

AiProviderConfig _provider(
  String id, {
  bool isShared = false,
  String model = 'chat-model',
}) =>
    AiProviderConfig(
      id: id,
      label: 'Provider $id',
      baseUrl: 'https://api.example.com/v1',
      chatModel: model,
      isShared: isShared,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AI-BYOK-001 — quota cooldown (429) khác lỗi tạm thường', () {
    test('markQuotaExceeded ⇒ nghỉ lâu hơn markFailed', () {
      final tracker = AiProviderFallbackTracker(
        cooldownMs: 1000,
        quotaCooldownMs: 5000,
      );
      tracker.markFailed('p1', nowMs: 1000);
      tracker.markQuotaExceeded('p2', nowMs: 1000);

      // Lỗi thường: hết sau 1s.
      expect(tracker.isCooling('p1', nowMs: 1500), isTrue);
      expect(tracker.isCooling('p1', nowMs: 2500), isFalse);
      // Hết quota: vẫn nghỉ tới hết 5s.
      expect(tracker.isQuotaExceeded('p2', nowMs: 1500), isTrue);
      expect(tracker.isQuotaExceeded('p2', nowMs: 6000), isFalse);
      expect(tracker.remainingCooldownMs('p2', nowMs: 1000), 5000);
      expect(tracker.coolingIds(nowMs: 2000), contains('p2'));
    });

    test('Retry-After được tôn trọng nhưng bị chặn trần 30 phút', () {
      final tracker = AiProviderFallbackTracker(quotaCooldownMs: 5000);
      tracker.markQuotaExceeded('p1', nowMs: 0, retryAfterMs: 120000);
      expect(tracker.remainingCooldownMs('p1', nowMs: 0), 120000);

      tracker.markQuotaExceeded('p2', nowMs: 0, retryAfterMs: 999999999);
      expect(
        tracker.remainingCooldownMs('p2', nowMs: 0),
        kAiProviderQuotaCooldownCapMs,
      );

      // Retry-After nhỏ hơn mặc định ⇒ dùng mặc định (không nghỉ quá ngắn).
      tracker.markQuotaExceeded('p3', nowMs: 0, retryAfterMs: 10);
      expect(tracker.remainingCooldownMs('p3', nowMs: 0), 5000);
    });

    test('clearTransient (dựng lại engine) GIỮ trạng thái hết quota', () {
      final tracker = AiProviderFallbackTracker(cooldownMs: 1000);
      tracker.markFailed('p1', nowMs: 1000);
      tracker.markQuotaExceeded('p1', nowMs: 1000);
      tracker.clearTransient('p1');
      // Lỗi thường đã xoá…
      expect(tracker.isQuotaExceeded('p1', nowMs: 1500), isTrue);
      // …nhưng hết quota thì vẫn còn (nếu không, mỗi lần dựng lại engine là
      // lại đâm 429 ⇒ user bị giới hạn chat quá nhanh).
      expect(tracker.remainingCooldownMs('p1', nowMs: 1500), isNotNull);
    });

    test('clear (user sửa cấu hình) xoá cả hết quota', () {
      final tracker = AiProviderFallbackTracker();
      tracker.markQuotaExceeded('p1', nowMs: 1000);
      tracker.clear('p1');
      expect(tracker.isQuotaExceeded('p1', nowMs: 1500), isFalse);
      expect(tracker.coolingIds(nowMs: 1500), isEmpty);
    });
  });

  group('AI-BYOK-001 — resolveProvider bỏ qua provider hết quota', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({
        'ai_builtin_providers_seeded_v1': true,
      });
      final store = AiProviderStore.instance;
      await store.ensureLoaded();
      store.fallback.clearAll();
      await store.applySnapshot(
        AiSettingsSnapshot(
          providers: [_provider('p1'), _provider('p2')],
          updatedAtMs: 1,
        ),
        touch: true,
      );
      await store.updateRouting(const AiRoutingPrefs());
    });

    test('p1 hết quota ⇒ tự chuyển sang p2', () {
      final store = AiProviderStore.instance;
      store.fallback.markQuotaExceeded('p1',
          nowMs: DateTime.now().millisecondsSinceEpoch);
      final picked = store.resolveProvider(AiRouteCapability.chat, network: AiNetworkKind.wifi);
      expect(picked?.id, 'p2');
    });

    test('cả hai đều hết quota ⇒ vẫn trả 1 (lớp trên quyết định có thử)',
        () {
      final store = AiProviderStore.instance;
      final now = DateTime.now().millisecondsSinceEpoch;
      store.fallback.markQuotaExceeded('p1', nowMs: now);
      store.fallback.markQuotaExceeded('p2', nowMs: now);
      // Không "chết" im lặng: vẫn có provider để thử, nhưng facade chat
      // loại provider đang nghỉ ⇒ lượt đó chuyển sang engine trên máy.
      final picked = store.resolveProvider(AiRouteCapability.chat, network: AiNetworkKind.wifi);
      expect(picked, isNotNull);
    });

    test('key RIÊNG của user được ưu tiên trước provider dùng chung',
        () async {
      final store = AiProviderStore.instance;
      store.fallback.clearAll();
      await store.applySnapshot(
        AiSettingsSnapshot(
          providers: [
            _provider('shared-1', isShared: true),
            _provider('own-1'),
          ],
          updatedAtMs: 2,
        ),
        touch: true,
      );
      expect(store.resolveProvider(AiRouteCapability.chat, network: AiNetworkKind.wifi)?.id, 'own-1');

      // Chỉ còn provider dùng chung ⇒ vẫn dùng được (thay vì im lặng).
      await store.applySnapshot(
        AiSettingsSnapshot(
          providers: [_provider('shared-1', isShared: true)],
          updatedAtMs: 3,
        ),
        touch: true,
      );
      expect(store.resolveProvider(AiRouteCapability.chat, network: AiNetworkKind.wifi)?.id, 'shared-1');
    });
  });
}
