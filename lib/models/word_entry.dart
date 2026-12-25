import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:in4up_core/vocab_level_difficulty.dart';
import 'vocabulary_type.dart';
import 'library_meaning.dart';
export 'library_meaning.dart';
import 'vocab_context.dart';
import 'tipitaka_source_anchor.dart';

// Task 2 / ADR-0001: SkillReviewData tách file riêng, chỉ phụ thuộc
// hàm SM-2 DUY NHẤT. Re-export để mọi nơi import word_entry vẫn dùng được.
import 'skill_review_data.dart';
import '../core/theme/app_colors.dart';
import '../features/vocab_image/vocab_media_type.dart';
export 'skill_review_data.dart';

const double kThreshold = 0.6;

enum Skill { understand, listen, read }

enum MasteryZone {
  blindSpot,
  understandOnly,
  listenOnly,
  readOnly,
  understandListen,
  understandRead,
  listenRead,
  mastered,
}

extension MasteryZoneInfo on MasteryZone {
  String get label {
    switch (this) {
      case MasteryZone.blindSpot:
        return 'Điểm mù';
      case MasteryZone.understandOnly:
        return 'Chỉ Hiểu';
      case MasteryZone.listenOnly:
        return 'Chỉ Nghe';
      case MasteryZone.readOnly:
        return 'Chỉ Đọc';
      case MasteryZone.understandListen:
        return 'Hiểu + Nghe';
      case MasteryZone.understandRead:
        return 'Hiểu + Đọc';
      case MasteryZone.listenRead:
        return 'Nghe + Đọc';
      case MasteryZone.mastered:
        return 'Thành thạo';
    }
  }

  Color get color {
    switch (this) {
      case MasteryZone.blindSpot:
        return const Color(0xFF616161);
      case MasteryZone.understandOnly:
        return const Color(0xFF42A5F5);
      case MasteryZone.listenOnly:
        return const Color(0xFF66BB6A);
      case MasteryZone.readOnly:
        return AppColors.danger;
      case MasteryZone.understandListen:
        return AppColors.jade;
      case MasteryZone.understandRead:
        return const Color(0xFFAB47BC);
      case MasteryZone.listenRead:
        return AppColors.warning;
      case MasteryZone.mastered:
        return AppColors.warning;
    }
  }

  IconData get icon {
    switch (this) {
      case MasteryZone.blindSpot:
        return Icons.visibility_off;
      case MasteryZone.understandOnly:
        return Icons.lightbulb_outline;
      case MasteryZone.listenOnly:
        return Icons.hearing;
      case MasteryZone.readOnly:
        return Icons.auto_stories;
      case MasteryZone.understandListen:
        return Icons.psychology;
      case MasteryZone.understandRead:
        return Icons.school;
      case MasteryZone.listenRead:
        return Icons.record_voice_over;
      case MasteryZone.mastered:
        return Icons.star;
    }
  }

  String get tip {
    switch (this) {
      case MasteryZone.blindSpot:
        return 'Cần học cả 3 chiều: hiểu, nghe, đọc';
      case MasteryZone.understandOnly:
        return 'Biết nghĩa nhưng chưa nghe/đọc được';
      case MasteryZone.listenOnly:
        return 'Nghe được nhưng chưa hiểu nghĩa/đọc được';
      case MasteryZone.readOnly:
        return 'Đọc được nhưng chưa hiểu nghĩa/nghe được';
      case MasteryZone.understandListen:
        return 'Cần luyện ĐỌC thêm';
      case MasteryZone.understandRead:
        return 'Cần luyện NGHE thêm';
      case MasteryZone.listenRead:
        return 'Cần luyện HIỂU NGHĨA thêm';
      case MasteryZone.mastered:
        return 'Tuyệt vời! Đã thông thạo cả 3 chiều';
    }
  }
}

/// ═══════════════════════════════════════════════════════════════
/// WORD ENTRY — 3 chiều SM-2 + Hierarchical Vocabulary
///
/// SkillReviewData (SM-2 cho từng chiều) đã tách sang skill_review_data.dart
/// (Task 2 / ADR-0001) — được import + re-export bên dưới.
/// ═══════════════════════════════════════════════════════════════
class WordEntry {
  final String id;
  String word;
  String meaning;

  /// Additive, attributed pack meanings. Legacy/user [meaning] stays intact.
  List<LibraryMeaning> libraryMeanings;

  /// Readable meanings for the word-list, without repeating the primary text.
  String get displayMeanings {
    final lines = <String>[];
    final primary = meaning.trim();
    if (primary.isNotEmpty && !libraryMeanings.any((m) => m.text.trim() == primary)) {
      lines.add(primary);
    }
    final seen = <String>{};
    for (final m in libraryMeanings) {
      final key = '${m.targetLanguage.toLowerCase()}\u0000${m.text.trim()}';
      if (seen.add(key)) lines.add('${m.targetLanguage.toUpperCase()}: ${m.text}');
    }
    if (lines.isEmpty && primary.isNotEmpty) lines.add(primary);
    return lines.join('\n');
  }

