import 'dart:async';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:in4up/features/vocab_image/around_me_capture.dart';
import 'package:in4up/features/vocab_image/around_me_photo.dart';
import 'package:in4up/models/vocab_context.dart';
import 'package:in4up/models/word_entry.dart';
import 'package:in4up/models/vocabulary_type.dart';
import 'package:in4up/providers/vocabulary_provider.dart';
import 'package:in4up/core/language/app_ui_translations.dart';

class MemoryVocabulary extends VocabularyProvider {
  @override
  WordEntry addWithAutoClassify({
    required String text,
    String meaning = '',
    String? phonetic,
    String? phoneticSource,
    VocabContext? context,
    VocabularyType? forceType,
    String language = 'en',
    String? topic,
    String? canonicalText,
    bool applyTypeToExisting = false,
    bool forceIndependent = false,
  }) {
    final entry =
        formIndex.exact(text, language: language) ??
        WordEntry(
          id: 'new-${allWords.length}',
          word: canonicalText ?? text,
          meaning: meaning,
          language: language,
        );
    if (!allWords.contains(entry)) allWords.add(entry);
    if (context != null) entry.addContext(context);
    return entry;
  }

  @override
  void updateImageUrl(String id, String? imageUrl) =>
      findById(id)!.setMediaSlot(1, imageUrl);
  @override
  void updateImageUrl2(String id, String? imageUrl) =>
      findById(id)!.setMediaSlot(2, imageUrl);
}

