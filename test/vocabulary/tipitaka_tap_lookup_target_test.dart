// THƯ-52 (TIPI-TAP-WORDLIST-001) — "chạm MỘT từ" phải cắt đúng từ và biết
// tra ở nguồn nào.
//
// Vì sao test này nằm trong `test/vocabulary/`: đây là job CI ĐANG chạy cả thư
// mục (`vocabulary-form-regressions` → `flutter test test/vocabulary/`), nên
// hành vi được kiểm thật ở mỗi SHA — không phải source-scan.
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/tipitaka/services/tipitaka_lookup_target.dart';

void main() {
  group('tipitakaTapTargetAt — ranh giới từ Unicode', () {
    const pali = 'Evaṁ me sutaṁ: dhammaṁ deseti.';

    test('Pāḷi: giữ nguyên dấu, biên khớp đúng chuỗi hiển thị', () {
      final target = tipitakaTapTargetAt(pali, pali.indexOf('dhammaṁ') + 2)!;
      expect(target.word, 'dhammaṁ');
      expect(pali.substring(target.start, target.end), target.word);
      expect(target.isWholeCluster, isFalse);
    });

    test('chạm ngay SAU từ (dấu câu) vẫn ra từ vừa đọc, không nuốt dấu', () {
      final target = tipitakaTapTargetAt(pali, pali.indexOf(':'))!;
      expect(target.word, 'sutaṁ');
    });

    test('chạm khoảng trắng: ưu tiên từ phía trước, không có thì từ phía sau', () {
      expect(tipitakaTapTargetAt(pali, 4)!.word, 'Evaṁ');
      // khoảng trắng sau dấu ':' ⇒ chỉ còn từ phía sau
      final afterColon = pali.indexOf(':') + 1;
      expect(tipitakaTapTargetAt(pali, afterColon)!.word, 'dhammaṁ');
    });

    test('chạm ở cuối khối chữ (offset = length) vẫn ra từ cuối', () {
      expect(tipitakaTapTargetAt(pali, pali.length)!.word, 'deseti');
    });

    test('dấu nháy và gạch nối NẰM TRONG từ không bị cắt', () {
      expect(tipitakaTapTargetAt("don't stop", 1)!.word, "don't");
      expect(tipitakaTapTargetAt('well-known word', 6)!.word, 'well-known');
    });

    test('tiếng Việt: dấu thanh thuộc về từ', () {
      const vi = 'ngôn ngữ lập trình';
      final target = tipitakaTapTargetAt(vi, vi.indexOf('ngữ') + 1)!;
      expect(target.word, 'ngữ');
      expect(vi.substring(target.start, target.end), 'ngữ');
    });

    test('dấu tổ hợp rời (NFD) không bị tách khỏi chữ gốc', () {
      const nfd = 'a\u0301 b'; // á viết bằng a + U+0301
      final target = tipitakaTapTargetAt(nfd, 0)!;
      expect(target.word, 'a\u0301');
      expect(target.end, 2);
    });

    test('emoji (surrogate pair) không bị cắt giữa chừng', () {
      const text = '🙂dhamma';
      final target = tipitakaTapTargetAt(text, 0)!;
      expect(target.word, 'dhamma');
      expect(target.start, 2, reason: 'biên UTF-16 phải nhảy qua cả cặp surrogate');
    });

    test('chữ Hán: một chạm = một chữ (không nuốt cả câu)', () {
      const han = '佛法僧';
      final target = tipitakaTapTargetAt(han, 1)!;
      expect(target.word, '法');
      expect(target.start, 1);
      expect(target.end, 2);
    });

    test('chữ Thái không khoảng trắng: cả cụm là đơn vị tra', () {
      const thai = 'สวัสดี';
      final target = tipitakaTapTargetAt(thai, 0)!;
      expect(target.word, thai);
      expect(target.isWholeCluster, isTrue);
    });

    test('cụm không khoảng trắng quá dài: lấy cửa sổ quanh điểm chạm', () {
      final thai = 'ก' * 40;
      final target = tipitakaTapTargetAt(thai, 20)!;
      expect(target.length, maxSpacelessClusterRunes);
      expect(thai.substring(target.start, target.end), target.word);
      expect(target.start <= 20 && 20 < target.end, isTrue,
          reason: 'cửa sổ phải chứa điểm chạm');
    });

    test('không có chữ nào quanh điểm chạm ⇒ null (không đoán bừa)', () {
      expect(tipitakaTapTargetAt('', 0), isNull);
      expect(tipitakaTapTargetAt('… — ,', 1), isNull);
      expect(tipitakaTapTargetAt('   ', 1), isNull);
    });

    test('offset ngoài biên được kẹp, không ném lỗi', () {
      expect(tipitakaTapTargetAt(pali, -50)!.word, 'Evaṁ');
      expect(tipitakaTapTargetAt(pali, 9999)!.word, 'deseti');
    });
  });

  group('tipitakaLookupSourceFor — nguồn tra phải nói thật', () {
    test('Pāḷi: DPD khi đã cài', () {
      expect(
        tipitakaLookupSourceFor('pi', dpdInstalled: true),
        TipitakaLookupSource.dpd,
      );
      expect(
        tipitakaLookupSourceFor('pli', dpdInstalled: true, dictionaryInstalled: true),
        TipitakaLookupSource.dpd,
      );
    });

    test('Pāḷi mà chưa cài DPD: dùng bộ từ điển đã cài khai Pāḷi', () {
      expect(
        tipitakaLookupSourceFor('pi', dictionaryInstalled: true),
        TipitakaLookupSource.installedDictionary,
      );
    });

    test('chưa có nguồn nào ⇒ none (UI phải nói rõ, vẫn cho lưu)', () {
      expect(tipitakaLookupSourceFor('pi'), TipitakaLookupSource.none);
      expect(tipitakaLookupSourceFor('vi'), TipitakaLookupSource.none);
    });

    test('bản dịch: dùng bộ từ điển đã cài phù hợp ngôn ngữ', () {
      expect(
        tipitakaLookupSourceFor('vi-VN', dictionaryInstalled: true),
        TipitakaLookupSource.installedDictionary,
      );
    });

    test('ngôn ngữ không xác định ⇒ KHÔNG đoán nguồn', () {
      expect(
        tipitakaLookupSourceFor('', dictionaryInstalled: true),
        TipitakaLookupSource.none,
      );
      expect(
        tipitakaLookupSourceFor('und', dictionaryInstalled: true),
        TipitakaLookupSource.none,
      );
    });
  });

  group('so khớp mã ngôn ngữ', () {
    test('chuẩn hoá dấu gạch và hoa/thường', () {
      expect(normalizeTipitakaLanguage(' MY_MM '), 'my-mm');
      expect(isTipitakaPaliLanguage('PLI'), isTrue);
      expect(isTipitakaPaliLanguage('pi-MM'), isTrue);
      expect(isTipitakaPaliLanguage('vi'), isFalse);
    });

    test('bộ từ điển khai `pi` dùng được cho khối `pi-VN`, không dùng cho `vi`', () {
      expect(tipitakaLanguageMatches('pi', 'pi-VN'), isTrue);
      expect(tipitakaLanguageMatches('pli', 'pi'), isTrue);
      expect(tipitakaLanguageMatches('vi', 'vi-VN'), isTrue);
      expect(tipitakaLanguageMatches('vi', 'en'), isFalse);
      expect(tipitakaLanguageMatches(null, 'vi'), isFalse);
      expect(tipitakaLanguageMatches('', 'vi'), isFalse);
    });
  });
}