  /// ADR-0085: explicitly confirmed spellings of this entry, not guessed stems.
  /// [word] remains the canonical display form; [id] and review histories stay.
  List<String> surfaceForms;

  /// Optional grammar subtype (NP/VP/PP/...), independent of VocabularyType.
  String? phraseKind;

  /// ADR-0086: user-confirmed sense/POS; never inferred from spelling.
  String? partOfSpeech;
  String? senseLabel;
  /// Stable ID of an explicitly chosen local expression reading.
  String? expressionId;

  /// IPA của từ — invariant: resolver KHÔNG ghi đè khi đã có giá trị.
  String? phonetic;

  /// Chứng minh nguồn IPA (READ-IPA-002): 'mdx' | 'cmu' | 'g2p' | 'user'
  /// | null (không rõ / dữ liệu cũ). Additive — từ cũ không có key này.
  String? phoneticSource;
  String? example;
  String? imageUrl;

  /// VOCAB-MEDIA-003 (ADR-0013) — minh họa THỨ HAI (slot 2), cùng ngữ nghĩa
  /// với [imageUrl]: relative path local (`vocabulary_images/xx.webp`) hoặc
  /// URL http(s). Additive — dữ liệu cũ không có key này ⇒ null, không
  /// migration. Không bao giờ nhồi 2 path vào một chuỗi: mọi nơi đọc
  /// `imageUrl` (slot 1 = ảnh chính) vẫn hoạt động nguyên như cũ.
  String? imageUrl2;

  /// PLAN-043 (ADR-0023) — móc nối tới Nút Khái niệm đa ngữ
  /// (`ConceptNode.id`). Additive: dữ liệu cũ không có key ⇒ null và entry
  /// hành xử nguyên như trước; chỉ ghi vào JSON khi khác null/rỗng.
  /// SM-2 vẫn nằm ở entry này — khái niệm không giữ điểm.
  String? conceptId;

  List<String> tags;

  // ── 3 chiều kỹ năng với SM-2 riêng ──
  SkillReviewData understandData;
  SkillReviewData listenData;
  SkillReviewData readData;

  DateTime lastReviewed;
  DateTime createdAt;
  DateTime updatedAt;

  // ── ★ MỚI: Hierarchical fields ──
  VocabularyType vocabType;
  List<VocabContext> contexts;

  /// Durable links back to Tipiṭaka; generic contexts alone cannot preserve
  /// segment IDs, source keys, and selected-text offsets losslessly.
  List<TipitakaSourceAnchor> tipitakaAnchors;
  List<TipitakaContextSnapshot> tipitakaContexts;

  List<String> parentIds;
  List<String> childIds;
  String? personalNotes;
  DifficultyLevel? userDifficulty;
  bool isUnborn;

  /// PLAN-054 (ADR-0048) — mốc người dùng đánh dấu «✓ Đã thuộc / Xong không ôn»
  /// từ Widget màn hình chính. Additive: dữ liệu cũ không có key ⇒ null.
  /// Khi khác null, từ được ẩn khỏi hàng đợi nhắc ôn tự động (`isDue = false`)
  /// nhưng không xoá từ và không giả mạo điểm `listenData`.
  DateTime? widgetRetiredAt;

  /// PLAN-054 (ADR-0048) — số lần từ được tiếp xúc qua cơ chế «Từ Đập Vào Mắt»
  /// (chỉ đếm tiếp xúc thị giác, không tự nâng điểm SM-2).
  int glanceCount;

  bool get isRetiredFromWidget => widgetRetiredAt != null;

  // ── ★ MỚI: Ma trận Ngôn ngữ và Chủ đề ──
  /// Ngôn ngữ chính (giữ cho tương thích; `languages.first` đồng bộ với nó).
  String language;

  /// Tất cả ngôn ngữ entry thuộc về (đầu danh sách = chính).
  /// Xóa 1 ngôn ngữ chỉ gỡ tag — word + context vẫn giữ nguyên.
  List<String> languages;

  /// Tất cả chủ đề entry thuộc về (đầu danh sách = chính).
  /// Xóa 1 chủ đề chỉ gỡ tag — word + context vẫn giữ nguyên.
  List<String> topics;

  /// Chủ đề chính (tương thích với field `topic` cũ).
  String? get topic => topics.isEmpty ? null : topics.first;

  set topic(String? value) {
    final v = (value ?? '').trim();
    final rest = topics.length > 1 ? topics.sublist(1) : const <String>[];
    topics = v.isEmpty ? rest : [v, ...rest];
    updatedAt = DateTime.now();
  }

