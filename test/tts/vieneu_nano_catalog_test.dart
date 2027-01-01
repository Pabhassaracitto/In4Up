// test/tts/vieneu_nano_catalog_test.dart
//
// THU-46 / VIENEU-NANO-001 WP1 — adapter danh mục giọng Nano.
// Dùng fixture tổng hợp nhỏ (không phụ thuộc trọng số hay file 2.3 MB).

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up_stt/tts/vieneu_nano_catalog.dart';

List<double> _vec(int n, double base) => List<double>.generate(n, (i) => base + i * 1e-4);

Map<String, Object?> _preset({
  int emb = 192,
  int styleRows = 50,
  int styleCols = 256,
  String gender = 'male',
}) =>
    {
      'gender': gender,
      'description': 'fixture',
      'ref_seconds': 5.0,
      'speaker_emb': _vec(emb, 0.1),
      'style': List.generate(styleRows, (_) => _vec(styleCols, 0.2)),
    };

String _catalog(Map<String, Object?> presets, {String defaultVoice = 'Minh Quân'}) =>
    jsonEncode({
      'meta': {'note': 'fixture'},
      'default_voice': defaultVoice,
      'presets': presets,
    });

void main() {
  mainAdamDefault();
  group('PSRC-VIENEU-NANO — parser danh mục giọng', () {
    test('đọc đúng giọng, mặc định và id namespace nano/', () {
      final cat = parseVieneuNanoCatalog(_catalog({
        'Minh Quân': _preset(),
        'Mỹ Duyên': _preset(gender: 'female'),
      }));
      expect(cat.voices.length, 2);
      expect(cat.rejected, isEmpty);
      expect(cat.defaultVoiceId, 'nano/Minh Quân');
      final v = cat.byId('nano/Mỹ Duyên');
      expect(v, isNotNull);
      expect(v!.gender, 'female');
      expect(v.speakerEmbedding.length, kVieneuNanoEmbeddingSize);
      expect(v.style.length, kVieneuNanoStyleRows);
      expect(v.style.first.length, kVieneuNanoStyleCols);
    });

    test('id đĩa không chứa "/" (sanitizeVieneuVoiceId cấm)', () {
      final cat = parseVieneuNanoCatalog(_catalog({'Minh Quân': _preset()}));
      final disk = cat.voices.single.diskId;
      expect(disk.contains('/'), isFalse);
      expect(disk.startsWith(kVieneuNanoDiskPrefix), isTrue);
    });

    test('namespace Nano tách hẳn Turbo: cùng tên khác id', () {
      final cat = parseVieneuNanoCatalog(_catalog({'Đức Trí': _preset()}, defaultVoice: 'Đức Trí'));
      final id = cat.voices.single.id;
      expect(id, 'nano/Đức Trí');
      expect(id.startsWith('preset_'), isFalse);
      expect(id, isNot('minh_quan_pro'));
    });

    test('bỏ qua giọng sai kích thước, không làm hỏng cả danh mục', () {
      final cat = parseVieneuNanoCatalog(_catalog({
        'Minh Quân': _preset(),
        'Hỏng Emb': _preset(emb: 191),
        'Hỏng Style': _preset(styleRows: 49),
        'Hỏng Cột': _preset(styleCols: 255),
      }));
      expect(cat.voices.map((v) => v.name), ['Minh Quân']);
      expect(cat.rejected.toSet(), {'Hỏng Emb', 'Hỏng Style', 'Hỏng Cột'});
    });

    test('từ chối giá trị không hữu hạn trong vector', () {
      final bad = _preset();
      final emb = List<Object?>.from(bad['speaker_emb']! as List)..[0] = 'NaN';
      bad['speaker_emb'] = emb;
      final cat = parseVieneuNanoCatalog(_catalog({'Minh Quân': _preset(), 'Lỗi': bad}));
      expect(cat.rejected, ['Lỗi']);
    });

    test('ném lỗi khi JSON hỏng, gốc sai, hoặc mặc định không hợp lệ', () {
      expect(() => parseVieneuNanoCatalog('{not json'), throwsA(isA<VieneuNanoCatalogException>()));
      expect(() => parseVieneuNanoCatalog('[]'), throwsA(isA<VieneuNanoCatalogException>()));
      expect(
        () => parseVieneuNanoCatalog(_catalog({'Minh Quân': _preset()}, defaultVoice: 'Không Có')),
        throwsA(isA<VieneuNanoCatalogException>()),
      );
      expect(
        () => parseVieneuNanoCatalog(_catalog({'Hỏng': _preset(emb: 3)})),
        throwsA(isA<VieneuNanoCatalogException>()),
      );
    });
    test('hai tên trùng thư mục trên đĩa: giữ tên đầu, loại tên sau', () {
      final cat = parseVieneuNanoCatalog(_catalog({
        'Minh Quân': _preset(),
        'a/b': _preset(),
        'a_b': _preset(),
      }));
      expect(cat.voices.map((v) => v.name), ['Minh Quân', 'a/b']);
      expect(cat.rejected, ['a_b']);
      expect(cat.voices.map((v) => v.diskId).toSet().length, cat.voices.length);
    });

    test('tên có "/" không lộ "/" trên đĩa nhưng id logic giữ nguyên', () {
      final cat = parseVieneuNanoCatalog(_catalog({'Minh Quân': _preset(), 'x/y': _preset()}));
      final v = cat.byId('nano/x/y')!;
      expect(v.diskId.contains('/'), isFalse);
      expect(v.diskId, startsWith(kVieneuNanoDiskPrefix));
    });

    test('không bao giờ trùng thư mục Turbo (preset_ / minh_quan_pro)', () {
      final cat = parseVieneuNanoCatalog(_catalog({'minh_quan_pro': _preset()}, defaultVoice: 'minh_quan_pro'));
      final disk = cat.voices.single.diskId;
      expect(disk, isNot('minh_quan_pro'));
      expect(disk.startsWith('preset_'), isFalse);
    });

    test('catalog 11 giọng đúng hình dạng contract (không cần trọng số thật)', () {
      final names = [
        'Adam', 'Ái Hân', 'Mỹ Duyên', 'Đức Trí', 'Hữu Quân', 'Xuân Tiên',
        'Mai Anh', 'Trúc Ly', 'Anh Khôi', 'Minh Quân', 'Mạnh Dũng',
      ];
      final cat = parseVieneuNanoCatalog(_catalog({for (final n in names) n: _preset()}, defaultVoice: 'Minh Quân'));
      expect(cat.voices.length, 11);
      expect(cat.rejected, isEmpty);
      expect(cat.defaultVoiceId, 'nano/Minh Quân');
      expect(cat.voices.every((v) => v.id.startsWith(kVieneuNanoIdPrefix)), isTrue);
    });
  });
}

// Mặc định Nano = Adam (owner, THU-46): ghi đè default_voice upstream.
void mainAdamDefault() {
  group('PSRC-VIENEU-NANO — mặc định Adam', () {
    test('preferredDefault ghi đè default_voice upstream', () {
      final cat = parseVieneuNanoCatalog(
        _catalog({'Minh Quân': _preset(), 'Adam': _preset()}),
        preferredDefault: 'Adam',
      );
      expect(cat.defaultVoiceId, 'nano/Adam');
    });

    test('không có preferredDefault thì giữ default_voice upstream', () {
      final cat = parseVieneuNanoCatalog(_catalog({'Minh Quân': _preset(), 'Adam': _preset()}));
      expect(cat.defaultVoiceId, 'nano/Minh Quân');
    });

    test('preferredDefault không có trong catalog thì ném lỗi, không rơi về upstream', () {
      expect(
        () => parseVieneuNanoCatalog(_catalog({'Minh Quân': _preset()}), preferredDefault: 'Adam'),
        throwsA(isA<VieneuNanoCatalogException>()),
      );
    });
  });
}
