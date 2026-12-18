// test/tts_cache_voice_invalidation_test.dart
//
// TTS-001-CLONE-ARTIFACT — TEST HÀNH VI cho việc vô hiệu hoá cache theo giọng.
//
// Vì sao phải là test hành vi (không phải `source.contains`): yêu cầu nghiệm thu
// nói rõ "cache ghi → clone lại cùng ID → cache giọng đó mất, giọng khác còn".
// Test đọc mã nguồn không chứng minh được điều đó, nên ở đây ta chạy THẬT
// `TtsCache.put/get/bumpVoiceGeneration` trên một thư mục tạm.
//
// Bối cảnh lỗi: khoá cache là `md5(engine_lang_voice_variant_speed_pitch_text)`.
// Nó KHÔNG chứa nội dung mẫu tham chiếu, nên tạo lại giọng cùng tên sẽ dùng lại
// đúng khoá cũ ⇒ nếu không vô hiệu hoá, audio sinh từ tham chiếu hỏng vẫn phát
// lại mãi dù mã đã sửa.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/tts/cache/tts_cache.dart';
import 'package:path/path.dart' as p;

/// 200 byte "audio" giả — `get` chỉ nhận tệp > 100 byte nên phải vượt ngưỡng.
Uint8List _audio([int fill = 7]) =>
    Uint8List.fromList(List<int>.filled(200, fill));

