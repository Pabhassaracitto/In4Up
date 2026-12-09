// AI-MODEL-002 — catalog GGUF mở trọng lượng trên nền PSRC-253.
//
// Thuần logic (không mở mạng, không plugin): kiểm tra đủ 8 model tối thiểu,
// khoá duy nhất, license thật, URL ĐÃ kiểm kèm ngày trong comment, guard URL
// chưa xác minh và tính tương đương 100% với `assessAiLocalModelFit` (không
// viết lại công thức RAM, `guaranteedSafe` luôn false).
//
// Đăng ký qua `registerAiLocalModelCatalogTests()` để file chạy độc lập lẫn
// `test/ai_chat/model_copy_cancel_test.dart` (step AI model trong app_analyze)
// đều chạy cùng một bộ assert mà không cần sửa workflow.
//
// Chạy: flutter test test/ai_local_model_catalog_test.dart

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up_ai/in4up_ai.dart';

const int _mib = 1024 * 1024;

const _catalogPath =
    'packages/in4up_ai/lib/src/model/ai_local_model_catalog.dart';

AiLocalModelSpec _unverified({
  String sourceUrl = '',
  String? sourceCheckedOn,
}) =>
    AiLocalModelSpec(
      id: 'test-unverified-q4-k-m',
      displayName: 'Test-Unverified',
      parameterLabel: '1B',
      quant: 'Q4_K_M',
      approxFileMB: 800,
      profile: AiLocalProfile.lite,
      license: 'Apache-2.0',
      fileName: 'test-unverified-Q4_K_M.gguf',
      sourceUrl: sourceUrl,
      sourceCheckedOn: sourceCheckedOn,
    );