  void addTopic(String value) {
    final v = value.trim();
    if (v.isEmpty || topics.contains(v)) return;
    topics.add(v);
    updatedAt = DateTime.now();
  }

  void removeTopic(String value) {
    if (topics.remove(value)) updatedAt = DateTime.now();
  }

  void setTopics(Iterable<String> values) {
    final next = values
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .toSet()
        .toList();
    topics = next;
    updatedAt = DateTime.now();
  }

  void addLanguage(String value) {
    final v = value.trim();
    if (v.isEmpty || languages.contains(v)) return;
    languages.add(v);
    if (language.trim().isEmpty) language = v;
    updatedAt = DateTime.now();
  }

  void removeLanguage(String value) {
    if (!languages.remove(value)) return;
    if (language == value) {
      language = languages.isEmpty ? 'en' : languages.first;
    }
    updatedAt = DateTime.now();
  }

  void setLanguages(Iterable<String> values) {
    final next = values
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .toSet()
        .toList();
    languages = next;
    language = next.isEmpty ? 'en' : next.first;
    updatedAt = DateTime.now();
  }

  WordEntry({
    required this.id,
    required this.word,
    required this.meaning,
    List<LibraryMeaning>? libraryMeanings,
    List<String>? surfaceForms,
    this.phraseKind,
    this.partOfSpeech,
    this.senseLabel,
    this.expressionId,
    this.phonetic,
    this.phoneticSource,
    this.example,
    this.imageUrl,
    this.imageUrl2,
    this.conceptId,
    List<String>? tags,
    double understand = 0.0,
    double listen = 0.0,
    double read = 0.0,
    SkillReviewData? understandData,
    SkillReviewData? listenData,
    SkillReviewData? readData,
    DateTime? lastReviewed,
    DateTime? createdAt,
    DateTime? updatedAt,
    VocabularyType? vocabType,
    List<VocabContext>? contexts,
    List<TipitakaSourceAnchor>? tipitakaAnchors,
    List<TipitakaContextSnapshot>? tipitakaContexts,
    List<String>? parentIds,
    List<String>? childIds,
    this.personalNotes,
    this.userDifficulty,
    this.isUnborn = false,
    this.widgetRetiredAt,
    this.glanceCount = 0,
    String language = 'en',
    List<String>? languages,
    List<String>? topics,
    String? topic,
  })  : libraryMeanings = List.of(libraryMeanings ?? const <LibraryMeaning>[]),
        surfaceForms = List.of(surfaceForms ?? const <String>[]),
        tags = tags ?? [],
        understandData = understandData ?? SkillReviewData(score: understand),
        listenData = listenData ?? SkillReviewData(score: listen),
        readData = readData ?? SkillReviewData(score: read),
        lastReviewed = lastReviewed ?? DateTime.now(),
        createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? createdAt ?? DateTime.now(),
        vocabType = vocabType ?? VocabularyType.word,
        contexts = contexts ?? [],
        tipitakaAnchors = tipitakaAnchors ?? [],
        tipitakaContexts = tipitakaContexts ?? [],
        parentIds = parentIds ?? [],
        childIds = childIds ?? [],
        language = language,
        topics = topics ??
            (topic != null && topic.trim().isNotEmpty
                ? [topic.trim()]
                : <String>[]),
        languages = languages ?? [language];

  // ═══════════════════════════════════════
  // SKILL SCORE GETTERS
  // ═══════════════════════════════════════

  double get understand => understandData.score;
  set understand(double v) => understandData.score = v.clamp(0.0, 1.0);

  double get listen => listenData.score;
  set listen(double v) => listenData.score = v.clamp(0.0, 1.0);

  double get read => readData.score;
  set read(double v) => readData.score = v.clamp(0.0, 1.0);

  double get mastery => (understand + listen + read) / 3.0;

  bool get _u => understand >= kThreshold;
  bool get _l => listen >= kThreshold;
  bool get _r => read >= kThreshold;

  MasteryZone get zone {
    if (_u && _l && _r) return MasteryZone.mastered;
    if (_u && _l) return MasteryZone.understandListen;
    if (_u && _r) return MasteryZone.understandRead;
    if (_l && _r) return MasteryZone.listenRead;
    if (_u) return MasteryZone.understandOnly;
    if (_l) return MasteryZone.listenOnly;
    if (_r) return MasteryZone.readOnly;
    return MasteryZone.blindSpot;
  }

  Skill get weakestSkill {
    if (understand <= listen && understand <= read) return Skill.understand;
    if (listen <= read) return Skill.listen;
    return Skill.read;
  }

  // ═══════════════════════════════════════
  // SM-2 PER SKILL
  // ═══════════════════════════════════════

  SkillReviewData getSkillData(Skill skill) {
    switch (skill) {
      case Skill.understand:
        return understandData;
      case Skill.listen:
        return listenData;
      case Skill.read:
        return readData;
    }
  }

