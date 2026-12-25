// test/tts/vieneu_default_voice_test.dart
//
// PSRC-VIENEU-VOICE — giọng mặc định VieNeu: MỘT giọng, MỘT tên, MỘT nguồn.
//
// Lỗi đã sửa: id lưu trữ là `minh_quan_pro` (tên audio.cpp) còn danh sách
// hiện «Hải Đăng» (upstream VieNeu đổi tên «Minh Quân Pro» → «Hải Đăng»), và
// gói tiếng Việt lại tải THÊM cặp `voices/minh_quan_pro` + `voices/manifest.json`
// từ Hugging Face ⇒ hai nguồn cho cùng id (bản tải về bị bản đóng gói che,
// phí dung lượng) + manifest liệt kê ~25 id không có thư mục. Màn «Tạo bản
// đọc» cũng không nói giọng nào sẽ được dùng.
//
// Máy bắt:
//   * id giữ nguyên (đổi = mất giọng đã chọn, mất cache, mất job dở dang);
//   * tên hiển thị trùng `default_voice` của asset preset chính chủ, và asset
//     vẫn ghi «Minh Quân Pro» là alias của giọng đó;
//   * id `minh_quan_pro` không bao giờ lộ ra UI làm tên;
//   * gói chỉ tải model (+ từ điển), không tải giọng;
//   * «Tạo bản đọc» ghi tên giọng sẽ dùng, theo đúng luật chọn giọng lúc tạo.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/tts/vieneu_pack_installer.dart';
import 'package:in4up_stt/tts/vieneu_tts_core.dart';
import 'package:in4up_stt/tts/vieneu_tts_paths.dart';

String _code(String path) => File(path).readAsStringSync();

void main() {
  group('PSRC-VIENEU-VOICE — giọng mặc định', () {
    final asset = jsonDecode(_code('assets/tts/vieneu/voices_v3_turbo.json'))
        as Map<String, dynamic>;
    final presets = asset['presets'] as Map<String, dynamic>;

    test('id lưu trữ ổn định (prefs / cache / khoá job đã dùng id này)', () {
      expect(kVieneuDefaultVoiceId, 'minh_quan_pro');
      expect(VieneuTtsCore.defaultVoiceId, kVieneuDefaultVoiceId);
    });

    test('tên hiển thị = default_voice của asset preset chính chủ', () {
      expect(asset['default_voice'], kVieneuDefaultVoiceName);
      expect(VieneuTtsCore.defaultVoiceName, kVieneuDefaultVoiceName);
      expect(presets.containsKey(kVieneuDefaultVoiceName), isTrue);
    });

    test('asset ghi «Minh Quân Pro» là alias của giọng mặc định', () {
      final preset = presets[kVieneuDefaultVoiceName] as Map<String, dynamic>;
      expect(preset['aliases'], contains('Minh Quân Pro'));
      // Có dữ liệu giọng thật (không phải chỗ trống chờ tải).
      expect((preset['codes'] as Object?).toString().length, greaterThan(100));
      expect((preset['speaker_emb'] as Object?).toString().length,
          greaterThan(100));
    });

    test('id minh_quan_pro không bao giờ lộ ra làm tên', () {
      expect(vieneuVoiceDisplayName(kVieneuDefaultVoiceId),
          kVieneuDefaultVoiceName);
      expect(
        vieneuVoiceDisplayName(kVieneuDefaultVoiceId,
            names: const {'minh_quan_pro': 'Hải Đăng'}),
        'Hải Đăng',
      );
      // Giọng khác giữ luật cũ: tên manifest, rồi phần sau `__`.
      expect(
        vieneuVoiceDisplayName('preset_x', names: const {'preset_x': 'Mai Anh'}),
        'Mai Anh',
      );
      expect(vieneuVoiceDisplayName('goi__ngoc_huyen'), 'ngoc huyen');
    });

    test('engine: preset mặc định → id lưu trữ; tên qua một hàm chung', () {
      final engine = _code('lib/features/tts/engines/vieneu_tts_engine.dart');
      // THƯ-45: giọng mặc định nay lấy từ CATALOG (một nguồn sự thật), asset chỉ
      // còn là đường dự phòng khi catalog hỏng — quy tắc «preset mặc định ⇒ id
      // lưu trữ» vẫn phải giữ nguyên, nếu không lựa chọn đã lưu biến mất.
      expect(engine, contains("String? defaultName = catalog.defaultVoiceName;"));
      expect(engine, contains("preset.name == defaultName"));
      expect(engine, contains("decoded['default_voice']"));
      expect(engine, contains('vieneuVoiceDisplayName(voiceId, names: names)'));
      expect(engine, contains('Future<TtsVoice> resolveVoice(String? preferred)'));
      expect(engine, contains('(await resolveVoice(preferred)).id'));
    });
  });

  group('PSRC-VIENEU-VOICE — gói tiếng Việt không tải giọng', () {
    test('chỉ model; không voices/ nào từ Hugging Face', () {
      expect(
        kVieneuPackFiles.where((f) =>
            f.remote.startsWith('voices/') || f.local.startsWith('voices/')),
        isEmpty,
      );
      expect(kVieneuPackFiles.map((f) => f.local), [VieneuTtsCore.modelFileName]);
      final installer = _code('lib/features/tts/vieneu_pack_installer.dart');
      expect(installer, isNot(contains('kVieneuPackDefaultVoice')));
      expect(installer, isNot(contains("'voices', ")));
    });

    test('đã cài = model + từ điển (giọng luôn có sẵn)', () {
      const status = VieneuPackStatus(
        engineShips: true,
        nativeLibrary: true,
        model: true,
        dictionary: true,
      );
      expect(status.installed, isTrue);
      expect(status.canOffer, isFalse);
    });
  });

  group('PSRC-VIENEU-VOICE — «Tạo bản đọc» ghi tên giọng', () {
    test('cùng luật chọn giọng với lúc tạo, hiện tên chứ không phải id', () {
      final screen =
          _code('lib/features/tts/vieneu_render/vieneu_render_screen.dart');
      expect(screen, contains('TtsService().getSelectedVieneuVoiceId()'));
      expect(screen,
          contains('VieneuTtsEngine.instance.resolveVoice(persisted)).name'));
      expect(
        screen,
        contains(
            "uiText('Giọng: {value0} (đổi trong Cài đặt › VieNeu). Đẹp và tự nhiên nhất cho tiếng Việt, nhưng tạo chậm trên CPU.')"),
      );
      expect(screen, contains(".replaceAll('{value0}', _vieneuVoiceName!)"));
      final service =
          _code('lib/features/tts/vieneu_render/vieneu_render_service.dart');
      expect(service, contains('_engine.resolveVoiceId(persistedVoice)'));
    });

    test('câu mới có đủ 8 bản dịch', () {
      final pack = jsonDecode(_code('tool/priority_native_pack.json'))
          as Map<String, dynamic>;
      final entry = pack[
              'Giọng: {value0} (đổi trong Cài đặt › VieNeu). Đẹp và tự nhiên nhất cho tiếng Việt, nhưng tạo chậm trên CPU.']
          as Map<String, dynamic>;
      for (final locale in ['en', 'hi', 'zh', 'zh_TW', 'si', 'my', 'th', 'ja']) {
        expect(entry[locale], contains('{value0}'), reason: locale);
      }
    });
  });
}
