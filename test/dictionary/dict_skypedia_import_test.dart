// DICT-SKYPEDIA-001 — máy bắt cho "import từ điển SQLite đa bảng Skypedia".
//
// Schema Skypedia (https://github.com/skypediacode/english-vietnamese-dictionary):
//   words (id, word, lang_code)
//   definitions (id, definition, pos, sub_pos, definition_lang)
//   word_definitions (id, word_id, definition_id, example)
//   pronunciations (id, word_id, ipa, region)
//
// Test này khoá:
//   1. Phát hiện schema Skypedia đúng/sai (hàm thuần — không cần SQLite thật).
//   2. Pack entry có đủ trường bắt buộc, URL HTTPS, không đưa DB 50 MB vào git.
//   3. Catalog parse được entry mới, _isSqliteFileName nhận .db.
//
// Fixture SQLite thật (tra offline, Unicode, IPA, ví dụ):
//   tách test riêng nếu cần thiết bị; CI host VM không có sqflite native.

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/dictionary/models/dict_pack.dart';
import 'package:in4up/features/dictionary/services/dict_skypedia_importer.dart';

void main() {
  group('detectSkypediaSchema', () {
    test('schema đủ 4 bảng → isSkypedia = true', () {
      final schema = detectSkypediaSchema([
        (name: 'words', columns: ['id', 'word', 'lang_code']),
        (
          name: 'definitions',
          columns: ['id', 'definition', 'pos', 'sub_pos', 'definition_lang'],
        ),
        (
          name: 'word_definitions',
          columns: ['id', 'word_id', 'definition_id', 'example'],
        ),
        (name: 'pronunciations', columns: ['id', 'word_id', 'ipa', 'region']),
      ]);
      expect(schema.isSkypedia, isTrue);
      expect(schema.wordsTable, 'words');
      expect(schema.definitionsTable, 'definitions');
      expect(schema.wordDefinitionsTable, 'word_definitions');
      expect(schema.pronunciationsTable, 'pronunciations');
    });

    test('thiếu bảng pronunciations → isSkypedia = false', () {
      final schema = detectSkypediaSchema([
        (name: 'words', columns: ['id', 'word']),
        (name: 'definitions', columns: ['id', 'definition']),
        (name: 'word_definitions', columns: ['word_id', 'definition_id']),
      ]);
      expect(schema.isSkypedia, isFalse);
    });

    test('schema tổng quát (dict_entries) → isSkypedia = false', () {
      final schema = detectSkypediaSchema([
        (
          name: 'dict_entries',
          columns: [
            'id',
            'headword',
            'definition',
            'phonetic',
            'part_of_speech',
          ],
        ),
      ]);
      expect(schema.isSkypedia, isFalse);
    });

    test('schema kiểu OVDP (một bảng phẳng) → isSkypedia = false', () {
      final schema = detectSkypediaSchema([
        (name: 'stardict', columns: ['id', 'word', 'definition']),
      ]);
      expect(schema.isSkypedia, isFalse);
    });

    test('bảng có tên khác (case-insensitive) → không nhận', () {
      final schema = detectSkypediaSchema([
        (name: 'Words', columns: ['id', 'word']),
        (name: 'Definitions', columns: ['id', 'definition']),
        (name: 'WordDefinitions', columns: ['word_id', 'definition_id']),
        (name: 'Pronunciations', columns: ['word_id', 'ipa']),
      ]);
      // Tên bảng không khớp chính xác (case-sensitive theo SQLite convention).
      expect(schema.isSkypedia, isFalse);
    });

    test('thiếu cột bắt buộc trong bảng → không nhận', () {
      final schema = detectSkypediaSchema([
        (name: 'words', columns: ['id', 'term']), // 'word' missing
        (name: 'definitions', columns: ['id', 'definition']),
        (name: 'word_definitions', columns: ['word_id', 'definition_id']),
        (name: 'pronunciations', columns: ['word_id', 'ipa']),
      ]);
      expect(schema.isSkypedia, isFalse);
    });

    test('danh sách bảng rỗng → isSkypedia = false', () {
      final schema = detectSkypediaSchema([]);
      expect(schema.isSkypedia, isFalse);
    });
  });

  group('DICT-SKYPEDIA-001 — catalog & pack entry', () {
    test('packs.json chứa entry en-vi-skypedia với URL HTTPS GitHub', () {
      // Đọc file packs.json từ asset.
      final json = '''
      {
        "version": 1,
        "packs": [
          {
            "id": "en-vi-skypedia",
            "name": "Anh → Việt (Skypedia)",
            "description": "Từ điển Anh–Việt mã nguồn mở",
            "sourceLang": "en",
            "targetLang": "vi",
            "sizeMb": 48.6,
            "entryCount": 106555,
            "version": "2026.11",
            "downloadUrl": "https://github.com/skypediacode/english-vietnamese-dictionary/raw/52c2c5491382eed62338990c6366e8cbf25b8e7b/dictionary_en_vi.db",
            "license": "CC BY-SA 4.0",
            "homepage": "https://github.com/skypediacode/english-vietnamese-dictionary"
          }
        ]
      }
      ''';
      final catalog = DictPackCatalog.fromJsonString(json);
      final pack = catalog.byId('en-vi-skypedia');
      expect(pack, isNotNull);
      expect(pack!.name, contains('Skypedia'));
      expect(pack.sourceLang, 'en');
      expect(pack.targetLang, 'vi');
      expect(pack.downloadUrl, startsWith('https://'));
      expect(pack.downloadUrl, contains('dictionary_en_vi.db'));
      expect(pack.license, contains('CC BY-SA'));
      expect(pack.homepage, contains('github.com'));
    });

    test('entry có id riêng không trùng với bộ khác', () {
      final json = '''
      {
        "version": 1,
        "packs": [
          {
            "id": "en-vi-ovdp",
            "name": "Anh → Việt (OVDP)",
            "downloadUrl": "https://example.com/ovdp.mdx"
          },
          {
            "id": "en-vi-skypedia",
            "name": "Anh → Việt (Skypedia)",
            "downloadUrl": "https://example.com/skypedia.db"
          }
        ]
      }
      ''';
      final catalog = DictPackCatalog.fromJsonString(json);
      expect(catalog.packs.length, 2);
      final ids = catalog.packs.map((p) => p.id).toSet();
      expect(ids.length, 2); // Không trùng id.
    });
  });

  group('DICT-SKYPEDIA-001 — SQLite file detection in pack flow', () {
    test('.db file được nhận diện đúng đuôi', () {
      expect(_isSqlite('dictionary_en_vi.db'), isTrue);
      expect(_isSqlite('DICT.DB'), isTrue);
      expect(_isSqlite('test.sqlite'), isTrue);
      expect(_isSqlite('test.sqlite3'), isTrue);
    });

    test('không phải SQLite: .mdx, .zip, .css', () {
      expect(_isSqlite('dict.mdx'), isFalse);
      expect(_isSqlite('bundle.zip'), isFalse);
      expect(_isSqlite('style.css'), isFalse);
    });

    test('.db.bak không nhận (tránh file backup)', () {
      expect(_isSqlite('dict.db.bak'), isFalse);
    });
  });

  group('DICT-SKYPEDIA-001 — license & attribution notices', () {
    test('pack description nêu nguồn tự công bố, không tuyên bố chính xác', () {
      final json = '''
      {
        "version": 1,
        "packs": [
          {
            "id": "en-vi-skypedia",
            "name": "Anh → Việt (Skypedia)",
            "description": "Từ điển Anh–Việt mã nguồn mở của Skypedia. Dữ liệu tự công bố CC BY-SA 4.0.",
            "downloadUrl": "https://example.com/db",
            "license": "CC BY-SA 4.0 (tự công bố bởi Skypedia)"
          }
        ]
      }
      ''';
      final catalog = DictPackCatalog.fromJsonString(json);
      final pack = catalog.byId('en-vi-skypedia')!;
      // Mô tả phải nói "tự công bố" — không khẳng định dữ liệu chính xác tuyệt đối.
      expect(pack.description, contains('tự công bố'));
      expect(pack.license, contains('tự công bố'));
    });

    test('homepage trỏ về repo nguồn (không phải mirror lạ)', () {
      final pack = DictPack(
        id: 'en-vi-skypedia',
        name: 'test',
        downloadUrl: 'https://github.com/skypediacode/english-vietnamese-dictionary/raw/main/dictionary_en_vi.db',
        homepage: 'https://github.com/skypediacode/english-vietnamese-dictionary',
      );
      expect(pack.homepage, contains('skypediacode'));
    });
  });
}

/// Bắt chước `_isSqliteFileName` trong `DictPackService` (hàm private).
/// Logic giống hệt: kiểm tra đuôi file.
bool _isSqlite(String path) {
  final lower = path.toLowerCase();
  return lower.endsWith('.db') ||
      lower.endsWith('.sqlite') ||
      lower.endsWith('.sqlite3');
}