  bool isSkillDue(Skill skill) => getSkillData(skill).isDue;
  int skillDaysUntilDue(Skill skill) => getSkillData(skill).daysUntilDue;

  bool get hasAnyDue =>
      understandData.isDue || listenData.isDue || readData.isDue;

  List<Skill> get dueSkills {
    final list = <Skill>[];
    if (understandData.isDue) list.add(Skill.understand);
    if (listenData.isDue) list.add(Skill.listen);
    if (readData.isDue) list.add(Skill.read);
    return list;
  }

  bool get isDue => !isRetiredFromWidget && hasAnyDue;

  int get daysUntilDue {
    final days = [
      understandData.daysUntilDue,
      listenData.daysUntilDue,
      readData.daysUntilDue,
    ];
    return days.reduce((a, b) => a < b ? a : b);
  }

  int get totalReviews =>
      understandData.totalReviews +
      listenData.totalReviews +
      readData.totalReviews;

  int get correctReviews =>
      understandData.correctReviews +
      listenData.correctReviews +
      readData.correctReviews;

  double get accuracy => totalReviews > 0 ? correctReviews / totalReviews : 0;

  int get interval => [
        understandData.interval,
        listenData.interval,
        readData.interval,
      ].reduce((a, b) => a > b ? a : b);

  double get easeFactor =>
      (understandData.easeFactor +
          listenData.easeFactor +
          readData.easeFactor) /
      3;

  int get repetitions => [
        understandData.repetitions,
        listenData.repetitions,
        readData.repetitions,
      ].reduce((a, b) => a < b ? a : b);

  DateTime? get nextReview {
    final dates = [
      understandData.nextReview,
      listenData.nextReview,
      readData.nextReview,
    ].whereType<DateTime>().toList();
    if (dates.isEmpty) return null;
    return dates.reduce((a, b) => a.isBefore(b) ? a : b);
  }

  // ═══════════════════════════════════════
  // MEDIA SLOTS (VOCAB-MEDIA-003 / ADR-0013) — 1 hoặc 2 ảnh mỗi từ
  // ═══════════════════════════════════════

  /// Danh sách media hợp lệ (slot 1 trước, slot 2 sau), lọc null/rỗng.
  /// Dùng cho chỗ cần duyệt cả 2 ảnh (màn chi tiết, mặt sau thẻ).
  List<String> get mediaPaths {
    final out = <String>[];
    for (final p in [imageUrl, imageUrl2]) {
      final t = (p ?? '').trim();
      if (t.isNotEmpty) out.add(t);
    }
    return out;
  }

  /// true khi từ đang có ảnh/animation thứ hai (slot 2).
  bool get hasSecondaryMedia => (imageUrl2 ?? '').trim().isNotEmpty;

  /// Đặt media vào slot (1 = ảnh chính, 2 = ảnh phụ).
  ///
  /// Quy tắc xoá (nghiệm thu ADR-0013 — không mất dữ liệu): xoá slot 1 khi
  /// đang có slot 2 ⇒ slot 2 LÊN THAY (promote); xoá slot 2 chỉ xoá slot 2.
  /// Slot khác 1/2 → bỏ qua (no-op). Chuỗi trắng coi như xoá.
  void setMediaSlot(int slot, String? path) {
    // VOCAB-SAVE-AUDIT-001 (THƯ-29): chốt hợp đồng lưu trữ ngay tại cổng ghi
    // duy nhất — CHỈ đường dẫn đối chiếu được với thư mục documents THỰC
    // TẾ của app này (AppDocumentsProof, xem normalizeStoredMediaPath) mới
    // rút còn `vocabulary_images/<file>`; mọi đường dẫn không chứng minh
    // được giữ nguyên. URL/relative giữ nguyên; chuỗi trắng vẫn là "xoá".
    final value = normalizeStoredMediaPath(path);
    if (slot == 1) {
      if (value.isEmpty) {
        final secondary = (imageUrl2 ?? '').trim();
        imageUrl = secondary.isEmpty ? null : secondary;
        imageUrl2 = null;
      } else {
        imageUrl = value;
      }
    } else if (slot == 2) {
      imageUrl2 = value.isEmpty ? null : value;
    }
  }

  /// Hoán đổi slot 1 ↔ slot 2 ("Đặt làm ảnh chính").
  ///
  /// No-op khi slot 2 trống — giữ invariant: nếu slot 2 có giá trị thì slot 1
  /// luôn có giá trị (slot 1 không bao giờ để trống trong khi slot 2 có ảnh).
  void swapMediaSlots() {
    if (!hasSecondaryMedia) return;
    final primary = imageUrl;
    imageUrl = imageUrl2;
    imageUrl2 = primary;
  }

  // ═══════════════════════════════════════
  // HIERARCHICAL GETTERS
  // ═══════════════════════════════════════

