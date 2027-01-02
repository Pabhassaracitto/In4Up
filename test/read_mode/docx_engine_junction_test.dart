// PLAN-065 Phase 2 S2 — junction DOCX -> TextProvider/Text Studio.
// Fake reader thay engine; parser, sentence split và word analysis là code thật.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:in4up/features/translation/translation_service.dart';
import 'package:in4up/features/tts/tts_service.dart';
import 'package:in4up/features/tts/tts_settings.dart';
import 'package:in4up/features/word_reader/services/word_adapter.dart';
import 'package:in4up/providers/text_provider.dart';
import 'package:in4up_docs/in4up_docs.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

class _FakeTts implements TtsService {
  @override
  String? get error => null;

  @override
  Future<void> stop() async {}

  @override
  Future<void> speak(
    String text, {
    String? language,
    TtsReader? reader,
    bool matchVoiceLanguage = false,
  }) async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> resume() async {}

  @override
  void configure({
    String? language,
    double? speed,
    double? pitch,
    String? voiceId,
    String? fptApiKey,
    String? zaloApiKey,
    bool? autoDetect,
    TtsPriority? priority,
  }) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeWordTextReader implements WordTextReader {
  _FakeWordTextReader(this.result);

  final WordDocumentText? result;
  final paths = <String>[];

  @override
  Future<WordDocumentText?> read(String absolutePath) async {
    paths.add(absolutePath);
    return result;
  }
}

DocReadingBlock _block(String text) => DocReadingBlock.fromJson({
      'text': text,
      'range': {'page': 0, 'start': 0, 'end': text.length},
      'glyphOfChar': <int>[],
    });

WordDocumentText _engineDocument() => WordDocumentText(
      pages: [
        WordPageText(
          plainText: 'plain text from engine',
          readingBlocks: [
            _block('IN4UPMARKER Latin marker'),
            _block('CYRILLIC_MARKER Привет мир'),
            _block('HINDI_MARKER नमस्कार दुनिया'),
            _block('TABLE_ROW_ONE'),
            _block('TABLE_ROW_TWO'),
          ],
        ),
      ],
    );

/// Raw DOCX hợp lệ đủ để bộ trích ZIP/XML cũ đọc được. Dùng ở case reader
/// trả null: nếu junction còn fallback thô, test sẽ thất bại thay vì pass giả.
Uint8List _rawDocxWithFallbackMarker() {
  final archive = Archive();
  void add(String name, String xml) {
    final bytes = utf8.encode(xml);
    archive.addFile(ArchiveFile(name, bytes.length, bytes));
  }

  add(
    '[Content_Types].xml',
    '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
    '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
    '<Default Extension="xml" ContentType="application/xml"/>'
    '<Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>'
    '</Types>',
  );
  add(
    'word/document.xml',
    '<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
    '<w:body><w:p><w:r><w:t>RAW_FALLBACK_MUST_NOT_APPEAR</w:t></w:r></w:p>'
    '</w:body></w:document>',
  );
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory temp;
  late TranslationService translationService;
  setUp(() async {
    temp = await Directory.systemTemp.createTemp('in4up-docx-junction-');
    Hive.init(temp.path);
    await Hive.openBox<dynamic>('settings');
    SharedPreferences.setMockInitialValues(<String, Object>{});
    // TextProvider's cache rehydration uses TranslationService even when no
    // translation is requested. Keep its startup IO out of this file I/O test.
    translationService = TranslationService.forTest();
    TranslationService.debugSetInstance(translationService);
  });

  tearDown(() async {
    TranslationService.debugSetInstance(null);
    translationService.dispose();
    await Hive.close();
    await temp.delete(recursive: true);
  });

  TextProvider providerFor(WordTextReader reader) {
    final provider = TextProvider(
      ttsService: _FakeTts(),
      wordTextReader: reader,
    );
    addTearDown(provider.dispose);
    return provider;
  }

  test('DOCX reading_blocks vào parser/Text Studio sẵn có, path tuyệt đối', () async {
    final reader = _FakeWordTextReader(_engineDocument());
    final provider = providerFor(reader);
    final file = File('${temp.path}/engine.docx')
      ..writeAsBytesSync(<int>[1, 2, 3, 4]);

    expect(await provider.loadTextFile(file.path, title: 'Engine Word'), isTrue);
    expect(reader.paths, hasLength(1));
    expect(p.isAbsolute(reader.paths.single), isTrue);
    expect(reader.paths.single, file.absolute.path);

    final lines = provider.lines.map((line) => line.content).toList();
    for (final marker in [
      'IN4UPMARKER',
      'CYRILLIC_MARKER',
      'HINDI_MARKER',
      'TABLE_ROW_ONE',
      'TABLE_ROW_TWO',
    ]) {
      expect(lines.join('\n'), contains(marker), reason: marker);
    }
    expect(
      lines.where((line) => line.contains('TABLE_ROW_ONE')).length,
      1,
      reason: 'hai hàng bảng không bị gộp thành một dòng',
    );
    expect(lines.where((line) => line.contains('TABLE_ROW_TWO')).length, 1);
    expect(provider.analyzedLines, isNotEmpty);
    expect(provider.currentDocument?.title, 'Engine Word');
    await Future<void>.delayed(Duration.zero);
  });

  test('reader null không fallback về docxToPlainText', () async {
    final reader = _FakeWordTextReader(null);
    final provider = providerFor(reader);
    final file = File('${temp.path}/raw-only.docx')
      ..writeAsBytesSync(_rawDocxWithFallbackMarker());

    expect(await provider.loadTextFile(file.path), isFalse);
    expect(provider.hasLyrics, isFalse);
    expect(provider.fullText, isNot(contains('RAW_FALLBACK_MUST_NOT_APPEAR')));
    expect(reader.paths, [file.absolute.path]);
  });
}