void main() {
  AroundMeDraft draft({String word = 'kettle', String language = 'en'}) =>
      AroundMeDraft(
        photo: Uint8List.fromList([1, 2, 3]),
        word: word,
        meaning: 'ấm đun nước',
        language: language,
        note: 'in my kitchen',
      );
  test(
    'photo processing rejects invalid/oversized input and keeps bounded context pixels',
    () {
      expect(prepareAroundMePhoto(Uint8List(0)), isNull);
      expect(prepareAroundMePhoto(Uint8List.fromList([1, 2, 3])), isNull);
      expect(prepareAroundMePhoto(Uint8List(12 * 1024 * 1024 + 1)), isNull);
      final image = img.Image(width: 1500, height: 750);
      img.fill(image, color: img.ColorRgb8(20, 40, 60));
      image.exif.imageIfd[0x010F] = 'Private camera';
      final result = prepareAroundMePhoto(
        Uint8List.fromList(img.encodeJpg(image)),
      )!;
      final decoded = img.decodeJpg(result)!;
      expect(decoded.width, 1024);
      expect(decoded.height, 512);
      expect(decoded.exif.imageIfd.containsKey(0x010F), isFalse);
      expect(decoded.getPixel(0, 0).r, closeTo(20, 5));
    },
  );
  test('draft copies photo and validates fields before IO', () async {
    final bytes = Uint8List.fromList([1, 2]);
    final captured = AroundMeDraft(
      photo: bytes,
      word: 'kettle',
      meaning: 'ấm',
      language: 'en',
    );
    bytes[0] = 9;
    expect(captured.photo[0], 1);
    var io = 0;
    final collector = AroundMeCollector(
      lookup: (_, language) => null,
      storePhoto: (_) async {
        io++;
        return 'local.jpg';
      },
      commit: (_, path, existing) => true,
    );
    expect(
      await collector.save(draft(word: 'x'), isCurrent: () => true),
      AroundMeSaveStatus.invalid,
    );
    expect(
      await collector.save(draft(language: 'unknown'), isCurrent: () => true),
      AroundMeSaveStatus.invalid,
    );
    expect(io, 0);
  });
  test(
    'duplicate needs approval, full or ambiguous entries never write',
    () async {
      var existing = const AroundMeExisting('old', 'one.jpg', null);
      var io = 0, commits = 0;
      final collector = AroundMeCollector(
        lookup: (_, language) => existing,
        storePhoto: (_) async {
          io++;
          return 'two.jpg';
        },
        commit: (_, path, previous) {
          commits++;
          return true;
        },
      );
      expect(
        await collector.save(draft(), isCurrent: () => true),
        AroundMeSaveStatus.duplicateNeedsApproval,
      );
      existing = const AroundMeExisting('old', 'one.jpg', 'two.jpg');
      expect(
        await collector.save(
          draft(),
          isCurrent: () => true,
          approvedExistingId: 'old',
        ),
        AroundMeSaveStatus.full,
      );
      existing = const AroundMeExisting(
        'ambiguous',
        null,
        null,
        ambiguous: true,
      );
      expect(
        await collector.save(draft(), isCurrent: () => true),
        AroundMeSaveStatus.ambiguous,
      );
      expect(io, 0);
      expect(commits, 0);
    },
  );
  test('cancel while storing does not create vocabulary', () async {
    final pending = Completer<String?>();
    var current = true;
    var writes = 0;
    final collector = AroundMeCollector(
      lookup: (_, language) => null,
      storePhoto: (_) => pending.future,
      commit: (_, path, existing) {
        writes++;
        return true;
      },
    );
    final result = collector.save(draft(), isCurrent: () => current);
    current = false;
    pending.complete('local.jpg');
    expect(await result, AroundMeSaveStatus.cancelled);
    expect(writes, 0);
  });
  test(
    'concurrent duplicate/media changes and double submit are rejected',
    () async {
      final pending = Completer<String?>();
      AroundMeExisting? existing;
      var writes = 0;
      final collector = AroundMeCollector(
        lookup: (_, language) => existing,
        storePhoto: (_) => pending.future,
        commit: (_, path, old) {
          writes++;
          return true;
        },
      );
      final first = collector.save(draft(), isCurrent: () => true);
      expect(
        await collector.save(draft(), isCurrent: () => true),
        AroundMeSaveStatus.failed,
      );
      existing = const AroundMeExisting('someone-created', null, null);
      pending.complete('local.jpg');
      expect(await first, AroundMeSaveStatus.changed);
      expect(writes, 0);
    },
  );
  test('failed image store preserves vocabulary and can retry', () async {
    var fail = true, writes = 0;
    final collector = AroundMeCollector(
      lookup: (_, language) => null,
      storePhoto: (_) async => fail ? null : 'local.jpg',
      commit: (_, path, existing) {
        writes++;
        return true;
      },
    );
    expect(
      await collector.save(draft(), isCurrent: () => true),
      AroundMeSaveStatus.failed,
    );
    expect(writes, 0);
    fail = false;
    expect(
      await collector.save(draft(), isCurrent: () => true),
      AroundMeSaveStatus.saved,
    );
    expect(writes, 1);
  });
  test(
    'provider adapter adds context/photo without replacing meaning, notes or ratings',
    () async {
      final provider = MemoryVocabulary();
      final old = WordEntry(
        id: 'old',
        word: 'kettle',
        meaning: 'existing meaning',
        language: 'en',
        imageUrl: 'old.jpg',
      );
      old.personalNotes = 'private note';
      final understand = old.understand;
      provider.allWords.add(old);
      final collector = AroundMeCollector.onProvider(
        provider,
        (_) async => 'photo.jpg',
      );
      expect(
        await collector.save(
          draft(),
          isCurrent: () => true,
          approvedExistingId: 'old',
        ),
        AroundMeSaveStatus.saved,
      );
      expect(provider.allWords.length, 1);
      expect(old.imageUrl, 'old.jpg');
      expect(old.imageUrl2, 'photo.jpg');
      expect(old.meaning, 'existing meaning');
      expect(old.personalNotes, 'private note');
      expect(old.understand, understand);
      expect(old.contexts.last.surroundingText, 'in my kitchen');
      expect(old.contexts.last.sourceType, 'manual');
      expect(old.contexts.last.sourceRef, isNull);
      provider.dispose();
    },
  );
  test(
    'language-specific exact matching does not attach photo to a homograph or alias',
    () async {
      final provider = MemoryVocabulary();
      provider.allWords.add(
        WordEntry(id: 'de', word: 'gift', meaning: 'poison', language: 'de'),
      );
      final collector = AroundMeCollector.onProvider(
        provider,
        (_) async => 'photo.jpg',
      );
      expect(collector.lookup('gift', 'en'), isNull);
      expect(
        await collector.save(draft(word: 'gift'), isCurrent: () => true),
        AroundMeSaveStatus.saved,
      );
      expect(provider.allWords.length, 2);
      expect(provider.allWords.first.imageUrl, isNull);
      expect(provider.allWords.last.language, 'en');
      provider.dispose();
    },
  );
  test('new chrome translated for all eight priority locales', () {
    for (final label in [
      'Sưu tầm quanh tôi',
      'Xem lại và lưu từ',
      'Bổ sung vào từ đã có?',
      'Giữ bối cảnh ảnh để dễ nhớ. Chỉ lưu khi bạn xác nhận.',
    ]) {
      for (final locale in [
        'en',
        'hi',
        'zh',
        'zh_TW',
        'si',
        'my',
        'th',
        'ja',
      ]) {
        expect(AppUITranslations.translate(label, locale), isNot(label));
      }
    }
  });
}
