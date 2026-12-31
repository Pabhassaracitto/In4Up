// lib/features/dictionary/services/dict_skypedia_importer.dart
//
// DICT-SKYPEDIA-001 — adapter cho cơ sở dữ liệu từ điển Anh–Việt Skypedia
// (https://github.com/skypediacode/english-vietnamese-dictionary).
//
// Schema đa bảng (KHÔNG phẳng như dict_entries của app):
//   words (id, word, lang_code)
//   definitions (id, definition, pos, sub_pos, definition_lang)
//   word_definitions (id, word_id, definition_id, example)
//   pronunciations (id, word_id, ipa, region)
//
// Adapter này:
//   * Phát hiện schema Skypedia (4 bảng bắt buộc).
//   * JOIN words → word_definitions → definitions + pronunciations.
//   * Phẳng hoá thành DictEntry: headword + nghĩa ghép (pos + định nghĩa + ví dụ)
//     + IPA (ghép nhiều region).
//   * Giữ Unicode/Pāli, không chạy SQL do nguồn cung cấp.
//   * Chỉ đọc (read-only), không sửa file nguồn.
//
// Dữ kiện nguồn TỰ CÔNG BỐ (CC BY-SA 4.0, ATTRIBUTION.md) — không phải kết
// luận pháp lý. Xác minh giấy phép/ghi công cùng HUB trước khi phân phối.

import 'package:sqflite/sqflite.dart';

import 'dict_database_platform.dart';
import 'dict_db_service.dart';

/// Kết quả dò schema Skypedia trong một file SQLite.
class SkypediaSchemaDetection {
  const SkypediaSchemaDetection({
    required this.isSkypedia,
    this.wordsTable,
    this.definitionsTable,
    this.wordDefinitionsTable,
    this.pronunciationsTable,
  });

  final bool isSkypedia;
  final String? wordsTable;
  final String? definitionsTable;
  final String? wordDefinitionsTable;
  final String? pronunciationsTable;
}

/// Kết quả import từ điển Skypedia.
class DictSkypediaImportResult {
  const DictSkypediaImportResult({
    required this.entryCount,
    this.warning,
  });

  final int entryCount;

  /// Mã máy cho UI: `not_skypedia`, `empty`, `read_failed`.
  final String? warning;

  bool get isSuccess => entryCount > 0;
}

/// Phát hiện schema Skypedia từ danh sách bảng có trong file SQLite.
///
/// Hàm THUẦN: chỉ kiểm tên bảng + cột bắt buộc. Không mở file.
SkypediaSchemaDetection detectSkypediaSchema(
  List<({String name, List<String> columns})> tables,
) {
  // Tìm 4 bảng cần thiết. Tên bảng không phân biệt hoa thường.
  String? findTable(String expected, List<String> requiredColumns) {
    for (final table in tables) {
      if (table.name.toLowerCase() != expected) continue;
      final norm = table.columns.map((c) => c.toLowerCase()).toSet();
      if (requiredColumns.every((col) => norm.contains(col))) {
        return table.name;
      }
    }
    return null;
  }

  final words = findTable('words', ['id', 'word']);
  final definitions = findTable('definitions', ['id', 'definition']);
  final wordDefs = findTable('word_definitions', ['word_id', 'definition_id']);
  final prons = findTable('pronunciations', ['word_id', 'ipa']);

  return SkypediaSchemaDetection(
    isSkypedia: words != null &&
        definitions != null &&
        wordDefs != null &&
        prons != null,
    wordsTable: words,
    definitionsTable: definitions,
    wordDefinitionsTable: wordDefs,
    pronunciationsTable: prons,
  );
}

/// Escape tên bảng/cột cho rawQuery (thay `"` thành `""`).
String _escape(String name) => name.replaceAll('"', '""');