  int get encounterCount => contexts.length;
  bool get isRoot => parentIds.isEmpty;
  bool get hasChildren => childIds.isNotEmpty;
  bool get hasParents => parentIds.isNotEmpty;

  Set<String> get sourceFiles => contexts
      .where((c) => c.sourceName != null)
      .map((c) => c.sourceName!)
      .toSet();

  TipitakaSourceAnchor? get latestTipitakaAnchor =>
      tipitakaAnchors.isEmpty ? null : tipitakaAnchors.last;

  TipitakaContextSnapshot? get latestTipitakaContext =>
      tipitakaContexts.isEmpty ? null : tipitakaContexts.last;

  VocabContext? get latestContext {
    if (contexts.isEmpty) return null;
    final sorted = List<VocabContext>.from(contexts)
      ..sort((a, b) => b.encounteredAt.compareTo(a.encounteredAt));
    return sorted.first;
  }

  void addContext(VocabContext ctx) {
    final existingIndex = contexts.indexWhere((c) => c.isLikelyDuplicateOf(ctx));
    if (existingIndex >= 0) {
      contexts[existingIndex] = contexts[existingIndex].mergeWith(ctx);
      updatedAt = DateTime.now();
      return;
    }

    contexts.add(ctx);
    updatedAt = DateTime.now();
  }

  void addTipitakaContext(
    TipitakaSourceAnchor anchor,
    TipitakaContextSnapshot snapshot,
  ) {
    final anchorIndex = tipitakaAnchors.indexWhere(
      (item) => item.stableKey == anchor.stableKey,
    );
    if (anchorIndex >= 0) {
      tipitakaAnchors[anchorIndex] = anchor;
    } else {
      tipitakaAnchors.add(anchor);
    }
    final contextIndex = tipitakaContexts.indexWhere(
      (item) => item.paliText == snapshot.paliText &&
          item.paragraphNo == snapshot.paragraphNo,
    );
    if (contextIndex >= 0) {
      tipitakaContexts[contextIndex] = snapshot;
    } else {
      tipitakaContexts.add(snapshot);
    }
    updatedAt = DateTime.now();
  }

  void addParent(String parentId) {
    if (!parentIds.contains(parentId)) {
      parentIds.add(parentId);
      updatedAt = DateTime.now();
    }
  }

  void addChild(String childId) {
    if (!childIds.contains(childId)) {
      childIds.add(childId);
      updatedAt = DateTime.now();
    }
  }

  void removeParent(String parentId) {
    if (parentIds.remove(parentId)) {
      updatedAt = DateTime.now();
    }
  }

  void removeChild(String childId) {
    if (childIds.remove(childId)) {
      updatedAt = DateTime.now();
    }
  }

  // ═══════════════════════════════════════
  // VISUAL PROPERTIES
  // ═══════════════════════════════════════

  double get visualSize => 52.0 - mastery * 39.0;
  double get visualOpacity => 1.0 - mastery * 0.65;

  Color get visualColor {
    final base = zone.color;
    final hsl = HSLColor.fromColor(base);
    return hsl
        .withSaturation((0.95 - mastery * 0.7).clamp(0.15, 0.95))
        .withLightness((0.45 + mastery * 0.2).clamp(0.35, 0.65))
        .toColor();
  }

  FontWeight get visualWeight =>
      mastery < 0.4 ? FontWeight.w800 : FontWeight.w400;

  // ═══════════════════════════════════════
  // ACTIONS
  // ═══════════════════════════════════════

  void updateScore(Skill skill, double value) {
    switch (skill) {
      case Skill.understand:
        understandData.score = value.clamp(0.0, 1.0);
      case Skill.listen:
        listenData.score = value.clamp(0.0, 1.0);
      case Skill.read:
        readData.score = value.clamp(0.0, 1.0);
    }
    updatedAt = DateTime.now();
  }

  void updateAllScores(double uScore, double lScore, double rScore) {
    understandData.score = uScore.clamp(0.0, 1.0);
    listenData.score = lScore.clamp(0.0, 1.0);
    readData.score = rScore.clamp(0.0, 1.0);
    updatedAt = DateTime.now();
  }

  void quickAnswer(Skill skill, bool correct) {
    final delta = correct ? 0.15 : -0.1;
    final data = getSkillData(skill);
    data.score = (data.score + delta).clamp(0.0, 1.0);
    data.totalReviews++;
    if (correct) data.correctReviews++;
    lastReviewed = DateTime.now();
    updatedAt = DateTime.now();
  }

  void reviewSkill(Skill skill, int quality) {
    getSkillData(skill).review(quality);
    lastReviewed = DateTime.now();
    updatedAt = DateTime.now();
  }

  void review({required int quality}) {
    reviewSkill(weakestSkill, quality);
  }

