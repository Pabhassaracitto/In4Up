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

import 'dart:async';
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
    cache.debugAfterGenerationRead = null;
    cache.debugBeforeGenerationPublish = null;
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

  test('marker survives restart, fails closed, and retry finishes', () async {
    const voice = 'clone_transaction';
    const text = 'A sentence to synthesize';
    await service().debugLocalChunkAudio(
      engineId: 'vieneu_tts', chunk: text, lang: 'vi-VN', voiceId: voice,
      modelVariant: 'q8_0',
      synthesize: () async =>
          TtsResult.successBytes(data: _audio(1), engine: 'vieneu_tts'),
    );
    expect(await read(text, voice), isNotNull);
    await cache.beginVoiceChange(voice);
    cache.debugUseDirectory(temp.path); // process restart
    expect(await read(text, voice), isNull);
    var calls = 0;
    await service().debugLocalChunkAudio(
      engineId: 'vieneu_tts', chunk: text, lang: 'vi-VN', voiceId: voice,
      modelVariant: 'q8_0',
      synthesize: () async {
        calls++;
        return TtsResult.successBytes(data: _audio(2), engine: 'vieneu_tts');
      },
    );
    expect(calls, 1);
    expect(await read(text, voice), isNull);
    await cache.bumpVoiceGeneration('other'); // must preserve marker
    cache.debugUseDirectory(temp.path);
    expect(await read(text, voice), isNull);
    await cache.beginVoiceChange(voice); // retry interrupted operation
    await cache.finishVoiceChange(voice);
    cache.debugUseDirectory(temp.path);
    expect(await cache.voiceGeneration(voice), 1);
    expect(await read(text, voice), isNull);
  });

  test('generation publish failure never permits mutation to begin', () async {
    const voice = 'failed_begin';
    cache.debugBeforeGenerationPublish = () async => throw StateError('disk');
    await expectLater(cache.beginVoiceChange(voice), throwsStateError);
    cache.debugBeforeGenerationPublish = null;
    cache.debugUseDirectory(temp.path);
    expect(await cache.voiceGeneration(voice), 0);
  });

  test('finish publish failure keeps marker after restart', () async {
    const voice = 'failed_finish';
    await cache.beginVoiceChange(voice);
    cache.debugBeforeGenerationPublish = () async => throw StateError('disk');
    await expectLater(cache.finishVoiceChange(voice), throwsStateError);
    cache.debugBeforeGenerationPublish = null;
    cache.debugUseDirectory(temp.path);
    expect(await cache.voiceGeneration(voice), -1);
    await cache.beginVoiceChange(voice);
    await cache.finishVoiceChange(voice);
    cache.debugUseDirectory(temp.path);
    expect(await cache.voiceGeneration(voice), 1);
  });

  test('audio và phụ chú lệch sau restart không được đường phát dùng lại',
      () async {
    for (final generation in [0, 1]) {
      final voice = 'sidecar_restart_$generation';
      final text = 'Nội dung kiểm phụ chú $generation';
      if (generation == 1) await cache.bumpVoiceGeneration(voice);
      final original = await service().debugLocalChunkAudio(
        engineId: 'vieneu_tts', chunk: text, lang: 'vi-VN', voiceId: voice,
        modelVariant: 'q8_0',
        synthesize: () async =>
            TtsResult.successBytes(data: _audio(1), engine: 'vieneu_tts'),
      );
      expect(original, isNotNull);
      // Giả lập audio đã rename nhưng phụ chú vẫn là của bản cũ.
      await File(original!.path).writeAsBytes(_audio(2));
      cache.debugUseDirectory(temp.path);
      var syntheses = 0;
      final recovered = await service().debugLocalChunkAudio(
        engineId: 'vieneu_tts', chunk: text, lang: 'vi-VN', voiceId: voice,
        modelVariant: 'q8_0',
        synthesize: () async {
          syntheses++;
          return TtsResult.successBytes(data: _audio(3), engine: 'vieneu_tts');
        },
      );
      expect(syntheses, 1, reason: 'Không phát cặp audio/phụ chú không khớp');
      expect(await File(recovered!.path).readAsBytes(), _audio(3));
      cache.debugUseDirectory(temp.path);
      expect(await read(text, voice), isNotNull);
    }
  });

  test('generation hỏng không trả cache cũ qua đường phát sau reload', () async {
    const voice = 'invalid_generation';
    const text = 'Kiểm tra tệp generation hỏng';
    await service().debugLocalChunkAudio(
      engineId: 'vieneu_tts', chunk: text, lang: 'vi-VN', voiceId: voice,
      modelVariant: 'q8_0',
      synthesize: () async =>
          TtsResult.successBytes(data: _audio(1), engine: 'vieneu_tts'),
    );
    final generationFile = File('${temp.path}/${TtsCache.voiceGenerationFile}');
    await generationFile.writeAsString('{invalid');
    cache.debugUseDirectory(temp.path);
    var count = 0;
    final result = await service().debugLocalChunkAudio(
      engineId: 'vieneu_tts', chunk: text, lang: 'vi-VN', voiceId: voice,
      modelVariant: 'q8_0',
      synthesize: () async {
        count++;
        return TtsResult.successBytes(data: _audio(2), engine: 'vieneu_tts');
      },
    );
    expect(count, 1);
    expect(await File(result!.path).readAsBytes(), _audio(2));
    expect(await read(text, voice), isNull);
    await expectLater(cache.bumpVoiceGeneration(voice), throwsStateError);
  });

  test('đọc nguội xen bump qua đường phát không hồi sinh bộ sinh cũ',
      () async {
    const voice = 'race_doc_nguoi';
    const text = 'Câu kiểm đọc nguội';
    await cache.bumpVoiceGeneration(voice); // 1 trên đĩa
    cache.debugUseDirectory(temp.path);
    final reached = Completer<void>();
    final release = Completer<void>();
    late Future<int> bump;
    cache.debugAfterGenerationRead = (id) async {
      if (id == voice) {
        reached.complete();
        await release.future;
      }
    };
    final request = service().debugLocalChunkAudio(
      engineId: 'vieneu_tts',
      chunk: text,
      lang: 'vi-VN',
      voiceId: voice,
      modelVariant: 'q8_0',
      betweenQueueAndSynth: () async {
        await bump;
      },
      synthesize: () async =>
          TtsResult.successBytes(data: _audio(), engine: 'vieneu_tts'),
    );
    await reached.future;
    bump = cache.bumpVoiceGeneration(voice);
    release.complete();
    await request;
    expect(await bump, 2);
    cache.debugAfterGenerationRead = null;
    expect(await cache.voiceGeneration(voice), 2);
    expect(await read(text, voice), isNull);
    cache.debugUseDirectory(temp.path);
    expect(await cache.voiceGeneration(voice), 2);
    expect(await read(text, voice), isNull);
  });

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
    // KHÁC HẲN `null`: giọng không có voiceId mới là null. Giọng chưa từng tạo
    // lại chụp được giá trị 0 — phải giữ nguyên 0 này.
    final capture = await cache.captureVoiceGeneration('vi-VN-NamMinhNeural');
    expect(capture, isNotNull);
    expect(capture!.generation, 0);

    await service().debugLocalChunkAudio(
      engineId: 'vieneu_tts',
      chunk: 'Câu của giọng mới',
      lang: 'vi-VN',
      voiceId: 'giong_moi',
      modelVariant: 'q8_0',
      synthesize: () async =>
          TtsResult.successBytes(data: _audio(), engine: 'vieneu_tts'),
    );

    // bump MỘT giọng khác không được làm mất bản ghi này.
    await cache.bumpVoiceGeneration('giong_moi_2');
    expect(await read('Câu của giọng mới', 'giong_moi'), isNotNull);
  });

  test('bản chụp là hằng số tại thời điểm chụp, không phải getter sống',
      () async {
    const voice = 'thu_ba';
    await cache.bumpVoiceGeneration(voice); // ⇒ 1

    final captureBefore = await cache.captureVoiceGeneration(voice);
    expect(captureBefore, isNotNull);
    expect(captureBefore!.generation, 1);

    await cache.bumpVoiceGeneration(voice); // ⇒ 2
    expect(captureBefore.generation, 1,
        reason: 'Bản chụp đã lấy thì không đổi theo bộ sinh hiện hành');
    expect(await cache.isVoiceGenerationCurrent(captureBefore), isFalse,
        reason: 'Bản chụp cũ phải được nhận ra là đã lỗi thời');
  });

  test('RACE 0→1: giọng chưa từng bump, tạo lại TRONG LÚC tổng hợp ⇒ audio cũ '
      'không được đóng dấu bộ sinh 1', () async {
    // Đây là khe HUB chỉ đúng: `voiceCapture` cũ trả `null` khi generation=0.
    // Nếu giá trị 0 bị biến thành "không truyền", `put` sẽ đọc bộ sinh hiện hành
    // (=1) lúc ghi và đóng dấu 1 cho audio sinh từ tham chiếu CŨ.
    const voice = 'giong_0_1';
    const text = 'Câu của giọng 0 tới 1';
    expect(await cache.voiceGeneration(voice), 0, reason: 'bắt đầu từ 0');

    var bumped = false;
    await service().debugLocalChunkAudio(
      engineId: 'vieneu_tts',
      chunk: text,
      lang: 'vi-VN',
      voiceId: voice,
      modelVariant: 'q8_0',
      betweenQueueAndSynth: () async {
        if (bumped) return;
        bumped = true;
        await cache.bumpVoiceGeneration(voice); // 0 → 1
      },
      synthesize: () async =>
          TtsResult.successBytes(data: _audio(), engine: 'vieneu_tts'),
    );
    expect(bumped, isTrue);

    expect(await read(text, voice), isNull,
        reason: 'Audio sinh từ tham chiếu khi bộ sinh=0 KHÔNG được mang bộ sinh 1 '
            '— nếu không, người dùng nghe lại bản hỏng sau khi tạo lại giọng');
    // Không được để lại audio trong vùng cache (nháp nằm ở _stale/, ngoài LRU).
    final cached = Directory(temp.path)
        .listSync()
        .whereType<File>()
        .where((f) => !f.path.endsWith('.json'))
        .toList();
    expect(cached, isEmpty,
        reason: 'Không được publish bản ghi của bộ sinh cũ vào cache');
  });

  test('hai caller cùng đoạn, tạo lại giọng ở giữa ⇒ caller MỚI không nhận '
      'audio cũ của caller cũ', () async {
    // HUB chỉ: `_localInFlight` theo key không gồm generation nên lượt đọc mới
    // sau bump có thể chờ và nhận path của lượt cũ đang chạy.
    const voice = 'giong_hai_caller';
    const text = 'Câu hai caller';

    // Caller A (bộ sinh 0) bắt đầu; synth của A bị hoãn bằng gate.
    final gate = Completer<void>();
    final startedA = Completer<void>();
    final futureA = service().debugLocalChunkAudio(
      engineId: 'vieneu_tts',
      chunk: text,
      lang: 'vi-VN',
      voiceId: voice,
      modelVariant: 'q8_0',
      synthesize: () async {
        startedA.complete();
        await gate.future;
        // Audio của A sinh từ tham chiếu CŨ (bộ sinh 0).
        return TtsResult.successBytes(data: _audio(1), engine: 'vieneu_tts');
      },
    );
    await startedA.future;

    // Tạo lại giọng ⇒ 0 → 1. Caller B cho CÙNG đoạn, bộ sinh 1.
    await cache.bumpVoiceGeneration(voice);
    final futureB = service().debugLocalChunkAudio(
      engineId: 'vieneu_tts',
      chunk: text,
      lang: 'vi-VN',
      voiceId: voice,
      modelVariant: 'q8_0',
      synthesize: () async =>
          TtsResult.successBytes(data: _audio(2), engine: 'vieneu_tts'),
    );

    // Cho A xong; B phải dùng audio của B (bộ sinh 1), không phải của A.
    gate.complete();
    final resultA = await futureA;
    final resultB = await futureB;

    // Bản của bộ sinh hiện hành (1) phải là bản B đã tạo và dùng được.
    final hit = await read(text, voice);
    expect(hit, isNotNull, reason: 'Bản của bộ sinh 1 phải có trong cache');
    expect(resultB, isNotNull);
    expect(File(hit!).readAsBytesSync(), _audio(2),
        reason: 'Cache phải giữ audio của caller MỚI (bộ sinh 1), không phải A');
    // A dùng audio của chính A (để phát nốt lượt đang chờ) nhưng KHÔNG nằm
    // trong vùng cache.
    expect(resultA, isNotNull);
    expect(File(resultA!.path).readAsBytesSync(), _audio(1));
    expect(resultA.path.startsWith('${temp.path}/_stale/'), isTrue,
        reason: 'Audio cũ chỉ được thành tệp nháp, ngoài vùng cache');
    expect(resultB!.path, isNot(resultA.path));
  });

  test('audio cũ xong MUỘN không ghi đè audio mới cùng key', () async {
    const voice = 'giong_ghi_de';
    const text = 'Câu ghi đè';
    await cache.bumpVoiceGeneration(voice); // 1

    // Bản MỚI (bộ sinh 1) đã vào cache trước.
    await service().debugLocalChunkAudio(
      engineId: 'vieneu_tts',
      chunk: text,
      lang: 'vi-VN',
      voiceId: voice,
      modelVariant: 'q8_0',
      synthesize: () async =>
          TtsResult.successBytes(data: _audio(9), engine: 'vieneu_tts'),
    );
    final hitBefore = await read(text, voice);
    expect(hitBefore, isNotNull);

    // Tạo lại giọng ⇒ 2. Lượt cũ đang chạy (chụp 1) ghi muộn qua put(capture:1).
    await cache.bumpVoiceGeneration(voice); // 2
    // Mô phỏng audio bộ sinh 1 ghi muộn SAU bản bộ sinh 2 đã có:
    await service().debugLocalChunkAudio(
      engineId: 'vieneu_tts',
      chunk: text,
      lang: 'vi-VN',
      voiceId: voice,
      modelVariant: 'q8_0',
      synthesize: () async =>
          TtsResult.successBytes(data: _audio(5), engine: 'vieneu_tts'),
    );
    // Cache giờ giữ bản bộ sinh 2 (fill 5).
    final hit = await read(text, voice);
    expect(hit, isNotNull);
    expect(File(hit!).readAsBytesSync(), _audio(5));

    // Giờ một lượt bộ sinh CŨ (1) ghi đè trực tiếp qua put: phải bị từ chối.
    final stalePath = await cache.put(
      text: text,
      language: 'vi-VN',
      engineId: 'vieneu_tts',
      audioData: _audio(1),
      voiceId: voice,
      modelVariant: 'q8_0',
      speed: kLocalTtsCacheSpeed,
      pitch: kLocalTtsCachePitch,
      capture: VoiceGeneration(voice, 1),
    );
    expect(stalePath.startsWith('${temp.path}/_stale/'), isTrue,
        reason: 'Bộ sinh cũ không được ghi vào vị trí cache');
    final hitAfter = await read(text, voice);
    expect(hitAfter, isNotNull);
    expect(File(hitAfter!).readAsBytesSync(), _audio(5),
        reason: 'Audio MỚI cùng key phải còn nguyên, không bị ghi đè');
  });
}