void main() {
  late Directory temp;
  late TtsCache cache;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('tts_cache_invalidation');
    cache = TtsCache();
    cache.debugUseDirectory(temp.path);
  });

  tearDown(() async {
    cache.debugAfterGenerationRead = null;
    cache.debugBeforeGenerationPublish = null;
    if (await temp.exists()) await temp.delete(recursive: true);
  });

  Future<String?> read({
    required String text,
    required String voiceId,
    String engine = 'vieneu_tts',
    String lang = 'vi-VN',
  }) =>
      cache.get(
        text: text,
        language: lang,
        engineId: engine,
        voiceId: voiceId,
        modelVariant: 'q8_0',
        speed: kLocalTtsCacheSpeed,
        pitch: kLocalTtsCachePitch,
      );

  Future<String> write({
    required String text,
    required String voiceId,
    String engine = 'vieneu_tts',
    String lang = 'vi-VN',
    int fill = 7,
  }) async {
    // Đường thật LUÔN chụp bộ sinh trước khi tổng hợp rồi truyền vào `put`;
    // helper mô phỏng đúng thế (ở đây không có bước tổng hợp nên chụp ngay
    // trước put là tương đương).
    final capture = await cache.captureVoiceGeneration(voiceId);
    return cache.put(
      text: text,
      language: lang,
      engineId: engine,
      audioData: _audio(fill),
      voiceId: voiceId,
      modelVariant: 'q8_0',
      speed: kLocalTtsCacheSpeed,
      pitch: kLocalTtsCachePitch,
      capture: capture,
    );
  }

  group('TtsCache — vô hiệu hoá theo bộ sinh giọng', () {
    test('ghi cache → tạo lại CÙNG giọng ⇒ cache giọng đó MẤT, giọng khác CÒN',
        () async {
      await write(text: 'Xin chào', voiceId: 'hai_dang');
      await write(text: 'Xin chào', voiceId: 'minh_quan');
      expect(await read(text: 'Xin chào', voiceId: 'hai_dang'), isNotNull);
      expect(await read(text: 'Xin chào', voiceId: 'minh_quan'), isNotNull);

      // Người dùng tạo lại "hai_dang" (thu mẫu mới / sửa tham chiếu).
      final generation = await cache.bumpVoiceGeneration('hai_dang');
      expect(generation, greaterThan(0));

      expect(
        await read(text: 'Xin chào', voiceId: 'hai_dang'),
        isNull,
        reason: 'Bản ghi của giọng vừa tạo lại phải biến mất — đây là lỗi '
            '"ngắt quãng vẫn còn dù đã cập nhật"',
      );
      expect(
        await read(text: 'Xin chào', voiceId: 'minh_quan'),
        isNotNull,
        reason: 'Không được xoá dữ liệu của giọng khác',
      );

      // Sau khi tạo lại, bản ghi MỚI dùng được bình thường.
      await write(text: 'Xin chào', voiceId: 'hai_dang', fill: 9);
      expect(await read(text: 'Xin chào', voiceId: 'hai_dang'), isNotNull);
    });

    test('lượt tổng hợp đang chạy ghi cache SAU lệnh vô hiệu hoá vẫn bị loại',
        () async {
      // Mô phỏng: tác vụ nền đọc bộ sinh CŨ trước, rồi mới ghi.
      final staleGeneration = await cache.voiceGeneration('hai_dang');
      await cache.bumpVoiceGeneration('hai_dang');

      // Ghi bằng bộ sinh cũ (đúng điều một `put` đang chạy sẽ làm).
      final key = TtsCache.makeKey(
        'Câu đang đọc',
        'vi-VN',
        'vieneu_tts',
        voiceId: 'hai_dang',
        modelVariant: 'q8_0',
        speed: kLocalTtsCacheSpeed,
        pitch: kLocalTtsCachePitch,
      );
      final path = p.join(temp.path, '$key.mp3');
      await File(path).writeAsBytes(_audio());
      await File('$path.json').writeAsString(jsonEncode(<String, Object?>{
        'voiceId': 'hai_dang',
        'generation': staleGeneration,
      }));

      expect(
        await read(text: 'Câu đang đọc', voiceId: 'hai_dang'),
        isNull,
        reason: 'Bản ghi mang bộ sinh cũ phải bị coi là không có',
      );
      // Không cần xoá file không chứng minh được tính toàn vẹn.
      expect(File(path).existsSync(), isTrue);
    });

    test('phụ chú thiếu hoặc hỏng ⇒ KHÔNG dùng bản ghi (thiên an toàn)', () async {
      // Giọng đã từng được tạo lại ⇒ bộ sinh > 0. Đây là trạng thái THẬT của
      // mọi giọng clone (lần tạo đầu tiên cũng bump), và là điều kiện để phép
      // kiểm bật. Với giọng chưa từng bump thì không có gì để đối chiếu — xem
      // ca "engine ONLINE" bên dưới.
      await cache.bumpVoiceGeneration('hai_dang');

      await write(text: 'Một', voiceId: 'hai_dang');
      final path = await read(text: 'Một', voiceId: 'hai_dang');
      expect(path, isNotNull);

      // (a) xoá phụ chú
      await File('$path.json').delete();
      expect(await read(text: 'Một', voiceId: 'hai_dang'), isNull,
          reason: 'Không chứng minh được chủ sở hữu ⇒ không dùng');

      // (b) phụ chú hỏng
      await write(text: 'Hai', voiceId: 'hai_dang');
      final path2 = await read(text: 'Hai', voiceId: 'hai_dang');
      await File('$path2.json').writeAsString('{không phải json');
      expect(await read(text: 'Hai', voiceId: 'hai_dang'), isNull);
    });

    test('bộ sinh được GHI XUỐNG ĐĨA nên số còn nguyên khi đọc lại', () async {
      final bumped = await cache.bumpVoiceGeneration('hai_dang');
      expect(bumped, greaterThan(0));

      // `TtsCache` là singleton, nên "tiến trình mới" không thể mô phỏng bằng
      // cách tạo đối tượng khác. Kiểm thẳng nội dung tệp — đó mới là thứ một
      // tiến trình/lần chạy sau sẽ đọc.
      final file = File(p.join(temp.path, TtsCache.voiceGenerationFile));
      expect(file.existsSync(), isTrue,
          reason: 'Bộ sinh phải nằm trên đĩa, không chỉ trong bộ nhớ');
      final raw = jsonDecode(await file.readAsString());
      expect(raw, isA<Map>());
      expect((raw as Map)['hai_dang'], bumped);
    });

    test('nhiều giọng: bộ sinh độc lập, không giẫm lên nhau', () async {
      final a1 = await cache.bumpVoiceGeneration('a');
      final b1 = await cache.bumpVoiceGeneration('b');
      final a2 = await cache.bumpVoiceGeneration('a');
      expect(a2, a1 + 1);
      expect(await cache.voiceGeneration('b'), b1,
          reason: 'Tạo lại "a" không được đổi bộ sinh của "b"');
    });

    test('bump đồng thời nhiều giọng được lưu đủ và đọc lại sau khởi động',
        () async {
      const voices = 24;
      const rounds = 3;
      // Các tác vụ cùng ghi một tệp generation; phải giữ cả bản cập nhật của
      // giọng khác, kể cả khi những giọng đã có giá trị trên đĩa.
      for (var round = 0; round < rounds; round++) {
        final values = await Future.wait(List.generate(
          voices,
          (i) => cache.bumpVoiceGeneration('concurrent_$i'),
        ));
        expect(values, everyElement(round + 1));
      }
      final file = File(p.join(temp.path, TtsCache.voiceGenerationFile));
      final persisted = jsonDecode(await file.readAsString()) as Map;
      for (var i = 0; i < voices; i++) {
        expect(persisted['concurrent_$i'], rounds,
            reason: 'Không được mất cập nhật của giọng $i trên đĩa');
      }

      // Singleton: xoá map trong RAM mà không xoá tệp, mô phỏng lần chạy mới.
      cache.debugUseDirectory(temp.path);
      for (var i = 0; i < voices; i++) {
        expect(await cache.voiceGeneration('concurrent_$i'), rounds);
      }
    });

    test('đọc nguội đang chờ không ghi đè bump mới trong RAM', () async {
      await cache.bumpVoiceGeneration('same');
      cache.debugUseDirectory(temp.path); // đọc nguội từ đĩa
      final readReached = Completer<void>();
      final releaseRead = Completer<void>();
      cache.debugAfterGenerationRead = (id) async {
        if (id == 'same') {
          readReached.complete();
          await releaseRead.future;
        }
      };
      final reading = cache.captureVoiceGeneration('same');
      await readReached.future;
      final bump = cache.bumpVoiceGeneration('same');
      releaseRead.complete();
      expect((await reading)!.generation, 1);
      expect(await bump, 2);
      cache.debugAfterGenerationRead = null;
      expect(await cache.voiceGeneration('same'), 2);
      cache.debugUseDirectory(temp.path);
      expect(await cache.voiceGeneration('same'), 2);
    });

    test('capture giọng khác trong lúc publish đọc đúng generation sau reload',
        () async {
      await cache.bumpVoiceGeneration('reader');
      await cache.bumpVoiceGeneration('writer');
      cache.debugUseDirectory(temp.path);
      final publishReached = Completer<void>();
      final releasePublish = Completer<void>();
      cache.debugBeforeGenerationPublish = () async {
        publishReached.complete();
        await releasePublish.future;
      };
      final bump = cache.bumpVoiceGeneration('writer');
      await publishReached.future;
      // File chính vẫn là JSON đầy đủ cho tới khi rename.
      final file = File(p.join(temp.path, TtsCache.voiceGenerationFile));
      final before = jsonDecode(await file.readAsString()) as Map;
      expect(before['writer'], 1);
      expect(before['reader'], 1);
      final capture = cache.captureVoiceGeneration('reader');
      releasePublish.complete();
      expect(await bump, 2);
      expect((await capture)!.generation, 1);
      cache.debugBeforeGenerationPublish = null;
      cache.debugUseDirectory(temp.path);
      expect(await cache.voiceGeneration('reader'), 1);
      expect(await cache.voiceGeneration('writer'), 2);
    });

    test('lỗi đọc không lưu 0 vào RAM, đọc lại được khi tệp phục hồi', () async {
      final file = File(p.join(temp.path, TtsCache.voiceGenerationFile));
      await file.writeAsString('{hỏng');
      expect(await cache.voiceGeneration('reader'), -1);
      await file.writeAsString(jsonEncode({'reader': 7}));
      expect(await cache.voiceGeneration('reader'), 7);
    });

    test('xoá cache giữ bộ sinh và giao dịch tạo giọng đang dở', () async {
      await cache.bumpVoiceGeneration('hai_dang');
      await cache.beginVoiceChange('other');
      await cache.clear();
      cache.debugUseDirectory(temp.path);
      expect(await cache.voiceGeneration('hai_dang'), 1);
      expect(await cache.voiceGeneration('other'), -1);
      await cache.finishVoiceChange('other');
      expect(await cache.voiceGeneration('other'), 1);
    });

    test('giọng VieNeu chưa từng tạo lại (bộ sinh 0) thì bỏ qua kiểm bộ sinh',
        () async {
      // ĐÂY LÀ HÀNH VI CÓ CHỦ Ý, không phải lỗ hổng: nếu áp phép kiểm cho mọi
      // bản ghi thì giọng chưa từng bump (engine online, và cả giọng clone cũ
      // do 1.40.x tạo) sẽ bị coi là "hỏng" và XOÁ — đúng cái phải tránh.
      // Chỉ khi giọng đã từng được tạo lại (bộ sinh > 0) mới có gì để so.
      await write(
        text: 'Chưa bump',
        voiceId: 'vieneu_chua_bump',
      );
      expect(await cache.voiceGeneration('vieneu_chua_bump'), 0);
      expect(
        await read(text: 'Chưa bump', voiceId: 'vieneu_chua_bump'),
        isNotNull,
        reason: 'Bộ sinh 0 ⇒ không có mốc so ⇒ phải dùng được bản ghi',
      );
    });

    test('engine ONLINE không bao giờ bị vô hiệu hoá (voiceId không bump)', () async {
      // Rủi ro thật: nếu `get` đòi MỌI bản ghi phải có `generation` khớp thì mọi
      // bản ghi của Edge/Google (voiceId kiểu `vi-VN-NamMinhNeural`, không bao
      // giờ được bump) sẽ bị coi là hỏng và xoá.
      await write(
        text: 'Xin chào',
        voiceId: 'vi-VN-NamMinhNeural',
        engine: 'edge_tts',
      );
      expect(
        await read(
          text: 'Xin chào',
          voiceId: 'vi-VN-NamMinhNeural',
          engine: 'edge_tts',
        ),
        isNotNull,
        reason: 'Engine online phải dùng cache bình thường',
      );

      // Và nó vẫn còn sau khi một giọng VieNeu khác được tạo lại.
      await cache.bumpVoiceGeneration('vieneu_khac');
      expect(
        await read(
          text: 'Xin chào',
          voiceId: 'vi-VN-NamMinhNeural',
          engine: 'edge_tts',
        ),
        isNotNull,
      );
    });

    test('bản ghi CŨ (không có phụ chú) của engine online vẫn dùng được', () async {
      // Trước bản này, `put` không ghi phụ chú ⇒ bản ghi hợp lệ của người dùng
      // không được phép biến thành "hỏng" sau khi cập nhật app.
      final key = TtsCache.makeKey(
        'Câu cũ',
        'vi-VN',
        'edge_tts',
        voiceId: 'vi-VN-NamMinhNeural',
        // Khớp ĐÚNG tham số mà helper `read()` truyền vào `get` — nếu lệch,
        // test đỏ vì khoá khác chứ không phải vì logic cache sai.
        modelVariant: 'q8_0',
        speed: kLocalTtsCacheSpeed,
        pitch: kLocalTtsCachePitch,
      );
      await File(p.join(temp.path, '$key.mp3')).writeAsBytes(_audio());
      expect(
        await read(
          text: 'Câu cũ',
          voiceId: 'vi-VN-NamMinhNeural',
          engine: 'edge_tts',
        ),
        isNotNull,
      );
    });

    test('tệp bộ sinh KHÔNG bị tính vào dung lượng cache', () async {
      await cache.bumpVoiceGeneration('hai_dang');
      await write(text: 'Xin chào', voiceId: 'hai_dang');
      final size = await cache.getCacheSizeMB();
      // 200 byte audio ⇒ ~0.00019 MB. Nếu tệp bộ sinh hay phụ chú bị tính,
      // con số vẫn nhỏ, nên kiểm trực tiếp: đếm bằng tay.
      var manual = 0;
      await for (final e in Directory(temp.path).list()) {
        if (e is File && !e.path.endsWith('.json')) {
          manual += await e.length();
        }
      }
      expect(size, closeTo(manual / (1024 * 1024), 1e-9));
    });
  });
}