  void setZone(MasteryZone newZone) {
    switch (newZone) {
      case MasteryZone.blindSpot:
        understandData.score = 0.2;
        listenData.score = 0.2;
        readData.score = 0.2;
      case MasteryZone.understandOnly:
        understandData.score = 0.8;
        listenData.score = 0.2;
        readData.score = 0.2;
      case MasteryZone.listenOnly:
        understandData.score = 0.2;
        listenData.score = 0.8;
        readData.score = 0.2;
      case MasteryZone.readOnly:
        understandData.score = 0.2;
        listenData.score = 0.2;
        readData.score = 0.8;
      case MasteryZone.understandListen:
        understandData.score = 0.8;
        listenData.score = 0.8;
        readData.score = 0.2;
      case MasteryZone.understandRead:
        understandData.score = 0.8;
        listenData.score = 0.2;
        readData.score = 0.8;
      case MasteryZone.listenRead:
        understandData.score = 0.2;
        listenData.score = 0.8;
        readData.score = 0.8;
      case MasteryZone.mastered:
        understandData.score = 0.9;
        listenData.score = 0.9;
        readData.score = 0.9;
    }
    lastReviewed = DateTime.now();
    updatedAt = DateTime.now();
  }

  double scoreOf(Skill s) {
    switch (s) {
      case Skill.understand:
        return understand;
      case Skill.listen:
        return listen;
      case Skill.read:
        return read;
    }
  }

  // ═══════════════════════════════════════
  // SERIALIZATION
  // ═══════════════════════════════════════

  Map<String, dynamic> toJson() => {
        'id': id,
        'word': word,
        'meaning': meaning,
        if (libraryMeanings.isNotEmpty)
          'libraryMeanings': libraryMeanings.map((m) => m.toJson()).toList(),
        if (surfaceForms.isNotEmpty) 'surfaceForms': surfaceForms,
        if (phraseKind != null) 'phraseKind': phraseKind,
        if (partOfSpeech != null) 'partOfSpeech': partOfSpeech,
        if (senseLabel != null) 'senseLabel': senseLabel,
        if (expressionId != null) 'expressionId': expressionId,
        'phonetic': phonetic,
        'phoneticSource': phoneticSource,
        'example': example,
        // VOCAB-SAVE-AUDIT-001 (THƯ-29) + phản hồi HUB (PR #380):
        // serialize ghi NGUYÊN giá trị đang lưu — không biến đổi dữ liệu
        // cũ khi toJson. Việc rút gọn chỉ xảy ra ở cổng GHI mới
        // (setMediaSlot, khi đối chiếu được documents thật) và khi ĐỌC
        // (resolvePath), không nằm ở đây, để backup/sync của dữ liệu cũ
        // giữ nguyên tham chiếu.
        'imageUrl': imageUrl,
        // VOCAB-MEDIA-003 (ADR-0013) — chỉ ghi khi có giá trị: giữ file nhỏ,
        // tương thích ngược (dữ liệu cũ không có key này đọc vẫn null).
        if (imageUrl2 != null && imageUrl2!.trim().isNotEmpty)
          'imageUrl2': imageUrl2,
        // PLAN-043 (ADR-0023) — cùng kỷ luật ghi-khi-có như imageUrl2.
        if (conceptId != null && conceptId!.trim().isNotEmpty)
          'conceptId': conceptId,
        'tags': tags,
        'understandData': understandData.toJson(),
        'listenData': listenData.toJson(),
        'readData': readData.toJson(),
        'lastReviewed': lastReviewed.toIso8601String(),
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'vocabType': vocabType.name,
        'contexts': contexts.map((c) => c.toJson()).toList(),
        'tipitakaAnchors': tipitakaAnchors.map((a) => a.toJson()).toList(),
        'tipitakaContexts': tipitakaContexts.map((c) => c.toJson()).toList(),
        'sourceAnchorJson': jsonEncode(
          tipitakaAnchors.map((a) => a.toJson()).toList(),
        ),
        'parentIds': parentIds,
        'childIds': childIds,
        'personalNotes': personalNotes,
        'userDifficulty': userDifficulty?.name,
        'isUnborn': isUnborn,
        if (widgetRetiredAt != null)
          'widgetRetiredAt': widgetRetiredAt!.toIso8601String(),
        if (glanceCount > 0) 'glanceCount': glanceCount,
        'language': language,
        'languages': languages,
        'topic': topic,
        'topics': topics,
      };

  /// Migration lossless: `topic` (string cũ) → `topics` (list mới),
  /// `language` (string cũ) → `languages` (list mới).
  static List<String> _parseStringList(
    dynamic raw, {
    required String fallback,
  }) {
    final list = (raw is List)
        ? raw.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList()
        : <String>[];
    if (list.isEmpty && fallback.trim().isNotEmpty) list.add(fallback.trim());
    return list;
  }

