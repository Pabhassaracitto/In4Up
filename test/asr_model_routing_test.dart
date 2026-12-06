// CABIN-ASR-002 — test mapping model/language + routing Online/Offline.
//
// Logic nằm ở `packages/in4up_stt/lib/asr_model_routing.dart` (thuần, không
// I/O) và `lib/features/cabin/services/cabin_asr_plan.dart` (thuần) nên chạy
// được trong `flutter test` không cần thiết bị.
//
// Bối cảnh: cabin từng hardcode 'en' → máy chỉ import model VI luôn bị báo
// “Chưa có model Zipformer cho EN”; và `getAsrModelPaths` từng fallback về
// profile ĐẦU TIÊN (VI) cho mọi ngôn ngữ ⇒ hỏi zh/fr lại ra model VI.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/cabin/services/cabin_asr_plan.dart';
// sherpa_model_manager re-export asr_model_routing (một import là đủ — tránh
// lint unnecessary_import).
import 'package:in4up_stt/sherpa_model_manager.dart';

/// Trạng thái cài đặt giả lập (không chạm đĩa/plugin).
bool Function(String) installedOnly(Set<String> profileIds) =>
    (String id) => profileIds.contains(id);

void main() {
  group('AsrModelRouter — mapping ngôn ngữ ↔ profile', () {
    test('17 profile đã verify (3 gốc + 3 ZIPFORMER-LANG-001 + '
        '11 Zipformer ASR-CATALOG)', () {
      expect(kSherpaAsrProfiles.length, 17);
      final vi = AsrModelRouter.profileForLanguage('vi')!;
      expect(vi.id, 'asr-vi-30M-int8');
      expect(vi.isStreaming, isFalse);

      // Profile chuyên EN vẫn thắng model đa ngữ (hành vi cũ không đổi).
      final en = AsrModelRouter.profileForLanguage('en')!;
      expect(en.id, 'asr-en-20M-streaming-int8');
      expect(en.isStreaming, isTrue);

      final parakeet = AsrModelRouter.parakeetProfile!;
      expect(parakeet.id, kParakeetProfileId);
      expect(parakeet.family, SherpaAsrFamily.parakeet);
      expect(parakeet.isStreaming, isFalse);
      expect(parakeet.languages.length, 25);
      expect(parakeet.isMultilingual, isTrue);
      // Parakeet offline-only: live STT đi đường OfflineRecognizer + VAD.
      expect(parakeet.isOffline, isTrue);

      // ASR-CATALOG: fr/de/es/ko/th/yue có profile Zipformer riêng.
      expect(AsrModelRouter.profileForLanguage('fr')?.id, 'asr-fr-streaming');
      expect(AsrModelRouter.profileForLanguage('de')?.id, 'asr-de-streaming');
      expect(AsrModelRouter.profileForLanguage('es')?.id, 'asr-es-streaming');
      expect(AsrModelRouter.profileForLanguage('ko')?.id, 'asr-ko-streaming');
      expect(AsrModelRouter.profileForLanguage('th')?.id, 'asr-th-offline');
      expect(AsrModelRouter.profileForLanguage('yue')?.id, 'asr-yue-offline');
      // ZIPFORMER-LANG-001 đứng TRƯỚC ASR-CATALOG trong catalog ⇒ thắng
      // khi cùng ngôn ngữ (zh/ja/ru).
      expect(AsrModelRouter.profileForLanguage('zh')?.id, 'asr-zh-small-int8');
      expect(AsrModelRouter.profileForLanguage('ja')?.id, 'asr-ja-en');
      // ru có 3 profile — profileForLanguage trả cái đứng trước trong catalog.
      expect(AsrModelRouter.profileForLanguage('ru')?.id, 'asr-ru-int8');
      expect(AsrModelRouter.profileById('asr-ru-small-offline')?.isStreaming,
          isFalse);
      // Đa ngữ streaming: phần tử ĐẦU 'en' để resolveDefaultLanguage /
      // quick-capture không rơi sang 'ar' khi máy chỉ cài model này.
      final multilang = AsrModelRouter.profileById('asr-multiling-streaming')!;
      expect(multilang.isMultilingual, isTrue);
      expect(multilang.language, 'en');
      expect(multilang.languages,
          containsAll(['en', 'vi', 'zh', 'ja', 'ru', 'th', 'ar', 'id']));
      expect(multilang.isStreaming, isTrue);
    });

    test('ZIPFORMER-LANG-001: thông số asset và ngôn ngữ', () {
      final expected = {
        'asr-zh-small-int8': ('sherpa-onnx-zipformer-ctc-small-zh-int8-2025-07-16.tar.bz2', ['zh'], 51),
        'asr-ru-int8': ('sherpa-onnx-zipformer-ru-int8-2025-04-20.tar.bz2', ['ru'], 61),
        'asr-ja-en': ('sherpa-onnx-zipformer-ja-en-reazonspeech-2025-01-17.tar.bz2', ['ja', 'en'], 438),
      };
      final parakeet = AsrModelRouter.parakeetProfile!.languages.toSet();
      final newLanguages = <String>{};
      for (final entry in expected.entries) {
        final profile = kSherpaAsrProfiles.singleWhere((p) => p.id == entry.key);
        expect(profile.archiveName, entry.value.$1);
        expect(Uri.parse(profile.downloadUrl).pathSegments.last, profile.archiveName);
        expect(profile.languages, entry.value.$2);
        expect(profile.approxSizeMB, entry.value.$3);
        expect(profile.isStreaming, isFalse);
        expect(profile.isLargeDownload, entry.value.$3 >= 300);
        newLanguages.addAll(profile.languages);
      }
      // RU and EN are explicitly requested overlaps with Parakeet; only ZH/JA
      // extend its coverage. A literal disjointness assertion is impossible.
      expect(newLanguages.intersection(parakeet), {'ru', 'en'});
      expect(newLanguages.difference(parakeet), {'zh', 'ja'});
    });

    test('ZIPFORMER-LANG-001: nhận diện đúng tên bundle offline', () {
      for (final id in ['asr-zh-small-int8', 'asr-ru-int8', 'asr-ja-en']) {
        final profile = kSherpaAsrProfiles.singleWhere((p) => p.id == id);
        final stem = profile.archiveName.replaceFirst('.tar.bz2', '');
        expect(SherpaModelManager.matchAsrProfile(isStreaming: false, bundleDir: stem)?.id, id);
      }
      // ZIPFORMER-LANG-001: có profile RU chuyên dụng ⇒ `profileForLanguage('ru')`
      // trả asr-ru-int8 (dedicated thắng multilingual). NHƯNG `resolve()` còn
      // bước ưu tiên "profile chuyên chưa cài mà model ĐA NGỮ đã cài và có
      // ngôn ngữ này ⇒ dùng model đa ngữ" — đúng thiết kế, nên máy đã cài
      // Parakeet vẫn dùng được tiếng Nga ⇒ vẫn ra Parakeet. Giữ nguyên hành vi
      // này (bản gốc của nhánh đúng; assertion 'phải ra asr-ru-int8' của tôi
      // trước đó là SAI vì bỏ qua fallback).
      expect(AsrModelRouter.profileForLanguage('ru')?.id, 'asr-ru-int8');
      final ruSelection = AsrModelRouter.resolve(
        'ru',
        isInstalled: installedOnly({kParakeetProfileId}),
      );
      expect(ruSelection.profile?.id, kParakeetProfileId,
          reason: 'Parakeet đã cài và có tiếng Nga ⇒ dùng được ngay, '
              'không bắt người dùng tải thêm 61MB');
      expect(ruSelection.isInstalled, isTrue);
    });

    test('ngôn ngữ châu Âu chưa có profile riêng → Parakeet', () {
      for (final lang in ['it', 'pl', 'uk']) {
        expect(AsrModelRouter.profileForLanguage(lang)?.id, kParakeetProfileId,
            reason: 'ngôn ngữ $lang phải route về Parakeet');
        expect(AsrModelRouter.isMultilingualOnly(lang), isTrue);
      }
      // ASR-CATALOG: fr/de/es đã có profile Zipformer riêng ⇒ không còn
      // "chỉ model đa ngữ" (giống EN trước đây).
      for (final lang in ['fr', 'de', 'es']) {
        expect(AsrModelRouter.isMultilingualOnly(lang), isFalse,
            reason: 'ngôn ngữ $lang đã có profile chuyên dụng');
      }
      // EN có profile chuyên dụng ⇒ KHÔNG phải "chỉ model đa ngữ".
      expect(AsrModelRouter.isMultilingualOnly('en'), isFalse);
    });

    test('profileForIdOrLanguage: id có dấu "-" vẫn khớp chính xác', () {
      expect(AsrModelRouter.profileForIdOrLanguage('asr-vi-30M-int8')?.id,
          'asr-vi-30M-int8');
      expect(AsrModelRouter.profileForIdOrLanguage(kParakeetProfileId)?.id,
          kParakeetProfileId);
      // ASR-CATALOG: fr có profile Zipformer riêng (không còn route Parakeet).
      expect(AsrModelRouter.profileForIdOrLanguage('fr')?.id, 'asr-fr-streaming');
    });

    test('normalize mã ngôn ngữ có vùng/hoa thường', () {
      expect(AsrModelRouter.normalizeLanguage('en-US'), 'en');
      expect(AsrModelRouter.normalizeLanguage('VI_vn'), 'vi');
      expect(AsrModelRouter.normalizeLanguage(' EN '), 'en');
      expect(AsrModelRouter.normalizeLanguage(''), '');
    });

    test('ngôn ngữ không có profile → null (KHÔNG bịa về profile đầu tiên)', () {
      // hi/pi không có profile Zipformer nào (Parakeet lẫn ASR-CATALOG).
      expect(AsrModelRouter.profileForLanguage('hi'), isNull);
      expect(AsrModelRouter.profileForLanguage('hi-JP'), isNull);
      // ZIPFORMER-LANG-001: profile chuyên đứng TRƯỚC trong catalog thắng.
      expect(AsrModelRouter.profileForLanguage('zh')?.id, 'asr-zh-small-int8');
      expect(AsrModelRouter.profileForLanguage('ja-JP')?.id, 'asr-ja-en');
      expect(AsrModelRouter.profileForLanguage('ru')?.id, 'asr-ru-int8');
      expect(AsrModelRouter.supportsLanguage('vi'), isTrue);
      expect(AsrModelRouter.supportsLanguage('fr'), isTrue);
      // ASR-CATALOG: th đã có asr-th-offline; pi (Pali) vẫn chưa model nào.
      expect(AsrModelRouter.supportsLanguage('th'), isTrue);
      expect(AsrModelRouter.supportsLanguage('pi'), isFalse);
      // 2 Zipformer gốc + 24 ngôn ngữ Parakeet (en trùng) + 7 ngôn ngữ mới
      // của ASR-CATALOG (ko/zh/ja/th/yue/ar/id) = 33 — 3 profile của
      // ZIPFORMER-LANG-001 không thêm ngôn ngữ mới.
      expect(AsrModelRouter.supportedLanguages.length, 33);
      expect(AsrModelRouter.supportedLanguages.take(2), ['vi', 'en']);
      expect(AsrModelRouter.supportedLanguages,
          containsAll(['fr', 'de', 'es', 'ko', 'yue']));
    });

    test('cabin KHÔNG còn hardcode EN: máy đã cài VI → mặc định VI', () {
      final installed = installedOnly({'asr-vi-30M-int8'});
      expect(AsrModelRouter.resolveDefaultLanguage(isInstalled: installed), 'vi');
    });

    test('máy chỉ cài EN streaming → mặc định EN', () {
      final installed = installedOnly({'asr-en-20M-streaming-int8'});
      expect(AsrModelRouter.resolveDefaultLanguage(isInstalled: installed), 'en');
    });

    test('máy chưa cài model nào → fallback VI (mặc định app) — có giải thích', () {
      final installed = installedOnly({});
      expect(AsrModelRouter.resolveDefaultLanguage(isInstalled: installed), 'vi');
      expect(AsrModelRouter.hasAnyInstalled(isInstalled: installed), isFalse);
    });

    test('máy chỉ có VI + user chọn EN → KHÔNG ready, gợi ý VI (không tự dùng)',
        () {
      final installed = installedOnly({'asr-vi-30M-int8'});
      final selection = AsrModelRouter.resolve('en', isInstalled: installed);

      expect(selection.isReady, isFalse);
      expect(selection.issue, AsrModelIssue.profileNotInstalled);
      expect(selection.profile?.id, 'asr-en-20M-streaming-int8');
      expect(selection.hasInstalledFallback, isTrue);
      expect(selection.fallbackLanguage, 'vi');
      // Không được tự đổi ngôn ngữ nhận diện sau lưng user.
      expect(selection.requestedLanguage, 'en');
    });

    test('chọn ngôn ngữ chưa có profile (hi) → noProfileForLanguage', () {
      final installed = installedOnly({'asr-vi-30M-int8'});
      final selection = AsrModelRouter.resolve('hi-IN', isInstalled: installed);
      expect(selection.isReady, isFalse);
      expect(selection.issue, AsrModelIssue.noProfileForLanguage);
      expect(selection.profile, isNull);
      // Model VI không phải là "fallback" cho hi — phải dùng engine Hệ thống.
      expect(selection.hasInstalledFallback, isFalse);
      expect(selection.fallbackLanguage, isNull);
    });

    test('ASR-CATALOG: zh giờ CÓ profile → profileNotInstalled (gợi ý tải)', () {
      final installed = installedOnly({'asr-vi-30M-int8'});
      final selection = AsrModelRouter.resolve('zh-CN', isInstalled: installed);
      expect(selection.isReady, isFalse);
      expect(selection.issue, AsrModelIssue.profileNotInstalled);
      expect(selection.profile?.id, 'asr-zh-small-int8');
      // Vẫn không tự nhận bằng model VI sau lưng user — chỉ gợi ý fallback.
      expect(selection.hasInstalledFallback, isTrue);
      expect(selection.fallbackLanguage, 'vi');
    });

    test('máy chỉ cài Parakeet + chọn DE → ready (dùng model đa ngữ)', () {
      final installed = installedOnly({kParakeetProfileId});
      final selection = AsrModelRouter.resolve('de', isInstalled: installed);
      expect(selection.isReady, isTrue);
      expect(selection.issue, AsrModelIssue.none);
      expect(selection.profile?.id, kParakeetProfileId);
      expect(selection.liveRoute, AsrLiveRoute.simulatedOffline);
      // Cabin vẫn cho bóc băng file/LRC vì Parakeet là model offline.
      expect(selection.profile?.isOffline, isTrue);
    });

    test('chưa cài FR + chọn FR → profileNotInstalled, không mượn VI', () {
      final installed = installedOnly({'asr-vi-30M-int8'});
      final selection = AsrModelRouter.resolve('fr', isInstalled: installed);
      expect(selection.isReady, isFalse);
      expect(selection.issue, AsrModelIssue.profileNotInstalled);
      // ASR-CATALOG: FR có profile Zipformer riêng — báo đúng profile đó
      // (không còn route sang Parakeet, càng không mượn VI).
      expect(selection.profile?.id, 'asr-fr-streaming');
      expect(selection.hasInstalledFallback, isTrue);
      expect(selection.fallbackLanguage, 'vi');
    });

    test('máy có EN streaming + chọn EN → route OnlineRecognizer', () {
      final installed = installedOnly({'asr-en-20M-streaming-int8'});
      final selection = AsrModelRouter.resolve('en', isInstalled: installed);
      expect(selection.isReady, isTrue);
      expect(selection.issue, AsrModelIssue.none);
      expect(selection.liveRoute, AsrLiveRoute.onlineStreaming);
    });

    test('máy có VI offline + chọn VI → route simulated streaming (VAD)', () {
      final installed = installedOnly({'asr-vi-30M-int8'});
      final selection = AsrModelRouter.resolve('vi', isInstalled: installed);
      expect(selection.isReady, isTrue);
      expect(selection.liveRoute, AsrLiveRoute.simulatedOffline);
    });
  });

  group('CabinAsrPlan — kế hoạch STT cabin', () {
    test('engine Hệ thống: không cần model nào', () {
      final plan = planCabinAsr(
        engine: CabinSttEngineType.system,
        language: 'en',
        isInstalled: installedOnly({}),
      );
      expect(plan.canStart, isTrue);
      expect(plan.issue, AsrModelIssue.none);
    });

    test('máy chỉ có VI: engine Offline + ngôn ngữ mặc định VI → start được', () {
      final installed = installedOnly({'asr-vi-30M-int8'});
      final source = defaultCabinSourceLanguage(isInstalled: installed);
      final plan = planCabinAsr(
        engine: CabinSttEngineType.sherpaOffline,
        language: source,
        isInstalled: installed,
      );
      expect(source, 'vi');
      expect(plan.canStart, isTrue);
      expect(plan.hasModel, isTrue);
      expect(plan.liveRoute, AsrLiveRoute.simulatedOffline);
      expect(plan.canTranscribeFiles, isTrue);
    });

    test('máy chỉ có VI: user chọn EN → chặn + fallback VI để hỏi user', () {
      final installed = installedOnly({'asr-vi-30M-int8'});
      final plan = planCabinAsr(
        engine: CabinSttEngineType.sherpaOffline,
        language: 'EN',
        isInstalled: installed,
      );
      expect(plan.canStart, isFalse);
      expect(plan.requestedLanguage, 'en');
      expect(plan.issue, AsrModelIssue.profileNotInstalled);
      expect(plan.fallbackLanguage, 'vi');
      expect(plan.hasModel, isFalse);
    });

    test('model EN streaming KHÔNG dùng cho file/LRC', () {
      final installed = installedOnly({'asr-en-20M-streaming-int8'});
      final plan = planCabinAsr(
        engine: CabinSttEngineType.sherpaOffline,
        language: 'en',
        isInstalled: installed,
      );
      expect(plan.canStart, isTrue);
      expect(plan.liveRoute, AsrLiveRoute.onlineStreaming);
      expect(plan.canTranscribeFiles, isFalse);
    });

    test('ngôn ngữ đích mặc định: VI→EN, EN→VI', () {
      expect(defaultCabinTargetLanguageFor('vi'), 'en');
      expect(defaultCabinTargetLanguageFor('en'), 'vi');
      expect(defaultCabinTargetLanguageFor('zh'), 'vi');
    });
  });

  group('SherpaModelManager — nhận diện model & profile', () {
    test('matchAsrProfile: model streaming chỉ nhận profile EN', () {
      final en = SherpaModelManager.matchAsrProfile(
        isStreaming: true,
        encoderPath: '/models/sherpa-onnx-streaming-zipformer-en-20M/encoder.int8.onnx',
        folderName: 'sherpa-onnx-streaming-zipformer-en-20M-2023-02-17',
      );
      expect(en?.id, 'asr-en-20M-streaming-int8');
    });

    test('streaming không rõ hoặc khác ngôn ngữ không tự nhận là EN', () {
      for (final folder in [
        // Tên KHÔNG khớp archive verify nào của ASR-CATALOG (zh-14M cũ
        // ≠ zh-2025-06-30) ⇒ vẫn phải rơi nhánh thận trọng, không đoán.
        'sherpa-onnx-streaming-zipformer-zh-14M-2023-02-23',
        'unknown-streaming-model',
        'streaming-zipformer-en-zh',
        'streaming-nemo-parakeet-zh',
      ]) {
        final profile = SherpaModelManager.matchAsrProfile(
          isStreaming: true,
          encoderPath: '/models/$folder/encoder.onnx',
          folderName: folder,
        );
        expect(profile, isNull, reason: folder);
      }
      // ASR-CATALOG: đúng TÊN ARCHIVE verify → đúng profile (không đoán
      // theo token ngôn ngữ); tên cũ vẫn không bị nhận nhầm.
      expect(
        SherpaModelManager.matchAsrProfile(
          isStreaming: true,
          encoderPath:
              '/models/sherpa-onnx-streaming-zipformer-fr-2023-04-14/encoder.onnx',
          folderName: 'sherpa-onnx-streaming-zipformer-fr-2023-04-14',
        )?.id,
        'asr-fr-streaming',
      );
      expect(
        SherpaModelManager.matchAsrProfile(
          isStreaming: true,
          encoderPath:
              '/models/sherpa-onnx-streaming-zipformer-zh-2025-06-30/encoder.onnx',
          folderName: 'sherpa-onnx-streaming-zipformer-zh-2025-06-30',
        )?.id,
        'asr-zh-streaming',
      );
      expect(
        SherpaModelManager.matchAsrProfile(
          isStreaming: false,
          encoderPath:
              '/models/sherpa-onnx-zipformer-ja-reazonspeech-2024-08-01/encoder.onnx',
          folderName: 'sherpa-onnx-zipformer-ja-reazonspeech-2024-08-01',
        )?.id,
        'asr-ja-offline',
        reason: 'offline archive verify cũng khớp theo tên',
      );
      expect(
        SherpaModelManager.matchAsrProfile(
          isStreaming: true,
          encoderPath: '/vi/cache/encoder.onnx',
          folderName: 'sherpa-onnx-streaming-zipformer-en-20M',
        )?.id,
        'asr-en-20M-streaming-int8',
        reason: 'tên thư mục cha không được phủ định tên bundle EN',
      );
      expect(
        SherpaModelManager.matchAsrProfile(
          isStreaming: true,
          encoderPath: '/en/cache/encoder.onnx',
          folderName: 'unknown-streaming-model',
        ),
        isNull,
        reason: 'thư mục cha không phải bằng chứng ngôn ngữ model',
      );
    });

    test('không import bundle streaming ZH vào profile EN được chọn', () async {
      final dir = Directory.systemTemp.createTempSync('asr_foreign_');
      try {
        final paths = <String>[];
        for (final name in ['encoder.onnx', 'decoder.onnx', 'joiner.onnx', 'tokens.txt']) {
          final file = File('${dir.path}/$name')
            ..writeAsBytesSync(List<int>.filled(2048, 65));
          paths.add(file.path);
        }
        final result = await SherpaModelManager().importAsrFolderListingResult(
          paths,
          sourceLabel: 'sherpa-onnx-streaming-zipformer-zh-14M-2023-02-23',
          targetProfileId: 'asr-en-20M-streaming-int8',
        );
        expect(result.status, SherpaAsrImportStatus.profileMismatch);
        expect(result.detail, 'streaming-language:zh');
      } finally {
        dir.deleteSync(recursive: true);
      }
    });

    test('matchAsrProfile: streaming tên tiếng Việt → null (app không có '
        'profile VI streaming)', () {
      final profile = SherpaModelManager.matchAsrProfile(
        isStreaming: true,
        encoderPath: '/models/sherpa-onnx-streaming-zipformer-vi-30M/encoder.onnx',
        folderName: 'sherpa-onnx-streaming-zipformer-vi-30M',
      );
      expect(profile, isNull);
    });

    test('matchAsrProfile: model offline lạ → null (không nhét vào EN streaming)',
        () {
      final profile = SherpaModelManager.matchAsrProfile(
        isStreaming: false,
        encoderPath: '/models/whisper-like-zipformer/encoder.onnx',
        folderName: 'model-cua-toi',
      );
      expect(profile, isNull);
    });

    test('matchAsrProfile: VI theo tên thư mục archive đã giải nén', () {
      final vi = SherpaModelManager.matchAsrProfile(
        isStreaming: false,
        encoderPath:
            '/models/sherpa-onnx-zipformer-vi-30M-int8-2026-02-09/encoder.int8.onnx',
        folderName: 'sherpa-onnx-zipformer-vi-30M-int8-2026-02-09',
      );
      expect(vi?.id, 'asr-vi-30M-int8');
    });

    test('detectEncoderKind: metadata quyết định dù thư mục tên "streaming"', () {
      final dir = Directory.systemTemp.createTempSync('asr_kind_');
      try {
        // 1. Tên thư mục nói "streaming" nhưng nội dung là model OFFLINE →
        //    metadata thắng (không đẩy model offline vào nhánh Online).
        final streamingDir =
            Directory('${dir.path}/asr-en-20M-streaming-int8')
              ..createSync(recursive: true);
        final nonStreamingFile = File('${streamingDir.path}/encoder.int8.onnx')
          ..writeAsStringSync(
              'model_type=zipformer2;comment=non-streaming zipformer2');
        expect(
          SherpaModelManager.detectEncoderKind(nonStreamingFile.path),
          SherpaAsrEncoderKind.nonStreaming,
        );
        expect(
          SherpaModelManager.isStreamingEncoderOnnx(nonStreamingFile.path),
          isFalse,
        );

        // 2. Không có metadata, nhưng TÊN đường dẫn nói streaming (đúng cách
        //    k2-fsa đặt tên) → nhận là streaming.
        final namedStreamingDir =
            Directory('${dir.path}/sherpa-onnx-streaming-zipformer-en-20M')
              ..createSync(recursive: true);
        final namedFile = File('${namedStreamingDir.path}/encoder.int8.onnx')
          ..writeAsStringSync('model_type=zipformer2');
        expect(
          SherpaModelManager.detectEncoderKind(namedFile.path),
          SherpaAsrEncoderKind.streaming,
        );

        // 3. Chỉ có `encoder_dims` (bản int8 thật thường vậy — xem
        //    SHERPA-STREAM-001) và tên không gợi ý gì → KHÔNG đoán bừa:
        //    UNKNOWN để engine route theo PROFILE (VI → offline+VAD,
        //    EN → streaming), tránh nạp sai recognizer.
        final dimsOnlyFile = File('${dir.path}/encoder.int8.onnx')
          ..writeAsStringSync(
              'model_type=zipformer2;encoder_dims=192,256;query_head_dims=32');
        expect(
          SherpaModelManager.detectEncoderKind(dimsOnlyFile.path),
          SherpaAsrEncoderKind.unknown,
        );
        expect(
          SherpaModelManager.isStreamingEncoderOnnx(dimsOnlyFile.path),
          isFalse,
        );
      } finally {
        dir.deleteSync(recursive: true);
      }
    });

    test('asrTokensLookVietnamese: tokens.txt UTF-8 có dấu → VI', () {
      final dir = Directory.systemTemp.createTempSync('asr_tokens_');
      try {
        final viTokens = File('${dir.path}/tokens.txt')
          ..writeAsStringSync('việt 1\nnam 2\n');
        final enTokens = File('${dir.path}/en_tokens.txt')
          ..writeAsStringSync('hello 1\nworld 2\n');

        expect(SherpaModelManager.asrTokensLookVietnamese(viTokens.path), isTrue);
        expect(SherpaModelManager.asrTokensLookVietnamese(enTokens.path), isFalse);
        expect(SherpaModelManager.asrTokensLookVietnamese(null), isFalse);
      } finally {
        dir.deleteSync(recursive: true);
      }
    });

    // IMPORT-STT-001: sherpa-onnx-zipformer-vi-30M-int8-2026-02-09 (hynt/
    // Zipformer-30M-RNNT-6000h) có từ vựng VI VIẾT HOA ("RỒI", "CŨNG",
    // "HỖ TRỢ"… — xem docs k2-fsa). Bản cũ chỉ khớp ký tự thường ⇒ import
    // file (path cache file_picker không chứa "vi") bị trả unknownProfile
    // "Không nhận diện được model này".
    test('asrTokensLookVietnamese: từ vựng VI VIẾT HOA (vi-30M-int8-2026) → VI',
        () {
      final dir = Directory.systemTemp.createTempSync('asr_tokens_upper_');
      try {
        final viUpperTokens = File('${dir.path}/tokens.txt')
          ..writeAsStringSync('▁RỒI 100\n▁CŨNG 101\n▁HỖ 102\n▁TRỢ 103\n'
              'G 104\nẠ 105\nO 106\n');
        expect(SherpaModelManager.asrTokensLookVietnamese(viUpperTokens.path),
            isTrue);
      } finally {
        dir.deleteSync(recursive: true);
      }
    });

    test('asrTokensLookVietnamese: file rỗng/garbage → false (không throw)',
        () {
      final dir = Directory.systemTemp.createTempSync('asr_tokens_bad_');
      try {
        final empty = File('${dir.path}/tokens.txt')..writeAsStringSync('');
        final garbage =
            File('${dir.path}/tokens2.txt')..writeAsBytesSync([0, 159, 146, 150]);
        expect(SherpaModelManager.asrTokensLookVietnamese(empty.path), isFalse);
        expect(SherpaModelManager.asrTokensLookVietnamese(garbage.path), isFalse);
      } finally {
        dir.deleteSync(recursive: true);
      }
    });

    // IMPORT-STT-001 (phụ): regex tên cũ có alternative "$" bị escape thành
    // ký tự đô-la literal ⇒ thư mục tên "…-vi" (cuối path) không khớp. Giờ
    // "$" là anchor cuối chuỗi.
    test('matchAsrProfile: folder tên kết thúc "-vi" (cuối path) → VI', () {
      final vi = SherpaModelManager.matchAsrProfile(
        isStreaming: false,
        encoderPath: '/data/user/0/in4up/cache/file_picker/encoder.int8.onnx',
        folderName: '/storage/emulated/0/Download/model-vi',
      );
      expect(vi?.id, 'asr-vi-30M-int8');
    });

    test('matchAsrProfile: path cache file_picker + tokens VI hoa → VI '
        '(không cần tên thư mục)', () {
      final dir = Directory.systemTemp.createTempSync('asr_tokens_pick_');
      try {
        // File picker Android copy về cache — path KHÔNG chứa "vi" và không
        // có metadata ONNX ⇒ bằng chứng duy nhất là tokens.txt.
        final picked = Directory('${dir.path}/picked')..createSync();
        final tokens = File('${picked.path}/tokens.txt')
          ..writeAsStringSync('▁RỒI 100\n▁CŨNG 101\n');
        final vi = SherpaModelManager.matchAsrProfile(
          isStreaming: false,
          encoderPath: '${picked.path}/encoder.int8.onnx',
          tokensPath: tokens.path,
          folderName: picked.path,
        );
        expect(vi?.id, 'asr-vi-30M-int8');
      } finally {
        dir.deleteSync(recursive: true);
      }
    });

    test('matchAsrProfile: bundle Parakeet (tên archive) → profile Parakeet', () {
      final parakeet = SherpaModelManager.matchAsrProfile(
        isStreaming: false,
        encoderPath:
            '/models/sherpa-onnx-nemo-parakeet-tdt-0.6b-v3-int8/encoder.int8.onnx',
        folderName: 'sherpa-onnx-nemo-parakeet-tdt-0.6b-v3-int8',
      );
      expect(parakeet?.id, kParakeetProfileId);
    });

    test('matchAsrProfile: tên file trung tính + ngôn ngữ châu Âu → Parakeet',
        () {
      final parakeet = SherpaModelManager.matchAsrProfile(
        isStreaming: false,
        encoderPath: '/data/user/0/in4up/cache/encoder.int8.onnx',
        folderName: '/storage/emulated/0/Download/parakeet-fr-int8',
      );
      expect(parakeet?.id, kParakeetProfileId);
      // "/data/…" không được khớp token "da" (Đan Mạch) khi tên lá trung tính.
      final unknown = SherpaModelManager.matchAsrProfile(
        isStreaming: false,
        encoderPath: '/data/user/0/in4up/cache/picked/encoder.int8.onnx',
        folderName: '/data/user/0/in4up/cache/picked',
      );
      expect(unknown, isNull);
    });

    test('SherpaAsrInfo: liệt kê ngôn ngữ đã cài (ưu tiên VI)', () {
      const info = SherpaAsrInfo(
        profileStates: {
          'asr-en-20M-streaming-int8': SherpaModelInfo(
            status: SherpaModelStatus.ready,
            localPath: '/data/asr-en',
          ),
        },
      );
      expect(info.installedLanguages, ['en']);
      expect(info.preferredInstalledLanguage, 'en');
      expect(info.isReady('asr-vi-30M-int8'), isFalse);
    });
  });

  // M4U-IMPORT-003 — import bộ Parakeet ĐÚNG (bundle chính thức của k2-fsa)
  // bị app báo "model không khớp profile đã chọn" vì heuristic "tokens.txt có
  // dấu tiếng Việt" khớp vocab Unicode đa ngôn ngữ của tokenizer NVIDIA.
  group('M4U-IMPORT-003 — nhận diện họ NeMo/Parakeet', () {
    /// Vocab tokenizer đa ngôn ngữ (như `tokens.txt` chính thức của
    /// `sherpa-onnx-nemo-parakeet-tdt-0.6b-v3-int8`): ~180 tag ngôn ngữ
    /// `<|xx|>` + bảng chữ Latin mở rộng (`â ê ô ă đ é ý ù ò ì á è à`).
    const multilingualTokens = '<|unk|> 0\n<|vi|> 196\n<|zh|> 52\n<|hi|> 87\n'
        '<|si|> 164\n<|de|> 78\n<|fr|> 71\nâ 8024\nê 8027\nđ 8059\n'
        'ù 8067\nÉ 8070\nò 8075\nì 8076\nÁ 8099\nÈ 8100\nû 8113\n'
        'À 8131\nÝ 8176\nĂ 8164\nÔ 8178\nÂ 8180\nÃ 8181\n';

    test('asrTokensLookVietnamese: vocab đa ngôn ngữ (tag <|xx|>) → false', () {
      final dir = Directory.systemTemp.createTempSync('asr_tokens_multi_');
      try {
        final tokens = File('${dir.path}/tokens.txt')
          ..writeAsStringSync(multilingualTokens);
        expect(
          SherpaModelManager.asrTokensLookVietnamese(tokens.path),
          isFalse,
          reason: 'vocab tokenizer đa ngôn ngữ KHÔNG phải bằng chứng VI',
        );
      } finally {
        dir.deleteSync(recursive: true);
      }
    });

    test('asrTokensLookVietnamese: chữ có dấu dùng chung (é ý đ â ê ô) → false',
        () {
      final dir = Directory.systemTemp.createTempSync('asr_tokens_shared_');
      try {
        final tokens = File('${dir.path}/tokens.txt')
          ..writeAsStringSync('café 10\nživa 11\nüber 12\nmalo 13\n');
        expect(
          SherpaModelManager.asrTokensLookVietnamese(tokens.path),
          isFalse,
          reason: 'dấu dùng chung với ngôn ngữ khác không đủ bằng chứng VI',
        );
      } finally {
        dir.deleteSync(recursive: true);
      }
    });

    test('matchAsrProfile: bundle Parakeet + tokens đa ngôn ngữ → Parakeet',
        () {
      final dir = Directory.systemTemp.createTempSync('asr_parakeet_bundle_');
      try {
        final bundle = Directory('${dir.path}/sherpa-onnx-nemo-parakeet-tdt-0.6b-v3-int8')
          ..createSync();
        final tokens = File('${bundle.path}/tokens.txt')
          ..writeAsStringSync(multilingualTokens);
        final encoder = File('${bundle.path}/encoder.int8.onnx')
          ..writeAsBytesSync(List<int>.filled(2048, 32));

        final profile = SherpaModelManager.matchAsrProfile(
          isStreaming: false,
          encoderPath: encoder.path,
          tokensPath: tokens.path,
          folderName: bundle.path,
        );
        expect(
          profile?.id,
          kParakeetProfileId,
          reason: 'bộ Parakeet đúng phải nhận diện là Parakeet, KHÔNG phải VI',
        );
      } finally {
        dir.deleteSync(recursive: true);
      }
    });

    test('isNeMoTransducerEncoder: metadata ở CUỐI file ONNX → true', () {
      final dir = Directory.systemTemp.createTempSync('asr_nemo_meta_');
      try {
        // Metadata_props của ONNX nằm ở cuối file (protobuf field 14 sau
        // graph) — mô phỏng đúng bố cục: header + metadata ở cuối.
        final encoder = File('${dir.path}/encoder.int8.onnx');
        final head = List<int>.filled(4096, 32);
        const meta = 'model_type EncDecRNNTBPEModel model_author NeMo '
            'feat_dim 128 comment Only the transducer branch is exported';
        encoder.writeAsBytesSync([...head, ...meta.codeUnits]);

        expect(SherpaModelManager.isNeMoTransducerEncoder(encoder.path), isTrue);
        expect(
          SherpaModelManager.detectEncoderKind(encoder.path),
          SherpaAsrEncoderKind.nonStreaming,
          reason: 'transducer NeMo là OFFLINE-only',
        );
      } finally {
        dir.deleteSync(recursive: true);
      }
    });

    test('isNeMoTransducerEncoder: file ONNX thường → false', () {
      final dir = Directory.systemTemp.createTempSync('asr_plain_meta_');
      try {
        final encoder = File('${dir.path}/encoder.int8.onnx')
          ..writeAsBytesSync(List<int>.filled(4096, 32));
        expect(SherpaModelManager.isNeMoTransducerEncoder(encoder.path), isFalse);
      } finally {
        dir.deleteSync(recursive: true);
      }
    });

    test('matchAsrProfile: bundle ĐÃ ĐỔI TÊN + metadata NeMo → Parakeet', () {
      final dir = Directory.systemTemp.createTempSync('asr_nemo_renamed_');
      try {
        final bundle = Directory('${dir.path}/model')..createSync();
        final encoder = File('${bundle.path}/encoder.int8.onnx');
        final head = List<int>.filled(4096, 32);
        const meta = 'model_type EncDecRNNTBPEModel model_author NeMo';
        encoder.writeAsBytesSync([...head, ...meta.codeUnits]);
        // tokens.txt của vocab đa ngôn ngữ (có dấu tiếng Việt "theo tên")
        final tokens = File('${bundle.path}/tokens.txt')
          ..writeAsStringSync(multilingualTokens);

        final profile = SherpaModelManager.matchAsrProfile(
          isStreaming: false,
          encoderPath: encoder.path,
          tokensPath: tokens.path,
          folderName: bundle.path,
        );
        expect(profile?.id, kParakeetProfileId);
      } finally {
        dir.deleteSync(recursive: true);
      }
    });
  });
}
