// test/tts_cache_race_production_test.dart
//
// TTS-001-CLONE-ARTIFACT — RACE nghiệm thu:
//
//   "Audio tổng hợp cũ có thể được gắn generation MỚI sau khi tạo lại giọng."
//
// Bốn test trước (`tts_cache_voice_invalidation_test.dart`) chỉ gọi `TtsCache`
// trực tiếp. Chúng KHÔNG chứng minh được gì về đường thật: nếu production đọc
// bộ sinh **sau** khi tổng hợp xong thì cache vẫn sạch trong test đó, mà người
// dùng vẫn nghe lại bản hỏng. Vì vậy file này chạy qua
// `TtsService.debugLocalChunkAudio` — hàm này gọi thẳng `_localChunkAudio`
// (chụp bộ sinh → xếp hàng gate → gọi engine → ghi cache), không phải bản mô
// phỏng.
//
// Kịch bản race (thứ tự thật trên máy):
//   1. Người dùng bấm đọc ⇒ `_localChunkAudio` chụp bộ sinh = 1, xếp hàng.
//   2. TRONG LÚC tổng hợp, người dùng bấm "tạo lại giọng" ⇒ bump lên 2.
//   3. Tổng hợp xong ⇒ ghi cache.
// Nếu bước 3 đọc bộ sinh tại lúc ghi, nó thấy 2 ⇒ audio CŨ được đóng dấu 2 ⇒
// `get` thấy khớp ⇒ phát lại bản hỏng. Bản sửa: ghi bộ sinh đã chụp ở bước 1.

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/tts/cache/tts_cache.dart';
import 'package:in4up/features/tts/engines/tts_engine.dart';
import 'package:in4up/features/tts/tts_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