  static List<dynamic> _decodeLegacyTipitakaAnchors(dynamic raw) {
    if (raw is! String || raw.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      return decoded is List ? decoded : const [];
    } catch (_) {
      return const [];
    }
  }

  factory WordEntry.fromJson(Map<String, dynamic> json) {
    // Parse vocabType
    VocabularyType type = VocabularyType.word;
    if (json['vocabType'] != null) {
      type = VocabularyType.values.firstWhere(
        (t) => t.name == json['vocabType'],
        orElse: () => VocabularyType.word,
      );
    }

    // Parse contexts
    List<VocabContext> contexts = [];
    if (json['contexts'] is List) {
      contexts = (json['contexts'] as List)
          .map((c) => VocabContext.fromJson(c as Map<String, dynamic>))
          .toList();
    }

    final rawAnchors = json['tipitakaAnchors'] is List
        ? json['tipitakaAnchors'] as List
        : _decodeLegacyTipitakaAnchors(json['sourceAnchorJson']);
    final tipitakaAnchors = rawAnchors
        .whereType<Map>()
        .map((item) => TipitakaSourceAnchor.fromJson(
              Map<String, dynamic>.from(item),
            ))
        .toList();
    final tipitakaContexts = (json['tipitakaContexts'] as List? ?? const [])
        .whereType<Map>()
        .map((item) => TipitakaContextSnapshot.fromJson(
              Map<String, dynamic>.from(item),
            ))
        .toList();

    final libraryMeanings = (json['libraryMeanings'] is List
            ? json['libraryMeanings'] as List
            : const [])
        .map(LibraryMeaning.tryFromJson)
        .whereType<LibraryMeaning>()
        .toList();
    final language = json['language'] as String? ?? 'en';
    final topics = _parseStringList(json['topics'], fallback: json['topic']?.toString() ?? '');
    final languages = _parseStringList(json['languages'], fallback: language);
    final parsedRetiredAt = json['widgetRetiredAt'] is String
        ? DateTime.tryParse(json['widgetRetiredAt'] as String)
        : null;
    final parsedGlanceCount = (json['glanceCount'] as num?)?.toInt() ?? 0;

    // Backward compatibility: old format without understandData
    if (json.containsKey('understand') && !json.containsKey('understandData')) {
      return WordEntry(
        id: json['id'] as String,
        word: json['word'] as String,
        meaning: json['meaning'] as String,
        libraryMeanings: libraryMeanings,
        phonetic: json['phonetic'] as String?,
        phoneticSource: json['phoneticSource'] as String?,
        example: json['example'] as String?,
        imageUrl: json['imageUrl'] as String?,
        // Additive — dữ liệu cũ không có key này ⇒ null (ADR-0013).
        imageUrl2: json['imageUrl2'] as String?,
        // Additive (ADR-0023) — dữ liệu cũ không có key này ⇒ null.
        conceptId: (json['conceptId'] as String?)?.trim(),
        surfaceForms: (json['surfaceForms'] as List?)?.whereType<String>().toList(),
        phraseKind: json['phraseKind'] as String?,
        partOfSpeech: json['partOfSpeech'] as String?,
        senseLabel: json['senseLabel'] as String?,
        expressionId: json['expressionId'] as String?,
        tags: (json['tags'] as List?)?.cast<String>() ?? [],
        understand: (json['understand'] as num?)?.toDouble() ?? 0.0,
        listen: (json['listen'] as num?)?.toDouble() ?? 0.0,
        read: (json['read'] as num?)?.toDouble() ?? 0.0,
        lastReviewed: json['lastReviewed'] != null
            ? DateTime.parse(json['lastReviewed'] as String)
            : null,
        createdAt: json['createdAt'] != null
            ? DateTime.parse(json['createdAt'] as String)
            : null,
        updatedAt: json['updatedAt'] != null
            ? DateTime.parse(json['updatedAt'] as String)
            : null,
        vocabType: type,
        contexts: contexts,
        tipitakaAnchors: tipitakaAnchors,
        tipitakaContexts: tipitakaContexts,
        parentIds: (json['parentIds'] as List?)?.cast<String>() ?? [],
        childIds: (json['childIds'] as List?)?.cast<String>() ?? [],
        personalNotes: json['personalNotes'] as String?,
        userDifficulty: json['userDifficulty'] != null
            ? DifficultyLevel.values.firstWhere(
                (d) => d.name == json['userDifficulty'],
                orElse: () => DifficultyLevel.medium,
              )
            : null,
        isUnborn: json['isUnborn'] as bool? ?? false,
        widgetRetiredAt: parsedRetiredAt,
        glanceCount: parsedGlanceCount < 0 ? 0 : parsedGlanceCount,
        language: language,
        topics: topics,
        languages: languages,
      );
    }

    return WordEntry(
      id: json['id'] as String,
      word: json['word'] as String,
      meaning: json['meaning'] as String,
      libraryMeanings: libraryMeanings,
      phonetic: json['phonetic'] as String?,
      phoneticSource: json['phoneticSource'] as String?,
      example: json['example'] as String?,
      imageUrl: json['imageUrl'] as String?,
      // Additive — dữ liệu cũ không có key này ⇒ null (ADR-0013).
      imageUrl2: json['imageUrl2'] as String?,
      // Additive (ADR-0023) — dữ liệu cũ không có key này ⇒ null.
      conceptId: (json['conceptId'] as String?)?.trim(),
      surfaceForms: (json['surfaceForms'] as List?)?.whereType<String>().toList(),
      phraseKind: json['phraseKind'] as String?,
      partOfSpeech: json['partOfSpeech'] as String?,
      senseLabel: json['senseLabel'] as String?,
      expressionId: json['expressionId'] as String?,
      tags: (json['tags'] as List?)?.cast<String>() ?? [],
      understandData: json['understandData'] != null
          ? SkillReviewData.fromJson(json['understandData'])
          : null,
      listenData: json['listenData'] != null
          ? SkillReviewData.fromJson(json['listenData'])
          : null,
      readData: json['readData'] != null
          ? SkillReviewData.fromJson(json['readData'])
          : null,
      lastReviewed: json['lastReviewed'] != null
          ? DateTime.parse(json['lastReviewed'] as String)
          : null,
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'] as String)
          : null,
      updatedAt: json['updatedAt'] != null
          ? DateTime.parse(json['updatedAt'] as String)
          : null,
      vocabType: type,
      contexts: contexts,
      tipitakaAnchors: tipitakaAnchors,
      tipitakaContexts: tipitakaContexts,
      parentIds: (json['parentIds'] as List?)?.cast<String>() ?? [],
      childIds: (json['childIds'] as List?)?.cast<String>() ?? [],
      personalNotes: json['personalNotes'] as String?,
      userDifficulty: json['userDifficulty'] != null
          ? DifficultyLevel.values.firstWhere(
              (d) => d.name == json['userDifficulty'],
              orElse: () => DifficultyLevel.medium,
            )
          : null,
      isUnborn: json['isUnborn'] as bool? ?? false,
      widgetRetiredAt: parsedRetiredAt,
      glanceCount: parsedGlanceCount < 0 ? 0 : parsedGlanceCount,
      language: language,
      topics: topics,
      languages: languages,
    );
  }

