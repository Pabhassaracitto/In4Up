import 'package:flutter_test/flutter_test.dart';
import 'package:in4up_stt/tts/piper_voice_catalog.dart';

/// Bản sao NHỎ của `voices.json` (huggingface.co/rhasspy/piper-voices, khảo
/// sát 2026-11-19) để test offline: mọi id trong catalog phải có thật. Các id
/// từng có trong catalog cũ nhưng KHÔNG còn: ja_JP-tsuida-medium,
/// th_TH-thai_female-medium, vi_VN-25hours_single-medium.
const Set<String> _rhasspyVoiceIds = {
  'vi_VN-vais1000-medium',
  'vi_VN-25hours_single-low',
  'vi_VN-vivos-x_low',
  'en_US-lessac-medium',
  'en_US-libritts_r-medium',
  'en_US-amy-medium',
  'en_US-ryan-medium',
  'en_GB-alan-medium',
  'en_GB-alba-medium',
  'en_GB-cori-medium',
  'zh_CN-huayan-medium',
  'zh_CN-chaowen-medium',
  'zh_CN-xiao_ya-medium',
  'zh_CN-huayan-x_low',
  'hi_IN-pratham-medium',
  'hi_IN-priyamvada-medium',
  'hi_IN-rohan-medium',
  'ja_JP-hi_fi_captain-medium',
  'th_TH-tsync2-medium',
  'fr_FR-siwis-medium',
  'de_DE-thorsten-medium',
  'es_ES-sharvard-medium',
  'ar_JO-kareem-medium',
  'bn_BD-google-medium',
  'nl_NL-mls-medium',
  'pl_PL-darkman-medium',
  'pt_BR-faber-medium',
  'ru_RU-irina-medium',
  'uk_UA-ukrainian_tts-medium',
  'it_IT-paola-medium',
  'ko_KR-kss-medium',
  'tr_TR-dfki-medium',
  'sv_SE-nst-medium',
  'fa_IR-gyro-medium',
};

/// Giọng Tiếng Việt cộng đồng từ `laonama/viet-pipertts` (khảo sát trên
/// https://huggingface.co/laonama/viet-pipertts/tree/main/vn, 2026-12). Mọi
/// id ở đây phải khớp một file `<tên>.onnx` có thật trong thư mục `vn/`.
const Set<String> _laonamaVietVoiceIds = {
  'vi_VN-adam1',
  'vi_VN-calmwoman3688',
  'vi_VN-kinhphat',
  'vi_VN-maiphuong',
  'vi_VN-manhdung',
  'vi_VN-minhthu',
  'vi_VN-mytam2',
  'vi_VN-ngochuyen',
  'vi_VN-ngochuyennew',
  'vi_VN-ngocngan3701',
  'vi_VN-vunga',
  'vi_VN-yannew',
};