Uint8List _audio([int fill = 7]) =>
    Uint8List.fromList(List<int>.filled(200, fill));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory temp;
  late TtsCache cache;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    temp = await Directory.systemTemp.createTemp('tts_race_production');
    cache = TtsCache()..debugUseDirectory(temp.path);
    await cache.clear();
  });

  /// `TtsService` là singleton; dựng nó ở đây là dựng ĐÚNG đối tượng mà app
  /// dùng. `_audioPlayer` không còn bị dựng trong constructor (xem
  /// `_audioPlayerOrNull`) nên dựng service không cần plugin âm thanh.
  TtsService service() => TtsService();

  tearDown(() async {
    if (await temp.exists()) await temp.delete(recursive: true);
  });

  Future<String?> read(String text, String voiceId) => cache.get(
        text: text,
        language: 'vi-VN',
        engineId: 'vieneu_tts',
        voiceId: voiceId,
        modelVariant: 'q8_0',
        speed: kLocalTtsCacheSpeed,
        pitch: kLocalTtsCachePitch,
      );

  test(
      'RACE: tạo lại giọng TRONG LÚC tổng hợp ⇒ audio cũ không được đóng dấu '
      'bộ sinh mới (qua _localChunkAudio thật)', () async {
    const voice = 'hai_dang';
    const text = 'Xin chào các bạn';

    // Lần tạo giọng đầu tiên ⇒ bộ sinh = 1. Chưa có cache nào.
    await cache.bumpVoiceGeneration(voice);

    // Tạo lại giọng lần nữa ⇒ bộ sinh = 2. Mẫu tham chiếu mới.
    // (Xảy ra trong lúc tổng hợp bên dưới.)
    var bumpedDuringSynth = false;

    await service().debugLocalChunkAudio(
      engineId: 'vieneu_tts',
      chunk: text,
      lang: 'vi-VN',
      voiceId: voice,
      modelVariant: 'q8_0',
      // Chèn vào đúng khoảng "đã chụp bộ sinh, đang chờ engine".
      betweenQueueAndSynth: () async {
        if (bumpedDuringSynth) return;
        bumpedDuringSynth = true;
        await cache.bumpVoiceGeneration(voice); // ⇒ 2
      },
      synthesize: () async {
        // Audio này sinh ra từ tham chiếu của bộ sinh 1 (cũ).
        return TtsResult.successBytes(data: _audio(), engine: 'vieneu_tts');
      },
    );

    expect(bumpedDuringSynth, isTrue, reason: 'kịch bản phải thật sự chạy');

    // ĐÂY LÀ ĐIỂM NGHIỆM THU:
    expect(
      await read(text, voice),
      isNull,
      reason: 'Audio tổng hợp từ mẫu CŨ không được mang bộ sinh MỚI. Nếu '
          'không null thì `get` sẽ phát lại đúng bản hỏng sau khi người dùng '
          'đã tạo lại giọng — đúng race được báo.',
    );

    // Và nó phải bị dọn khỏi đĩa, không chiếm 256 MB.
    final audioFiles = await Directory(temp.path)
        .list()
        .where((e) => e is File && !e.path.endsWith('.json'))
        .toList();
    expect(audioFiles, isEmpty,
        reason: 'Bản ghi của bộ sinh cũ phải bị xoá, không chỉ bị bỏ qua');
  });

  test('sau khi tạo lại giọng, lần tổng hợp MỚI ghi cache và dùng lại được',
      () async {
    // Mỗi ca dùng một voiceId riêng: `TtsService` là singleton, `_localInFlight`
    // khoá theo (voice, text) — dùng lại tên sẽ khiến các ca phụ thuộc nhau.
    const voice = 'giong_ca_hai';
    const text = 'Câu thứ hai';

    await cache.bumpVoiceGeneration(voice); // ⇒ 1

    // Lượt 1: tổng hợp với tham chiếu cũ, KHÔNG có tạo lại chen vào.
    await service().debugLocalChunkAudio(
      engineId: 'vieneu_tts',
      chunk: text,
      lang: 'vi-VN',
      voiceId: voice,
      modelVariant: 'q8_0',
      synthesize: () async => TtsResult.successBytes(data: _audio(), engine: 'vieneu_tts'),
    );
    expect(await read(text, voice), isNotNull,
        reason: 'Bộ sinh không đổi ⇒ cache bình thường');

    // Người dùng tạo lại giọng ⇒ bộ sinh 2, cache của voice mất.
    await cache.bumpVoiceGeneration(voice);
    expect(await read(text, voice), isNull);

    // Lượt 2: tổng hợp bằng tham chiếu MỚI ⇒ phải ghi được cache.
    await service().debugLocalChunkAudio(
      engineId: 'vieneu_tts',
      chunk: text,
      lang: 'vi-VN',
      voiceId: voice,
      modelVariant: 'q8_0',
      synthesize: () async => TtsResult.successBytes(data: _audio(9), engine: 'vieneu_tts'),
    );
    expect(await read(text, voice), isNotNull,
        reason: 'Không được chặn nhầm cache của bộ sinh hiện tại');
  });

  test('race theo chiều ngược: audio MỚI ghi trước, bump sau ⇒ vẫn bị loại',
      () async {
    const voice = 'giong_ca_ba';
    const text = 'Câu thứ ba';
    await cache.bumpVoiceGeneration(voice); // ⇒ 1

    // Tổng hợp xong và ghi cache với bộ sinh 1 (hợp lệ ở thời điểm đó).
    await service().debugLocalChunkAudio(
      engineId: 'vieneu_tts',
      chunk: text,
      lang: 'vi-VN',
      voiceId: voice,
      modelVariant: 'q8_0',
      synthesize: () async => TtsResult.successBytes(data: _audio(), engine: 'vieneu_tts'),
    );
    expect(await read(text, voice), isNotNull);

    // Người dùng tạo lại giọng SAU đó ⇒ mọi bản ghi của giọng phải đi.
    await cache.bumpVoiceGeneration(voice);
    expect(await read(text, voice), isNull);
  });

  test('giọng CHƯA từng tạo lại (bộ sinh 0) không bị ảnh hưởng bởi race',
      () async {
    // Engine online / giọng clone cũ: `voiceCapture` trả null, không kiểm.
    expect(await cache.voiceCapture('vi-VN-NamMinhNeural'), isNull);

    await service().debugLocalChunkAudio(
      engineId: 'vieneu_tts',
      chunk: 'Câu của giọng mới',
      lang: 'vi-VN',
      voiceId: 'giong_moi',
      modelVariant: 'q8_0',
      synthesize: () async => TtsResult.successBytes(data: _audio(), engine: 'vieneu_tts'),
    );

    // bump MỘT giọng khác không được làm mất bản ghi này.
    await cache.bumpVoiceGeneration('giong_moi_2');
    expect(await read('Câu của giọng mới', 'giong_moi'), isNotNull);
  });

  test('bộ sinh được chụp TRƯỚC khi xếp hàng, không phải sau khi tổng hợp',
      () async {
    const voice = 'thu_ba';
    await cache.bumpVoiceGeneration(voice); // ⇒ 1

    final captureBefore = await cache.voiceCapture(voice);
    expect(captureBefore, 1);
    // Bản chụp phải là hằng số tại thời điểm chụp, không phải getter sống.
    await cache.bumpVoiceGeneration(voice); // ⇒ 2
    expect(captureBefore, 1);
    expect(await cache.isVoiceCaptureCurrent(voice, captureBefore), isFalse,
        reason: 'Bản chụp cũ phải được nhận ra là đã lỗi thời');
  });
}