  WordEntry copyWith({
    String? word,
    String? meaning,
    String? phonetic,
    String? phoneticSource,
    String? example,
    String? imageUrl2,
    VocabularyType? vocabType,
    String? personalNotes,
    DifficultyLevel? userDifficulty,
    bool? isUnborn,
    DateTime? widgetRetiredAt,
    bool clearWidgetRetiredAt = false,
    int? glanceCount,
    String? language,
    String? topic,
    List<String>? topics,
    List<String>? languages,
  }) =>
      WordEntry(
        id: id,
        word: word ?? this.word,
        meaning: meaning ?? this.meaning,
        libraryMeanings: libraryMeanings,
        phonetic: phonetic ?? this.phonetic,
        phoneticSource: phoneticSource ?? this.phoneticSource,
        example: example ?? this.example,
        imageUrl: imageUrl,
        imageUrl2: imageUrl2 ?? this.imageUrl2,
        surfaceForms: List.of(surfaceForms),
        phraseKind: phraseKind,
        partOfSpeech: partOfSpeech,
        senseLabel: senseLabel,
        expressionId: expressionId,
        // ADR-0023 — copyWith không được đánh rơi móc nối khái niệm.
        conceptId: conceptId,
        tags: List.of(tags),
        understandData: understandData,
        listenData: listenData,
        readData: readData,
        lastReviewed: lastReviewed,
        createdAt: createdAt,
        updatedAt: updatedAt,
        vocabType: vocabType ?? this.vocabType,
        contexts: contexts,
        tipitakaAnchors: tipitakaAnchors,
        tipitakaContexts: tipitakaContexts,
        parentIds: parentIds,
        childIds: childIds,
        personalNotes: personalNotes ?? this.personalNotes,
        userDifficulty: userDifficulty ?? this.userDifficulty,
        isUnborn: isUnborn ?? this.isUnborn,
        widgetRetiredAt: clearWidgetRetiredAt
            ? null
            : (widgetRetiredAt ?? this.widgetRetiredAt),
        glanceCount: glanceCount ?? this.glanceCount,
        language: language ?? this.language,
        topics: topics ?? (topic != null ? (topic.trim().isEmpty ? <String>[] : [topic.trim(), ...topicsTail]) : this.topics),
        languages: languages ?? this.languages,
      );

  List<String> get topicsTail {
    final rest = topics.length > 1 ? topics.sublist(1) : const <String>[];
    return rest;
  }
}