void registerAiLocalModelCatalogTests() {
  group('AI-MODEL-002 — AiLocalModelCatalog danh mục', () {
    test('có đủ 8 model tối thiểu, đúng nhóm Lite / Balanced / Full', () {
      final models = AiLocalModelCatalog.models;
      expect(models.length, greaterThanOrEqualTo(8));

      final byName = <String, AiLocalModelSpec>{
        for (final m in models) m.displayName: m,
      };
      const expected = <String, (AiLocalProfile, String, int)>{
        'Qwen2.5-1.5B-Instruct': (AiLocalProfile.lite, '1.5B', 1066),
        'Llama-3.2-1B-Instruct': (AiLocalProfile.lite, '1B', 770),
        'Gemma-2-2B-it': (AiLocalProfile.lite, '2B', 1629),
        'Qwen2.5-3B-Instruct': (AiLocalProfile.balanced, '3B', 2007),
        'Phi-3.5-mini-instruct': (AiLocalProfile.balanced, '3.8B', 2282),
        'Llama-3.2-3B-Instruct': (AiLocalProfile.balanced, '3B', 1926),
        'Qwen2.5-7B-Instruct': (AiLocalProfile.full, '7B', 4466),
        'Mistral-7B-Instruct-v0.3': (AiLocalProfile.full, '7B', 4170),
      };
      for (final e in expected.entries) {
        final spec = byName[e.key];
        expect(spec, isNotNull, reason: 'Thiếu model ${e.key}');
        expect(spec!.profile, e.value.$1, reason: e.key);
        expect(spec.parameterLabel, e.value.$2, reason: e.key);
        expect(spec.approxFileMB, e.value.$3, reason: e.key);
      }

      expect(
        AiLocalModelCatalog.forProfile(AiLocalProfile.lite).length,
        greaterThanOrEqualTo(3),
      );
      expect(
        AiLocalModelCatalog.forProfile(AiLocalProfile.balanced).length,
        greaterThanOrEqualTo(3),
      );
      expect(
        AiLocalModelCatalog.forProfile(AiLocalProfile.full).length,
        greaterThanOrEqualTo(2),
      );
    });

    test('id duy nhất, quant Q4_K_M, metadata đầy đủ, không khoá một vendor',
        () {
      final ids = <String>{};
      final families = <String>{};
      final paramPattern = RegExp(r'^\d+(\.\d+)?B$');
      final idPattern = RegExp(r'^[a-z0-9]+([.-][a-z0-9]+)*$');

      for (final spec in AiLocalModelCatalog.models) {
        expect(idPattern.hasMatch(spec.id), isTrue, reason: spec.id);
        expect(ids.add(spec.id), isTrue, reason: 'Trùng id ${spec.id}');
        expect(AiLocalModelCatalog.byId(spec.id), same(spec));
        expect(spec.quant, 'Q4_K_M', reason: spec.id);
        expect(
          spec.fileName.toLowerCase().endsWith('q4_k_m.gguf'),
          isTrue,
          reason: '${spec.id}: ${spec.fileName}',
        );
        expect(paramPattern.hasMatch(spec.parameterLabel), isTrue,
            reason: '${spec.id}: ${spec.parameterLabel}');
        expect(spec.approxFileMB, greaterThan(0));
        expect(spec.approxFileBytes, spec.approxFileMB * _mib);
        expect(spec.license.trim(), isNotEmpty, reason: spec.id);
        expect(
          AiLocalModelCatalog.forProfile(spec.profile),
          contains(same(spec)),
        );
        families.add(spec.displayName.split(RegExp('[- ]')).first);
      }

      expect(AiLocalModelCatalog.byId('khong-ton-tai'), isNull);
      // Qwen, Llama, Gemma, Phi, Mistral — mở trọng lượng, đa nhà phát hành.
      expect(
        families,
        containsAll(<String>['Qwen2.5', 'Llama', 'Gemma', 'Phi', 'Mistral']),
      );
    });

    test('license phản ánh đúng điều khoản từng dòng (không gộp thành Apache)',
        () {
      final qwen3b = AiLocalModelCatalog.byId('qwen2.5-3b-instruct-q4-k-m')!;
      expect(qwen3b.license, contains('Qwen Research'));
      expect(qwen3b.license.toLowerCase(), isNot(contains('apache')));

      final qwen15 = AiLocalModelCatalog.byId('qwen2.5-1.5b-instruct-q4-k-m')!;
      final qwen7b = AiLocalModelCatalog.byId('qwen2.5-7b-instruct-q4-k-m')!;
      expect(qwen15.license, 'Apache-2.0');
      expect(qwen7b.license, 'Apache-2.0');

      expect(
        AiLocalModelCatalog.byId('phi-3.5-mini-instruct-q4-k-m')!.license,
        'MIT',
      );
      expect(
        AiLocalModelCatalog.byId('gemma-2-2b-it-q4-k-m')!.license,
        contains('Gemma'),
      );
      expect(
        AiLocalModelCatalog.byId('llama-3.2-1b-instruct-q4-k-m')!.license,
        contains('Llama 3.2'),
      );
    });

    test('chỉ Gemma-2-2B-it là mặc định hiện tại', () {
      final defaults = AiLocalModelCatalog.models
          .where((m) => m.isCurrentDefault)
          .toList();
      expect(defaults, hasLength(1));
      expect(defaults.single.displayName, 'Gemma-2-2B-it');
    });

    test('forProfile trả list không growable và không lọc theo RAM máy', () {
      // Catalog là danh mục tĩnh: kể cả model 7B vẫn thuộc `forProfile(full)`
      // để UI hiển thị cùng verdict `tooLarge` thay vì ẩn khỏi máy ít RAM.
      final full = AiLocalModelCatalog.forProfile(AiLocalProfile.full);
      expect(full.map((m) => m.profile).toSet(), {AiLocalProfile.full});
      expect(
        () => full.add(full.first),
        throwsA(isA<UnsupportedError>()),
      );
    });
  });

  group('AI-MODEL-002 — xác minh nguồn & ngày kiểm', () {
    test('mọi URL trong catalog đều https đã kiểm, có ngày lịch hợp lệ', () {
      for (final spec in AiLocalModelCatalog.models) {
        if (spec.sourceUrl.trim().isEmpty) {
          expect(spec.sourceCheckedOn, isNull, reason: spec.id);
          expect(spec.hasVerifiedSource, isFalse, reason: spec.id);
          expect(spec.verifiedSourceUrl, isNull, reason: spec.id);
          continue;
        }
        expect(spec.hasVerifiedSource, isTrue, reason: spec.id);
        expect(spec.verifiedSourceUrl, spec.sourceUrl.trim());
        expect(
          spec.verifiedSourceUrl,
          startsWith('https://huggingface.co/'),
          reason: spec.id,
        );
        expect(spec.sourceCheckedOn, isNotNull, reason: spec.id);
      }
      expect(AiLocalModelCatalog.unverifiedSourceCode, 'chua_xac_minh');
    });

    test('mỗi sourceUrl có comment // Kiểm YYYY-MM-DD trùng sourceCheckedOn',
        () {
      final source = File(_catalogPath).readAsStringSync();
      final blocks = source.split('    AiLocalModelSpec(').skip(1);
      var checkedBlocks = 0;
      for (final block in blocks) {
        final urlMatch = RegExp(
          "sourceUrl:\\s*\\n?\\s*'([^']*)'",
        ).firstMatch(block);
        expect(urlMatch, isNotNull, reason: 'Entry thiếu sourceUrl');
        final url = urlMatch!.group(1)!;
        if (url.isEmpty) {
          expect(block, contains('chưa xác minh'));
          continue;
        }
        final dateMatch = RegExp(
          "sourceCheckedOn:\\s*'(\\d{4}-\\d{2}-\\d{2})'",
        ).firstMatch(block);
        expect(dateMatch, isNotNull, reason: '$url thiếu sourceCheckedOn');
        final date = dateMatch!.group(1)!;
        final beforeUrl = block.substring(0, urlMatch.start);
        expect(
          beforeUrl,
          contains('// Kiểm $date'),
          reason: '$url thiếu comment ngày kiểm khớp $date',
        );
        checkedBlocks++;
      }
      expect(checkedBlocks, greaterThanOrEqualTo(8));
    });

    test('URL rỗng / thiếu ngày / ngày sai lịch / http / query ⇒ null', () {
      expect(_unverified().hasVerifiedSource, isFalse);
      expect(_unverified().verifiedSourceUrl, isNull);
      expect(_unverified(sourceCheckedOn: '2026-12-09').verifiedSourceUrl,
          isNull);

      const url = 'https://huggingface.co/org/model-GGUF';
      // Có URL nhưng chưa có ngày kiểm ⇒ KHÔNG coi là đã xác minh.
      expect(_unverified(sourceUrl: url).hasVerifiedSource, isFalse);
      expect(_unverified(sourceUrl: url).verifiedSourceUrl, isNull);
      expect(
        _unverified(sourceUrl: url, sourceCheckedOn: '09/12/2026')
            .verifiedSourceUrl,
        isNull,
      );
      expect(
        _unverified(sourceUrl: url, sourceCheckedOn: '2026-02-30')
            .verifiedSourceUrl,
        isNull,
        reason: 'DateTime tự tràn 30/02 → đầu tháng 3; phải bị loại',
      );
      expect(
        _unverified(sourceUrl: 'http://huggingface.co/org/model-GGUF',
            sourceCheckedOn: '2026-12-09')
            .verifiedSourceUrl,
        isNull,
      );
      expect(
        _unverified(
          sourceUrl: '$url?download=true',
          sourceCheckedOn: '2026-12-09',
        ).verifiedSourceUrl,
        isNull,
      );
      expect(
        _unverified(sourceUrl: '  $url  ', sourceCheckedOn: '2026-12-09')
            .verifiedSourceUrl,
        url,
      );
    });

    test('file catalog thuần Dart — không Flutter / IO / mạng / tự tải', () {
      final source = File(_catalogPath).readAsStringSync();
      final imports = RegExp(r"^import '([^']+)';", multiLine: true)
          .allMatches(source)
          .map((m) => m.group(1)!)
          .toList();
      expect(imports, ['ai_local_model_fit.dart']);
      expect(source, isNot(contains('package:flutter/')));
      expect(source, isNot(contains('dart:io')));
      expect(source, isNot(contains('package:http')));
      expect(source, isNot(contains('url_launcher')));
      expect(source, isNot(contains('downloadModel(')));
      // Không lưu direct `/resolve/` URL trong catalog: app mở TRANG nguồn để
      // user tự tải, không tự GET file .gguf.
      final urlLiterals = RegExp(r"sourceUrl:\s*\n?\s*'([^']*)'")
          .allMatches(source)
          .map((m) => m.group(1)!);
      for (final url in urlLiterals) {
        expect(url, isNot(contains('/resolve/')));
      }
    });
  });

  group('AI-MODEL-002 — ủy quyền fit cho PSRC-253', () {
    test('assessFit tương đương assessAiLocalModelFit ở mọi tổ hợp đầu vào', () {
      final rams = <int?>[
        null,
        0,
        -_mib,
        2048 * _mib,
        kAiLowRamTotalMiB * _mib - 1,
        kAiLowRamTotalMiB * _mib,
        3072 * _mib,
        kAiMidRamTotalMiB * _mib - 1,
        kAiMidRamTotalMiB * _mib,
        6144 * _mib,
        12288 * _mib,
      ];
      final profiles = <AiLocalProfile?>[null, ...AiLocalProfile.values];
      var cases = 0;

      for (final spec in AiLocalModelCatalog.models) {
        for (final ram in rams) {
          for (final requested in profiles) {
            for (final confirmed in [false, true]) {
              final actual = spec.assessFit(
                totalRamBytes: ram,
                requestedProfile: requested,
                userConfirmedRisk: confirmed,
              );
              final expected = assessAiLocalModelFit(
                modelFileBytes: spec.approxFileBytes,
                totalRamBytes: ram,
                requestedProfile: requested,
                userConfirmedRisk: confirmed,
              );
              final label = '${spec.id} ram=$ram profile=$requested '
                  'confirmed=$confirmed';
              expect(actual.status, expected.status, reason: label);
              expect(actual.reasonCode, expected.reasonCode, reason: label);
              expect(actual.evidence, expected.evidence, reason: label);
              expect(actual.totalRamBytes, expected.totalRamBytes,
                  reason: label);
              expect(actual.modelFileBytes, spec.approxFileBytes,
                  reason: label);
              expect(actual.estimatedPeakBytes, expected.estimatedPeakBytes,
                  reason: label);
              expect(actual.recommendedProfile, expected.recommendedProfile,
                  reason: label);
              expect(actual.isBlocked, expected.isBlocked, reason: label);
              expect(actual.needsConfirmation, expected.needsConfirmation,
                  reason: label);
              expect(actual.guaranteedSafe, isFalse, reason: label);
              cases++;
            }
          }
        }
      }
      expect(cases, greaterThanOrEqualTo(8 * 11 * 4 * 2));
    });

    test('RAM thấp: model vượt trần vẫn tooLarge kể cả khi user xác nhận', () {
      final blockedOn2GiB = AiLocalModelCatalog.models.where(
        (m) => m.approxFileMB > kAiLiteMaxFileMiB,
      );
      expect(
        blockedOn2GiB.map((m) => m.displayName),
        containsAll(<String>[
          'Phi-3.5-mini-instruct',
          'Qwen2.5-7B-Instruct',
          'Mistral-7B-Instruct-v0.3',
        ]),
      );
      for (final spec in blockedOn2GiB) {
        for (final confirmed in [false, true]) {
          final verdict = spec.assessFit(
            totalRamBytes: 2048 * _mib,
            requestedProfile: AiLocalProfile.full,
            userConfirmedRisk: confirmed,
          );
          expect(verdict.status, AiModelFitStatus.tooLarge, reason: spec.id);
          expect(verdict.reasonCode, 'exceeds_measured_ram', reason: spec.id);
          expect(verdict.isBlocked, isTrue, reason: spec.id);
          expect(verdict.recommendedProfile, AiLocalProfile.lite);
          expect(verdict.guaranteedSafe, isFalse);
        }
      }

      // Máy 3 GiB (tầng mid): cả hai 7B vẫn vượt trần cứng 3584 MiB.
      for (final spec in AiLocalModelCatalog.forProfile(AiLocalProfile.full)) {
        final verdict = spec.assessFit(
          totalRamBytes: 3072 * _mib,
          userConfirmedRisk: true,
        );
        expect(verdict.status, AiModelFitStatus.tooLarge, reason: spec.id);
        expect(verdict.recommendedProfile, AiLocalProfile.balanced);
      }
    });

    test('RAM cao: 7B vẫn needsConfirmation, hiện đỉnh ~5.5 / ~5.8 GB', () {
      final mistral =
          AiLocalModelCatalog.byId('mistral-7b-instruct-v0.3-q4-k-m')!;
      final qwen7b = AiLocalModelCatalog.byId('qwen2.5-7b-instruct-q4-k-m')!;

      final m = mistral.assessFit(totalRamBytes: 6144 * _mib);
      final q = qwen7b.assessFit(totalRamBytes: 6144 * _mib);
      for (final v in [m, q]) {
        expect(v.status, AiModelFitStatus.needsConfirmation);
        expect(v.reasonCode, 'large_model');
        expect(v.isBlocked, isFalse);
        expect(v.guaranteedSafe, isFalse);
      }
      expect(formatAiEstimatedPeakGb(m.estimatedPeakBytes!), '5.5');
      expect(formatAiEstimatedPeakGb(q.estimatedPeakBytes!), '5.8');

      // Xác nhận rủi ro chỉ đổi status → fit, KHÔNG bật guaranteedSafe.
      final confirmed = qwen7b.assessFit(
        totalRamBytes: 6144 * _mib,
        userConfirmedRisk: true,
      );
      expect(confirmed.status, AiModelFitStatus.fit);
      expect(confirmed.guaranteedSafe, isFalse);
    });

    test('chưa đo được RAM: không đoán số liệu, model lớn cần xác nhận', () {
      for (final spec in AiLocalModelCatalog.models) {
        final verdict = spec.assessFit();
        expect(verdict.evidence, AiMemoryEvidence.unavailable);
        expect(verdict.totalRamBytes, isNull);
        expect(verdict.recommendedProfile, AiLocalProfile.lite);
        expect(verdict.isBlocked, isFalse);
        expect(verdict.guaranteedSafe, isFalse);
        if (spec.approxFileMB <= kAiLiteMaxFileMiB) {
          expect(verdict.status, AiModelFitStatus.fit, reason: spec.id);
        } else {
          expect(verdict.status, AiModelFitStatus.needsConfirmation,
              reason: spec.id);
          expect(verdict.reasonCode, 'memory_unknown', reason: spec.id);
        }
      }
    });

    test('formatAiEstimatedPeakGb đúng bảng RAM đỉnh từng model', () {
      const expectedGb = <String, String>{
        'qwen2.5-1.5b-instruct-q4-k-m': '1.7',
        'llama-3.2-1b-instruct-q4-k-m': '1.3',
        'gemma-2-2b-it-q4-k-m': '2.4',
        'qwen2.5-3b-instruct-q4-k-m': '2.8',
        'llama-3.2-3b-instruct-q4-k-m': '2.7',
        'phi-3.5-mini-instruct-q4-k-m': '3.2',
        'mistral-7b-instruct-v0.3-q4-k-m': '5.5',
        'qwen2.5-7b-instruct-q4-k-m': '5.8',
      };
      for (final e in expectedGb.entries) {
        final spec = AiLocalModelCatalog.byId(e.key)!;
        final peak = spec.assessFit().estimatedPeakBytes!;
        expect(peak, estimateAiPeakRamBytes(spec.approxFileBytes));
        expect(formatAiEstimatedPeakGb(peak), e.value, reason: e.key);
      }
    });
  });
}

void main() {
  registerAiLocalModelCatalogTests();
}