/// Đọc file SQLite nguồn Skypedia (READ-ONLY) và chép entry sang index
/// nội bộ của app (dict_entries).
///
/// Không ghi/sửa file nguồn. Bảng đích do [DictDbService.createDb] tạo —
/// cùng schema với MDX ⇒ phần tra cứu không cần biết nguồn gốc.
Future<DictSkypediaImportResult> importSkypediaDictionary({
  required String sourcePath,
  required String targetDbPath,
  required String dictId,
  void Function(double progress, String message)? onProgress,
}) async {
  ensureDictionaryDatabaseFactory();

  Database? source;
  try {
    source = await openDatabase(sourcePath, readOnly: true);
  } catch (_) {
    return const DictSkypediaImportResult(
      entryCount: 0,
      warning: 'read_failed',
    );
  }

  try {
    // Đọc danh sách bảng + cột.
    final tableRows = await source.rawQuery(
      "SELECT name FROM sqlite_master WHERE type='table' "
      "AND name NOT LIKE 'sqlite_%'",
    );
    final schemas = <({String name, List<String> columns})>[];
    for (final row in tableRows) {
      final name = row['name']?.toString() ?? '';
      if (name.isEmpty) continue;
      final info = await source.rawQuery(
        'PRAGMA table_info("${_escape(name)}")',
      );
      final columns = <String>[
        for (final col in info)
          if (col['name'] != null) col['name'].toString(),
      ];
      if (columns.isEmpty) continue;
      schemas.add((name: name, columns: columns));
    }

    final schema = detectSkypediaSchema(schemas);
    if (!schema.isSkypedia) {
      return const DictSkypediaImportResult(
        entryCount: 0,
        warning: 'not_skypedia',
      );
    }

    final wTable = _escape(schema.wordsTable!);
    final dTable = _escape(schema.definitionsTable!);
    final wdTable = _escape(schema.wordDefinitionsTable!);
    final pTable = _escape(schema.pronunciationsTable!);

    // Phát hiện cột pos trong definitions (có thể thiếu).
    final defColumns =
        schemas.firstWhere((s) => s.name == schema.definitionsTable).columns;
    final hasPos = defColumns.any((c) => c.toLowerCase() == 'pos');
    final hasSubPos = defColumns.any((c) => c.toLowerCase() == 'sub_pos');
    final hasExample = schemas
        .firstWhere((s) => s.name == schema.wordDefinitionsTable)
        .columns
        .any((c) => c.toLowerCase() == 'example');

    // Đếm tổng số từ để tính tiến độ.
    int totalWords = 0;
    try {
      final countRows =
          await source.rawQuery('SELECT COUNT(*) AS c FROM "$wTable"');
      totalWords = (countRows.first['c'] as num?)?.toInt() ?? 0;
    } catch (_) {}

    // Lấy danh sách pronunciation theo word_id (ghép thành chuỗi).
    // Một từ có thể có nhiều IPA (US/UK). Ghép thành "UK: /fəʊn/; US: /foʊn/".
    final pronByWord = <int, String>{};
    try {
      final pronRows = await source.rawQuery(
        'SELECT p."word_id", p."ipa", p."region" '
        'FROM "$pTable" p '
        'WHERE p."ipa" IS NOT NULL AND p."ipa" != \'\'',
      );
      final grouped = <int, List<String>>{};
      for (final row in pronRows) {
        final wordId = (row['word_id'] as num?)?.toInt();
        if (wordId == null) continue;
        final ipa = row['ipa']?.toString() ?? '';
        final region = row['region']?.toString() ?? '';
        if (ipa.isEmpty) continue;
        grouped.putIfAbsent(wordId, () => []).add(
              region.isNotEmpty ? '$region: /$ipa/' : '/$ipa/',
            );
      }
      for (final entry in grouped.entries) {
        pronByWord[entry.key] = entry.value.join('; ');
      }
    } catch (_) {
      // Pronunciation lỗi không chặn import.
    }

    // Đọc từ theo từng đợt (batch).
    const batchSize = 2000;
    var offset = 0;
    var inserted = 0;
    var pending = <Map<String, dynamic>>[];

    Future<void> flush() async {
      if (pending.isEmpty) return;
      await DictDbService.createDb(targetDbPath);
      await DictDbService.insertBatch(targetDbPath, pending);
      inserted += pending.length;
      pending = [];
    }

    while (true) {
      // Lấy từng đợt từ, JOIN với word_definitions + definitions.
      // Dùng subquery + GROUP_CONCAT cho ví dụ nếu có nhiều hơn 1 nghĩa.
      // Mỗi nghĩa = 1 DictEntry (để UI hiện từng nghĩa riêng).
      final posSelect = hasPos ? ', d."pos"' : '';
      final subPosSelect = hasSubPos ? ', d."sub_pos"' : '';
      final exampleSelect = hasExample ? ', wd."example"' : '';

      final rows = await source.rawQuery(
        'SELECT w."word" AS headword, '
        'd."definition" AS definition'
        '$posSelect$subPosSelect$exampleSelect, '
        'w."id" AS word_id '
        'FROM "$wTable" w '
        'JOIN "$wdTable" wd ON wd."word_id" = w."id" '
        'JOIN "$dTable" d ON d."id" = wd."definition_id" '
        'ORDER BY w."word" COLLATE NOCASE, wd."id" '
        'LIMIT $batchSize OFFSET $offset',
      );

      if (rows.isEmpty) break;
      offset += rows.length;

      for (final row in rows) {
        final headword = _cleanStr(row['headword']);
        if (headword.isEmpty) continue;
        var definition = _cleanStr(row['definition']);
        if (definition.isEmpty) definition = '—';

        // Ghép pos + sub_pos thành prefix "(noun)" "(verb, phrasal)"
        final pos = hasPos ? _cleanStr(row['pos']) : '';
        final subPos = hasSubPos ? _cleanStr(row['sub_pos']) : '';
        final posLabel = [pos, subPos]
            .where((s) => s.isNotEmpty)
            .join(', ');
        final example = hasExample ? _cleanStr(row['example']) : '';

        // Build definition text: [pos] definition\nexample (nếu có).
        final parts = <String>[];
        if (posLabel.isNotEmpty) {
          parts.add('<i>$posLabel</i>');
        }
        parts.add(definition);
        if (example.isNotEmpty) {
          parts.add('<br><i>Ex: $example</i>');
        }
        final richDefinition = parts.join(' ');

        // IPA từ cache pronunciations.
        final wordId = (row['word_id'] as num?)?.toInt();
        final phonetic = wordId != null ? pronByWord[wordId] : null;

        pending.add({
          'headword': headword,
          'definition': richDefinition,
          'phonetic': phonetic,
          'audio_path': null,
          'part_of_speech': pos.isNotEmpty ? pos : null,
          'dict_id': dictId,
        });
      }

      if (totalWords > 0) {
        onProgress?.call(
          0.1 + 0.8 * (offset.clamp(0, totalWords) / totalWords),
          'Đang import từ điển…',
        );
      } else {
        onProgress?.call(
          0.1 + 0.8 * (offset.clamp(0, 500000) / 500000),
          'Đang import từ điển…',
        );
      }

      if (pending.length >= batchSize) await flush();
      if (rows.length < batchSize) break;
    }

    await flush();

    if (inserted == 0) {
      try {
        await DictDbService.deleteDb(targetDbPath);
      } catch (_) {}
      return const DictSkypediaImportResult(
        entryCount: 0,
        warning: 'empty',
      );
    }

    return DictSkypediaImportResult(entryCount: inserted);
  } finally {
    try {
      await source.close();
    } catch (_) {}
  }
}

String _cleanStr(Object? value) {
  if (value == null) return '';
  if (value is String) return value.replaceAll('\u0000', ' ').trim();
  return value.toString().trim();
}
