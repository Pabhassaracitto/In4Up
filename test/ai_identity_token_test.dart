// test/ai_identity_token_test.dart — AI-BYOK-001
//
// Kho API dùng chung qua relay của owner: client dùng ID token Firebase của
// CHÍNH MÌNH để xác thực với relay (key thật của admin nằm ở server).
//
// Test phần THUẦN: vòng đời token (đặt / hết hạn / làm mới trước hạn).

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up_ai/in4up_ai.dart';

void main() {
  final store = AiIdentityTokenStore.instance;

  tearDown(() {
    store.clear();
    store.tokenProvider = null;
  });

  test('token rỗng ⇒ không có token dùng được', () {
    store.set('');
    expect(store.token, isNull);
    expect(store.hasFreshToken, isFalse);
  });

  test('token hợp lệ ⇒ đọc được', () {
    store.set('token-abc');
    expect(store.token, 'token-abc');
    expect(store.hasFreshToken, isTrue);
  });

  test('token hết hạn nội bộ ⇒ coi như không có', () {
    store.set('token-abc', ttl: const Duration(seconds: -1));
    expect(store.token, isNull);
    expect(store.hasFreshToken, isFalse);
  });

  test('clear() xoá token (đăng xuất)', () {
    store.set('token-abc');
    store.clear();
    expect(store.token, isNull);
  });

  test('refresh() gọi tokenProvider và lưu token mới', () async {
    var calls = 0;
    store.tokenProvider = () async {
      calls++;
      return 'token-$calls';
    };
    await store.refresh();
    expect(calls, 1);
    expect(store.token, 'token-1');
  });

  test('refresh() lỗi ⇒ không crash, token cũ giữ nguyên', () async {
    store.set('token-old');
    store.tokenProvider = () async => throw StateError('network');
    await store.refresh();
    expect(store.token, 'token-old');
  });

  test('ensureFresh() làm mới khi token sắp hết hạn', () async {
    var calls = 0;
    store.tokenProvider = () async {
      calls++;
      return 'token-new-$calls';
    };
    // Token còn "fresh" ⇒ KHÔNG gọi provider.
    store.set('token-old', ttl: const Duration(minutes: 40));
    await store.ensureFresh();
    expect(calls, 0);
    expect(store.token, 'token-old');

    // Token sắp hết hạn ⇒ gọi provider và thay token.
    store.set('token-old', ttl: const Duration(minutes: 1));
    await store.ensureFresh();
    expect(calls, 1);
    expect(store.token, 'token-new-1');
  });

  test('ensureFresh() không có provider ⇒ không crash', () async {
    store.tokenProvider = null;
    store.set('token-1', ttl: const Duration(minutes: 1));
    await store.ensureFresh();
    expect(store.token, 'token-1');
  });
}