void main() {
  test('priority languages are featured first', () {
    final featured = PiperVoiceCatalog.featured();
    expect(featured.any((v) => v.languageCode == 'vi_VN'), isTrue);
    expect(featured.any((v) => v.languageCode.startsWith('en_')), isTrue);
    expect(featured.any((v) => v.languageCode == 'zh_CN'), isTrue);
    expect(featured.any((v) => v.languageCode == 'hi_IN'), isTrue);
    expect(featured.any((v) => v.languageCode == 'ja_JP'), isTrue);
    expect(featured.any((v) => v.languageCode == 'th_TH'), isTrue);
    // Sri Lanka KHÔNG phải mã ngôn ngữ; không có giọng si/ta trong Piper.
    expect(featured.any((v) => v.languageCode.startsWith('si')), isFalse);
    expect(PiperVoiceCatalog.all.any((v) => v.languageCode.startsWith('ta')),
        isFalse);
  });

  test('ids are unique and match the verified HuggingFace voices', () {
    final ids = PiperVoiceCatalog.all.map((v) => v.id).toSet();
    expect(ids.length, PiperVoiceCatalog.all.length);
    // Mỗi giọng phải thuộc đúng repo gốc của nó (rhasspy hoặc laonama).
    for (final v in PiperVoiceCatalog.all) {
      if (v.hfRepo == 'rhasspy/piper-voices') {
        expect(_rhasspyVoiceIds.contains(v.id), isTrue,
            reason: 'Model rhasspy không có thật trên piper-voices: ${v.id}');
      } else if (v.hfRepo == 'laonama/viet-pipertts') {
        expect(_laonamaVietVoiceIds.contains(v.id), isTrue,
            reason: 'Model laonama không có thật trong viet-pipertts/vn: ${v.id}');
      } else {
        fail('Repo không được phép trong catalog: ${v.hfRepo}');
      }
    }
    for (final v in PiperVoiceCatalog.all) {
      expect(v.hfOnnxRel.endsWith('.onnx'), isTrue);
      expect(v.hfOnnxUrl,
          startsWith('https://huggingface.co/${v.hfRepo}/resolve/main/'));
      expect(v.hfOnnxUrl, contains(v.hfOnnxRel));
      expect(v.hfJsonUrl.endsWith('.onnx.json'), isTrue);
      expect(v.hfSampleUrl, startsWith('https://huggingface.co/${v.hfRepo}/resolve/main/'));
      expect(v.hfSampleUrl, endsWith('/samples/speaker_0.mp3'));
      expect(PiperVoiceCatalog.byId(v.id), same(v));
    }
  });

  test('every priority language has multiple native voice options', () {
    for (final code in PiperVoiceCatalog.priorityLanguageCodes) {
      final voices = PiperVoiceCatalog.all
          .where((v) => v.languageCode == code)
          .toList();
      if (code == 'ja_JP' || code == 'th_TH') {
        expect(voices.length, greaterThanOrEqualTo(1),
            reason: '$code: Piper chỉ có 1 giọng bản xứ');
      } else {
        expect(voices.length, greaterThanOrEqualTo(3), reason: '$code');
      }
    }
  });

  test('grouping keeps priority order and unavailable languages are honest', () {
    final grouped = PiperVoiceCatalog.groupByLanguage(
      PiperVoiceCatalog.featured(),
      languageCodes: PiperVoiceCatalog.priorityLanguageCodes,
    );
    expect(grouped.keys.toList(), PiperVoiceCatalog.priorityLanguageCodes);
    expect(
      PiperVoiceCatalog.unavailableLanguages.map((v) => v.languageCode),
      containsAll(<String>['my_MM', 'si_LK', 'ta_LK']),
    );
  });

  test('show-more list is non-empty', () {
    expect(PiperVoiceCatalog.more(), isNotEmpty);
  });

  test('PSRC-260: hasNativeVoice/isUnavailable gate the download sheet', () {
    // Ngôn ngữ có model tải thật ⇒ được phép hiển thị như một lựa chọn.
    expect(PiperVoiceCatalog.hasNativeVoice('vi_VN'), isTrue);
    expect(PiperVoiceCatalog.hasNativeVoice('en'), isTrue); // mã ngắn
    expect(PiperVoiceCatalog.hasNativeVoice('en-GB'), isTrue); // dạng gạch ngang

    // Sinhala/Tamil/Burmese: KHÔNG có model ⇒ không được dựng thành lựa chọn.
    expect(PiperVoiceCatalog.hasNativeVoice('si_LK'), isFalse);
    expect(PiperVoiceCatalog.hasNativeVoice('si'), isFalse);
    expect(PiperVoiceCatalog.hasNativeVoice('ta'), isFalse);
    expect(PiperVoiceCatalog.hasNativeVoice('my_MM'), isFalse);

    expect(PiperVoiceCatalog.isUnavailable('si_LK'), isTrue);
    expect(PiperVoiceCatalog.isUnavailable('ta-LK'), isTrue);
    expect(PiperVoiceCatalog.isUnavailable('my_MM'), isTrue);
    expect(PiperVoiceCatalog.isUnavailable('vi_VN'), isFalse);

    // Ngôn ngữ có giọng thật thì KHÔNG bị đánh dấu unavailable — phân biệt
    // "model không tồn tại" với "một lần tải lỗi tạm thời".
    expect(PiperVoiceCatalog.isUnavailable('ko_KR'), isFalse);
    expect(PiperVoiceCatalog.isUnavailable('en_US'), isFalse);

    // Input rỗng/không rõ ⇒ không khẳng định gì (an toàn).
    expect(PiperVoiceCatalog.hasNativeVoice(''), isFalse);
    expect(PiperVoiceCatalog.isUnavailable(''), isFalse);
  });

  test('PSRC-260: no downloadable offer belongs to an unavailable language', () {
    // Bảo đảm catalog không tự mâu thuẫn: không model nào vừa "tải được" vừa
    // thuộc ngôn ngữ đã ghi là "chưa có giọng bản xứ".
    for (final offer in PiperVoiceCatalog.all) {
      expect(
        PiperVoiceCatalog.isUnavailable(offer.languageCode),
        isFalse,
        reason: '${offer.id} thuộc ngôn ngữ đã đánh dấu unavailable',
      );
    }
  });
}
