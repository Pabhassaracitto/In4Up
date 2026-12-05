import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show WidgetsBinding;
import 'package:hive/hive.dart';

import '../engine/ema_engine.dart' show MasteryVector, kDefaultEmaAlpha;
import '../models/evidence_metadata.dart';
import '../models/learning_state.dart' show SkillDimension;
import '../models/use_sub_test.dart' show UseSubTestType;

/// Kho lưu bền vững, độc lập cho 3 trục Output (`Dùng · Nói · Viết`) theo
/// `WordEntry.id` (`ADR-0015`, `ADR-0016`, `ADR-0018`, `ADR-0025`).
///
/// Bất biến an toàn dữ liệu:
/// 1. KHÔNG sửa đổi JSON hay 3 lịch SM-2 (`understand / listen / read`) của
///    `WordEntry`.
/// 2. Chỉ lưu các trục thực sự có bằng chứng (`hasUseForm`, `hasUseSentence`,
///    `hasSpeak`, `hasWrite`). Trục chưa kiểm tra luôn giữ `false` để
///    `VocabularyMasteryProjection` trả `null` («Chưa đánh giá»), không bịa `0%`.
/// 3. Điểm Output được cập nhật qua đúng công thức EMA bất đối xứng Patch A′
///    của [MasteryVector] kèm [EvidenceMetadata].
class VocabularyOutputStore extends ChangeNotifier {
  static const String boxName = 'vocabulary_output_v1';

  static final VocabularyOutputStore instance = VocabularyOutputStore();

  final Map<String, MasteryVector> _vectors = <String, MasteryVector>{};
  Box<String>? _box;
  Future<void>? _opening;
  bool _loadedFromBox = false;

  VocabularyOutputStore({Map<String, MasteryVector>? seed}) {
    if (seed != null) {
      _vectors.addAll(seed);
    }
  }

  bool get isReady => _box != null && _box!.isOpen;

  /// Mở Hive box lười (lazy) nếu Hive đã được khởi tạo trong tiến trình hiện tại.
  /// Trong các widget test không khởi tạo Hive cho box này, kho vẫn chạy an toàn
  /// trong RAM mà không ném ngoại lệ.
  Future<void> ensureLoaded() {
    if (_loadedFromBox && _box != null && _box!.isOpen) {
      return Future<void>.value();
    }
    if (_opening != null) return _opening!;
    _opening = _openInternal().whenComplete(() {
      _opening = null;
    });
    return _opening!;
  }

  static Future<void> ensureBoxOpen() async {
    if (!Hive.isBoxOpen(boxName)) {
      await Hive.openBox<String>(boxName);
    }
  }

