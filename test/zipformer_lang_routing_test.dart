// test/zipformer_lang_routing_test.dart — ZIPFORMER-LANG-001
//
// HỒI QUY THẬT (2026-12-09): `sherpa-onnx-zipformer-ru-int8-2025-04-20` chứa
// token `ru` — một ngôn ngữ châu Âu — nên nhánh nhận diện Parakeet (heuristic
// theo token ngôn ngữ) từng nhận nhầm bundle này thành Parakeet, TRƯỚC khi
// tới khối khớp tên bundle. Nay khối khớp tên bundle đứng trước MỌI heuristic.
//
// Tách khỏi zipformer_download_confirmation_test.dart (file đó là widget test
// cho hộp xác nhận 438MB) để mỗi lỗi có một chỗ đổ rõ ràng.

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up_stt/asr_model_routing.dart';
import 'package:in4up_stt/sherpa_model_manager.dart';

bool Function(String) _installedOnly(Set<String> ids) => ids.contains;

void main() {
  // HỒI QUY THẬT (2026-12-09): `sherpa-onnx-zipformer-ru-int8-2025-04-20`
  // chứa token `ru` — một ngôn ngữ châu Âu — nên nhánh nhận diện Parakeet
  // (heuristic theo token ngôn ngữ) từng nhận nhầm bundle này thành Parakeet.
  // Nay khớp TÊN BUNDLE đứng trước mọi heuristic. Không có test này thì lỗi
  // quay lại mà không ai thấy.
  test('RU bundle khớp đúng asr-ru-int8, KHÔNG bị nhận nhầm Parakeet', () {
    const bundleStem = 'sherpa-onnx-zipformer-ru-int8-2025-04-20';
    final matched = SherpaModelManager.matchAsrProfile(
      isStreaming: false,
      encoderPath: '/models/$bundleStem/encoder.int8.onnx',
      folderName: bundleStem,
      bundleDir: '/models/$bundleStem',
    );
    expect(matched, isNotNull);
    expect(matched!.id, 'asr-ru-int8',
        reason: 'bundle RU bị nhận nhầm thành ${matched.id} — kiểm thứ tự '
            'khớp tên bundle so với heuristic Parakeet trong matchAsrProfile');
    expect(matched.family, isNot(SherpaAsrFamily.parakeet));
  });

  test('ZH bundle khớp asr-zh-small-int8 (CTC — UI sẽ khoá tải)', () {
    const stem = 'sherpa-onnx-zipformer-ctc-small-zh-int8-2025-07-16';
    final matched = SherpaModelManager.matchAsrProfile(
      isStreaming: false,
      encoderPath: '/models/$stem/model.int8.onnx',
      folderName: stem,
      bundleDir: '/models/$stem',
    );
    expect(matched?.id, 'asr-zh-small-int8');
  });

  test('JA+EN bundle khớp asr-ja-en và tự bật cờ model lớn', () {
    const stem = 'sherpa-onnx-zipformer-ja-en-reazonspeech-2025-01-17';
    final matched = SherpaModelManager.matchAsrProfile(
      isStreaming: false,
      encoderPath: '/models/$stem/encoder.int8.onnx',
      folderName: stem,
      bundleDir: '/models/$stem',
    );
    expect(matched?.id, 'asr-ja-en');
    expect(matched!.approxSizeMB, greaterThanOrEqualTo(300));
    expect(matched.isLargeDownload, isTrue,
        reason: 'JA+EN 438MB phải hỏi xác nhận trước khi tải');
  });

  test('resolve RU: fallback model đa ngữ chỉ dùng khi nó ĐÃ CÀI', () {
    // 1) Chưa cài gì ⇒ gợi ý profile chuyên RU (61MB) để tải.
    final noneInstalled = AsrModelRouter.resolve(
      'ru',
      isInstalled: _installedOnly(const <String>{}),
    );
    expect(noneInstalled.profile?.id, 'asr-ru-int8');
    expect(noneInstalled.isInstalled, isFalse);

    // 2) Parakeet đã cài (có tiếng Nga) ⇒ dùng luôn, không bắt tải thêm 61MB.
    final parakeetInstalled = AsrModelRouter.resolve(
      'ru',
      isInstalled: _installedOnly({kParakeetProfileId}),
    );
    expect(parakeetInstalled.profile?.id, kParakeetProfileId,
        reason: 'fallback model đa ngữ ĐÃ CÀI là hành vi có chủ đích của '
            'resolve(); không được đổi thành lỗi');
    expect(parakeetInstalled.isInstalled, isTrue);

    // 3) RU chuyên đã cài ⇒ ưu tiên nó (61MB, chính xác hơn cho tiếng Nga).
    final ruInstalled = AsrModelRouter.resolve(
      'ru',
      isInstalled: _installedOnly({'asr-ru-int8'}),
    );
    expect(ruInstalled.profile?.id, 'asr-ru-int8');
    expect(ruInstalled.isInstalled, isTrue);
  });

  test('supportedLanguages: 28 ngôn ngữ, GIỮ thứ tự vi rồi en', () {
    final languages = AsrModelRouter.supportedLanguages;
    expect(languages.length, 28);
    expect(languages.take(2).toList(), ['vi', 'en'],
        reason: 'thêm profile mới KHÔNG được đẩy vi/en ra khỏi đầu danh sách');
    expect(languages, containsAll(['zh', 'ja', 'ru']));
  });
}