  Future<void> _openInternal() async {
    try {
      if (Hive.isBoxOpen(boxName)) {
        _box = Hive.box<String>(boxName);
      } else {
        final inWidgetTestFakeAsync = Zone.current[#test.decl] != null &&
            WidgetsBinding.instance.runtimeType
                .toString()
                .contains('TestWidgetsFlutterBinding');
        if (inWidgetTestFakeAsync) {
          return;
        }
        _box = await Hive.openBox<String>(boxName);
      }
      _hydrateFromBox(_box!);
      _loadedFromBox = true;
      notifyListeners();
    } catch (error) {
      debugPrint('VocabularyOutputStore: running in-memory ($error)');
    }
  }

  void _hydrateFromBox(Box<String> box) {
    var changed = false;
    for (final dynamic rawKey in box.keys) {
      final key = rawKey.toString();
      final raw = box.get(key);
      if (raw == null || raw.isEmpty) continue;
      final parsed = _decodeVector(raw);
      if (parsed != null && !_vectors.containsKey(key)) {
        _vectors[key] = parsed;
        changed = true;
      }
    }
    if (changed) notifyListeners();
  }

  /// Trả [MasteryVector] nếu mục từ đã có ít nhất một bằng chứng Output;
  /// ngược lại trả `null` để giữ nguyên hợp đồng đỉnh rỗng (`Null-vertex`).
  MasteryVector? vectorFor(String unitId) {
    if (!_loadedFromBox && Hive.isBoxOpen(boxName)) {
      _box = Hive.box<String>(boxName);
      _hydrateFromBox(_box!);
      _loadedFromBox = true;
    }
    final vec = _vectors[unitId];
    if (vec == null || !vec.hasOutputEvidence) return null;
    return vec;
  }

  /// Tổng số từ hiện có ít nhất 1 bằng chứng Output.
  int countWithEvidenceFor(Iterable<String> unitIds) {
    var count = 0;
    for (final id in unitIds) {
      if (vectorFor(id) != null) count++;
    }
    return count;
  }

  /// Ghi nhận bằng chứng trục **Viết** (`WriteScorer`).
  Future<MasteryVector> recordWrite({
    required String unitId,
    required double scoreNor,
    double assistance = 0.0,
    double confidence = 1.0,
    double alpha = kDefaultEmaAlpha,
  }) async {
    final current = _vectors[unitId] ?? MasteryVector.initial;
    final clamped = scoreNor.clamp(0.0, 1.0).toDouble();
    // Khởi tạo trực tiếp bằng điểm thực tế ở lần đầu tiên để phản ánh trung thực
    // năng lực hiện tại (thay vì kéo từ 0.0 với alpha=0.2 làm bài đúng 100% chỉ hiện 20%).
    final next = !current.hasWrite
        ? _withWrite(current, clamped * (clamped >= 0.6 ? (1.0 - assistance * 0.5) : 1.0))
        : current.update(
            dim: SkillDimension.write,
            scoreNor: clamped,
            evidence: EvidenceMetadata(
              assistance: assistance.clamp(0.0, 1.0),
              confidence: confidence.clamp(0.0, 1.0),
              gradedBy: EvidenceMetadata.gradedByOf('local-write', 'v1'),
            ),
            alpha: alpha,
          );
    await _save(unitId, next);
    return next;
  }

  /// Ghi nhận bằng chứng trục **Nói** (`SpeakScorer`).
  Future<MasteryVector> recordSpeak({
    required String unitId,
    required double scoreNor,
    double assistance = 0.0,
    double confidence = 0.85,
    double alpha = kDefaultEmaAlpha,
  }) async {
    final current = _vectors[unitId] ?? MasteryVector.initial;
    final clamped = scoreNor.clamp(0.0, 1.0).toDouble();
    final next = !current.hasSpeak
        ? _withSpeak(current, clamped)
        : current.update(
            dim: SkillDimension.speak,
            scoreNor: clamped,
            evidence: EvidenceMetadata(
              assistance: assistance.clamp(0.0, 1.0),
              confidence: confidence.clamp(0.0, 1.0),
              gradedBy: EvidenceMetadata.gradedByOf('local-stt', 'v1'),
            ),
            alpha: alpha,
          );
    await _save(unitId, next);
    return next;
  }

  /// Ghi nhận bằng chứng trục **Dùng** (`UseClozeEngine` hoặc `UseFormEngine`).
  Future<MasteryVector> recordUse({
    required String unitId,
    required UseSubTestType subTest,
    required double scoreNor,
    double assistance = 0.0,
    double confidence = 1.0,
    double alpha = kDefaultEmaAlpha,
  }) async {
    final current = _vectors[unitId] ?? MasteryVector.initial;
    final clamped = scoreNor.clamp(0.0, 1.0).toDouble();
    final adjustedInitial =
        (clamped * (clamped >= 0.6 ? (1.0 - assistance * 0.5) : 1.0))
            .clamp(0.0, 1.0)
            .toDouble();

    final bool firstForSubTest = subTest == UseSubTestType.inflection
        ? !current.hasUseForm
        : !current.hasUseSentence;

    final MasteryVector next;
    if (firstForSubTest) {
      next = subTest == UseSubTestType.inflection
          ? _withUseForm(current, adjustedInitial)
          : _withUseSentence(current, adjustedInitial);
    } else {
      next = current.updateUse(
        subTest: subTest,
        scoreNor: clamped,
        evidence: EvidenceMetadata(
          assistance: assistance.clamp(0.0, 1.0),
          confidence: confidence.clamp(0.0, 1.0),
          gradedBy: EvidenceMetadata.gradedByOf('local-use', 'v1'),
        ),
        alpha: alpha,
      );
    }
    await _save(unitId, next);
    return next;
  }

  Future<void> clearForWord(String unitId) async {
    final removed = _vectors.remove(unitId);
    try {
      if (_box != null && _box!.isOpen) {
        unawaited(_box!.delete(unitId));
      } else if (Hive.isBoxOpen(boxName)) {
        unawaited(Hive.box<String>(boxName).delete(unitId));
      }
    } catch (error) {
      debugPrint('VocabularyOutputStore.clearForWord error: $error');
    }
    if (removed != null) notifyListeners();
  }

  @visibleForTesting
  void clearMemoryOnly() {
    _vectors.clear();
    _loadedFromBox = false;
    notifyListeners();
  }

  Future<void> _save(String unitId, MasteryVector vector) async {
    _vectors[unitId] = vector;
    notifyListeners();
    try {
      if (_box == null || !_box!.isOpen) {
        if (Hive.isBoxOpen(boxName)) {
          _box = Hive.box<String>(boxName);
        }
      }
      if (_box != null && _box!.isOpen) {
        unawaited(_box!.put(unitId, _encodeVector(vector)));
      }
    } catch (error) {
      debugPrint('VocabularyOutputStore._save error: $error');
    }
  }

  static MasteryVector _withWrite(MasteryVector base, double value) =>
      MasteryVector(
        understanding: base.understanding,
        listening: base.listening,
        reading: base.reading,
        hasUnderstanding: base.hasUnderstanding,
        hasListening: base.hasListening,
        hasReading: base.hasReading,
        speak: base.speak,
        hasSpeak: base.hasSpeak,
        write: value.clamp(0.0, 1.0),
        hasWrite: true,
        useForm: base.useForm,
        hasUseForm: base.hasUseForm,
        useSentence: base.useSentence,
        hasUseSentence: base.hasUseSentence,
      );

  static MasteryVector _withSpeak(MasteryVector base, double value) =>
      MasteryVector(
        understanding: base.understanding,
        listening: base.listening,
        reading: base.reading,
        hasUnderstanding: base.hasUnderstanding,
        hasListening: base.hasListening,
        hasReading: base.hasReading,
        speak: value.clamp(0.0, 1.0),
        hasSpeak: true,
        write: base.write,
        hasWrite: base.hasWrite,
        useForm: base.useForm,
        hasUseForm: base.hasUseForm,
        useSentence: base.useSentence,
        hasUseSentence: base.hasUseSentence,
      );

  static MasteryVector _withUseForm(MasteryVector base, double value) =>
      MasteryVector(
        understanding: base.understanding,
        listening: base.listening,
        reading: base.reading,
        hasUnderstanding: base.hasUnderstanding,
        hasListening: base.hasListening,
        hasReading: base.hasReading,
        speak: base.speak,
        hasSpeak: base.hasSpeak,
        write: base.write,
        hasWrite: base.hasWrite,
        useForm: value.clamp(0.0, 1.0),
        hasUseForm: true,
        useSentence: base.useSentence,
        hasUseSentence: base.hasUseSentence,
      );

  static MasteryVector _withUseSentence(MasteryVector base, double value) =>
      MasteryVector(
        understanding: base.understanding,
        listening: base.listening,
        reading: base.reading,
        hasUnderstanding: base.hasUnderstanding,
        hasListening: base.hasListening,
        hasReading: base.hasReading,
        speak: base.speak,
        hasSpeak: base.hasSpeak,
        write: base.write,
        hasWrite: base.hasWrite,
        useForm: base.useForm,
        hasUseForm: base.hasUseForm,
        useSentence: value.clamp(0.0, 1.0),
        hasUseSentence: true,
      );

  static String _encodeVector(MasteryVector v) => jsonEncode(<String, dynamic>{
        'v': 1,
        'useForm': v.useForm,
        'hasUseForm': v.hasUseForm,
        'useSentence': v.useSentence,
        'hasUseSentence': v.hasUseSentence,
        'speak': v.speak,
        'hasSpeak': v.hasSpeak,
        'write': v.write,
        'hasWrite': v.hasWrite,
      });

  static MasteryVector? _decodeVector(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      double readScore(String key) {
        final num? n = decoded[key] as num?;
        if (n == null || !n.toDouble().isFinite) return 0.0;
        return n.toDouble().clamp(0.0, 1.0);
      }

      return MasteryVector(
        useForm: readScore('useForm'),
        hasUseForm: decoded['hasUseForm'] == true,
        useSentence: readScore('useSentence'),
        hasUseSentence: decoded['hasUseSentence'] == true,
        speak: readScore('speak'),
        hasSpeak: decoded['hasSpeak'] == true,
        write: readScore('write'),
        hasWrite: decoded['hasWrite'] == true,
      );
    } catch (_) {
      return null;
    }
  }
}
