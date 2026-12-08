# 📎 BẰNG CHỨG REPO — trả lời 6 mục của hội đồng (vòng T2 → T3)

> **Cách dùng:** file này là phụ lục **【A】bổ sung** cho
> `PROMPT_COUNCIL_I4U_MINDMAP_ONTOLOGY.md`. Dán nguyên file vào handoff khi
> chạy vòng 3. Mọi mục neo đúng `file:dòng` trong repo `In4Up` — kiểm tra lại
> được bằng `rg`/`git show`. **Phần 0 là phát hiện quan trọng nhất** — hội đồng
> đọc trước khi chấm TC4.

---

## 0. ⚡ PHÁT HIỆN CHIẾN LƯỢC — "mô hình vệ tinh" đã là PLAN-043 của chính dự án

Repo **đã có** kiến trúc "ý nghĩa làm tâm" từ trước khi có ý tưởng này —
`docs/plans/PLAN-043-worklist-da-ngu-khai-niem-trung-tam.md` §1.4 + ADR-0023
("Nút Khái niệm đa ngữ"), và **Pha A đã code xong** (`test/concept_phase_a_test.dart`
xanh). Lộ trình gốc (trích §1.4):

| Pha | Nội dung | Khớp với ý tưởng |
|---|---|---|
| **A — Nối** ✅ đã code | `ConceptNode` + `WordEntry.conceptId`; gợi ý nối có người duyệt; màn chi tiết khái niệm: **"ảnh ở giữa, các ngôn ngữ xung quanh kèm IPA + nút nghe"** | Đúng mô hình **vệ tinh** (nghĩa làm tâm, âm/chữ quay quanh) |
| **B — Thêm ngôn ngữ** | "+ Thêm ngôn ngữ" từ khái niệm: từ điển → dịch máy/LLM → IPA waterfall → TTS thử | Vệ tinh âm/chữ cho ngôn ngữ mới |
| **C — Ôn theo khái niệm** | "xem ảnh → nhớ từ ở ngôn ngữ đích; nghe âm A → nói/viết B; ẩn/hiện chữ theo tầng" | **Thẻ lật Anki ảnh–âm–chữ** |
| **D — Nối tri thức ngoài** | Wikidata QID, ConceptNet (`externalIds` đã có trong model) | Mã ngoài cho ontology |
| **E — Mạng nơ-ron nghĩa** | Quan hệ ngoài cha–con: *là-một-loại, bộ phận, trái nghĩa, hay-đi-cùng*; màn Knowledge Graph vẽ cạnh; gợi ý học lan truyền | **Mindmap + quan hệ nhân–duyên–quả** (thêm type vào enum) |

⇒ Việc của ý tưởng "Bản đồ Ý nghĩa" = **mở rộng Pha D–E** (thêm type quan hệ
`nhân/duyên/quả`, taxonomy Chân đế/Tục đế, graph UI, MD→JSON authoring)
**trên đúng đường ray PLAN-043**, không phải thiết kế mới.

---

## 1. `conceptId` (điểm M3) — kiểu, nullable, nơi gán giá trị thực tế

**Kiểu & khai báo** — `lib/models/word_entry.dart`:

| Nội dung | Vị trí | Chi tiết |
|---|---|---|
| Khai báo | `word_entry.dart:159` | `String? conceptId;` — **nullable, mutable**, 1 trường đơn |
| Constructor | `word_entry.dart:283` | `this.conceptId` (tuỳ chọn) |
| `toJson` | `word_entry.dart:718–719` | **chỉ ghi khi khác null/rỗng** (`if (conceptId != null && conceptId!.trim().isNotEmpty)`) — additive |
| `fromJson` ×2 | `word_entry.dart:826, 878` | `(json['conceptId'] as String?)?.trim()` — dữ liệu cũ không có key ⇒ `null` |
| `copy` | `word_entry.dart:956` | giữ nguyên giá trị |

**Giá trị thực tế = KHÓA ONTOLOGY, không phải khóa nhóm dịch.** Trỏ tới
`ConceptNode.id` (UUID v4 bất biến, KHÔNG dẫn xuất từ nội dung — cùng kỷ luật
`KnowledgeUnit.unitId`):

- `lib/models/concept_node.dart:20` — `final String conceptId;` trong
  `ConceptRelation`; node chính `ConceptNode.id`.
- Header `concept_node.dart:1–13`: *"Một khái niệm KHÔNG thuộc ngôn ngữ nào
  (neo bằng định nghĩa trục + ảnh/animation dùng chung); mỗi `WordEntry` của
  từng ngôn ngữ nối vào bằng `WordEntry.conceptId`"* — đọc ADR-0023 trước khi sửa.
- Kho Hive riêng `concept_nodes_v1` (`Box<String>` JSON), do `VocabularyProvider`
  quản (`lib/providers/vocabulary_provider.dart:33` — *"Pha A chưa sync box này
  (chỉ `conceptId` đi theo JSON của từ)"*).

**Nơi gán trong production — đúng 3 đường, đều qua `VocabularyProvider`:**

1. `linkEntryToConcept(String entryId, String conceptId)` —
   `vocabulary_provider.dart:686–690` (gán 1 entry; không có node ⇒ return).
2. `linkEntriesAsConcept(List<String> entryIds, {String? gloss})` —
   `vocabulary_provider.dart:704–730` (tạo node MỚI từ nhóm ≥2 entry rồi
   `e.conceptId = node.id` cho từng entry; gloss mặc định = `meaning` entry đầu;
   `imageRef` khởi đầu = ảnh đầu tiên có trong nhóm).
3. `deleteConcept` — `vocabulary_provider.dart:732–739` (tháo cả nhóm về `null`
   trước khi xoá node; `unlinkEntryFromConcept` ở 698–699 tháo 1 entry).

**KHÔNG có đường gán tự động.** `lib/screens/tools/word_list/concept_link_suggestions.dart`
chỉ **sinh đề xuất** rồi người dùng bấm xác nhận mới ghi (kỷ luật AT2
"không tự gộp" của MVA). Ba tín hiệu gợi ý (cộng điểm):
`translationPair` **+3** (từ của A xuất hiện trong nghĩa của B — *cặp dịch chỉ
là tín hiệu, không phải nơi lưu*), `sameImage` **+2**, `sharedGloss` **+1**;
cặp "Bỏ qua" được ghi nhớ không hỏi lại (`pairKey`).

**Một WordEntry có thể thuộc nhiều concept không? — KHÔNG (Pha A).**
`conceptId` là `String?` đơn ⇒ mỗi entry **tối đa 1 khái niệm**; quan hệ
1-n: `membersOfConcept(conceptId)` (`vocabulary_provider.dart:230–231`),
`languagesOfConcept` (`:234–235`). Đa nghĩa được xử lý ở tầng entry:
`partOfSpeech` / `senseLabel` / `expressionId` (ADR-0086,
`word_entry.dart:134–138`) — nhiều entry cho cùng mặt chữ. Một entry **có thể
mang nhiều tag ngôn ngữ** (`List<String> languages`, `word_entry.dart:204`) —
khác với đa khái niệm. Từ vắt 2 khái niệm ⇒ 2 entry, hoặc nối khái niệm ↔
khái niệm qua `ConceptRelation` (`ConceptRelationType {isA, partOf, opposite,
related}` — `concept_node.dart:17`; enum append-only).

---

## 2. Ví dụ thực `WordEntry` có `conceptId` (canonical, từ test CI)

Nguồn: `test/concept_phase_a_test.dart` (test thật, chạy CI — dữ liệu Hive
runtime là của người dùng nên repo không có fixture seed; đây là ví dụ chuẩn
theo đúng contract):

```dart
// test/concept_phase_a_test.dart:12–21
WordEntry _entry(String id, String word, String meaning,
        {String language = 'en', String? conceptId}) =>
    WordEntry(id: id, word: word, meaning: meaning,
        language: language, conceptId: conceptId);

// :72–74 — round-trip giữ nguyên
final e = _entry('w1', 'dog', 'con chó', conceptId: 'c-dog');
final back = WordEntry.fromJson(e.toJson());
expect(back.conceptId, 'c-dog');           // ✓

// :64–68 — KHÔNG có conceptId ⇒ toJson KHÔNG có key
expect(json.containsKey('conceptId'), isFalse);

// :26–31 — ConceptNode thật kèm quan hệ + mã ngoài
ConceptNode.create(gloss: 'con chó', domain: 'động vật')
  ..imageRef = 'vocabulary_images/abc.webp'
  ..relations.add(const ConceptRelation(
      type: ConceptRelationType.isA, conceptId: 'c-pet'))
  ..externalIds['wikidata'] = 'Q144';
```

JSON thực tế ghi ra (rút gọn theo `toJson`):
`{"id":"w1","word":"dog","meaning":"con chó","language":"en","conceptId":"c-dog"}`
— key `conceptId` **chỉ xuất hiện khi khác null/rỗng** (test `:67` xác nhận).

---

## 3. VocabPack manifest (V5) — file mẫu & mở rộng

**File schema thật:** `lib/features/great_library/models/pack_manifest.dart`
(GLIB-001, PLAN-049, ADR-0036 D1) — thuần Dart, test được mọi nơi.

- `kPackSchemaVersion = 1` (`:20`); `PackType {vocab, audio, image}` (`:35–38`,
  **append-only** — không chèn giữa enum, tiền lệ SPEC_VOCAB_MASTERY).
- `PackLicense {cc0, cc-by, cc-by-nc, self-made, permission-granted}` (`:55–61`)
  — **enum `cc-by-nc` đã có sẵn** (xem mục 6).
- `PackStatus {pending, published, rejected, hidden}` (pending-first, ADR-0036 D4).
- Trần: quota mặc định 50 MB (`pack_file.dart`), hard ceiling
  `kPackHardCeilingBytes = 200 MB` (`pack_manifest.dart:27`).

**Câu V5 — có `files[]` không / mở rộng được không?**

- Manifest **KHÔNG có trường `files[]`** — chỉ metadata + `sha256`/`sizeBytes`.
- Payload là ZIP: `manifest.json + data/<name> + media/<name>`
  (`lib/features/great_library/services/pack_file.dart:4–12, 26–27`;
  ideation §3.2). `pack_file.dart` build **map** `data` và `media`
  (key = tên tương đối sau prefix).
- **⇒ MỞ RỘNG ĐƯỢC, theo lối additive:** thêm tên file mới vào map `data/`
  (vd `concept_graph.json`, `map.md`) là đi — không sửa manifest, checksum
  `payloadSha256` tính lại lúc build/verify. Muốn semantics `files[]` liệt kê
  thì đặt 1 file index trong `data/` (vd `files.json`) — không đụng schema.
- Kiểu nội dung (`lib/features/great_library/services/pack_content.dart`):
  `PackVocabItem {word, meaning, phonetic?, example?, audioName?, imageName?}`
  (`:23–41`), `PackAudioTrack {fileName, title, lrcName?}` (`:44–58`),
  `PackImageItem {imageName, caption, word?}` (`:62–73`) — sealed
  `PackContentPlan {VocabPackPlan | AudioPackPlan | ImagePackPlan}` (`:76–110`).

---

## 4. Chữ ký API (V6, V7)

### `ReviewState` — `lib/features/learn_by_heart/models/review_state.dart`

```dart
enum ReviewState { newItem, learning, review, lapse, relearning }   // :5–19
extension ReviewStateExtension on ReviewState {
  String get displayName;   // 'Mới' | 'Đang học' | 'Đang ôn' | 'Cần củng cố' | 'Học lại'
  Color get color;          // 0xFF42A5F5 · AppColors.warning · 0xFF66BB6A · AppColors.danger · 0xFFAB47BC
  IconData get icon;
}
```

### `FSRSRating` + bạn — `lib/features/learn_by_heart/models/fsrs_models.dart`

```dart
enum FSRSRating { again, hard, good, easy }                          // :7–18
extension FSRSRatingExtension on FSRSRating {
  String get label;        // :22
  Color get color;         // again: cam … good: 0xFF43A047 · easy: 0xFF1E88E5
  int get scoreValue;      // :48 — again=1, hard=2, good=3, easy=4
}
class FSRSParams { double stability; double difficulty; int reps; int lapses; int lastIntervalDays; … }  // :99–113
class ReviewLog  { DateTime timestamp; String rating; int intervalDays;
                   double stability; double difficulty; bool isAssessment; }  // :159–165
```

Engine: `lib/features/learn_by_heart/services/fsrs_engine.dart`.
Bảng màu dễ–khó 2 trục (`ReviewState` × `fsrsParams.difficulty`) đã có kế hoạch
tái dùng cho Tipiṭaka: `docs/tipitaka_learning_visuals_plan.md` — **không phát
minh lại**.

### Điểm vào `flashcard_presenter` — `lib/screens/memory_mode/widgets/flashcard_presenter.dart`

```dart
class FlashcardPresenter extends StatefulWidget {
  const FlashcardPresenter({super.key});                  // :68–69 — zero-arg,
}                                                        // đọc MemoryController/
                                                         // ReviewSession qua provider
Future<void> showEditMemoryCardDialog(
  BuildContext context, MemoryItem card, MemoryController controller);  // :26
```

- Nơi mount: `lib/screens/memory_mode/memory_mode_screen.dart:84`
  (`return const FlashcardPresenter();`).
- Card = `MemoryItem` (`lib/screens/memory_mode/models/memory_item.dart:6`).
- **Lật mặt kiểu Anki đã có**: `_FlipCard` / `_FrontFace` / `_BackFace`
  (`flashcard_presenter.dart:829, 877, 955`); chấm điểm =
  `swipe_grade_resolver.dart` + `models/rating_gate.dart`; sửa card tại chỗ
  qua `showEditMemoryCardDialog`.
- Hệ thứ hai song song: `learn_by_heart` (FSRS, `anki_cloze_parser.dart`,
  `multilingual_audio_service.dart`) — dùng cho thuộc lòng; 2 hệ không trộn SM-2.

---

## 5. `docs/adr/` (V8) — danh sách, định dạng, số tiếp theo

- **119 file**, đặt tên `NNNN-kebab-slug.md`, hiện max = **0096**
  (`0096-dictionary-lookup-connection-reuse-and-single-tools-hub.md`).
  ⇒ **ADR mới = `0097-…`**. Lưu ý lịch sử có vài số trùng (`0005` ×3:
  he-toa-do / nhip-dieu / rest-auth) — quy ước hiện hành: số + slug, **không
  sửa file cũ**, trùng thì thêm slug riêng.
- Danh sách đầu–cuối: `0001-sm2-canonical-formula.md` → `0002-language-rollout-tiers.md`
  → … → `0023-nut-khai-niem-da-ngu-additive.md` → … → `0095-tts-doc-noi-dung-dung-lai-cache-va-doc-truoc.md`
  → `0096-…` (đầy đủ: `ls docs/adr/`).

**Định dạng mẫu (trích cấu trúc ADR-0023):**

```markdown
# ADR-0023: Nút Khái niệm đa ngữ (ConceptNode) — kho mới additive + `conceptId` tuỳ chọn trên `WordEntry`

- **Ngày:** 2026-11-03
- **Trạng thái:** ĐÃ QUYẾT ĐỊNH (owner duyệt hướng qua bản trực quan `docs/plans/PLAN-043-visual.html`; triển khai Pha A ở card `CONCEPT-001`)
- **Phạm vi Pha A:** …

## Bối cảnh
… (yêu cầu owner, hiện trạng thật trong repo, tham vấn)

## Quyết định
### 1. … (đánh số mục; nêu invariant)
### 2. Ba bất biến sư phạm/dữ liệu …
```

Trạng thái ghi tiếng Việt + nguồn quyết định (PLAN/card); Quyết định đánh số
mục và nêu **bất biến** kiểm chứng được.

---

## 6. Giấy phép sản phẩm & monetization (D7)

- `LICENSE` = **"VipSound Source-Available License (Non-Commercial)"**:
  §1 Grant (personal use, worldwide, royalty-free, **revocable**);
  §2 Restrictions; §3 Conditions; **§4 Commercial Use — mọi sử dụng thương mại
  cần giấy phép bằng văn bản của tác giả**.
- **Không quảng cáo, không IAP/subscription**: `pubspec.yaml` không có
  `admob` / `in_app_purchase` / `billing` (grep không ra kết quả);
  `lib/` không có SDK ads. App miễn phí; cloud AI là **BYOK** (README).
- ⇒ Với pack nội dung: enum `PackLicense` đã có `cc-by`, `cc0`, **`cc-by-nc`**,
  `self-made`, `permission-granted` — nội dung **tự làm / CC BY / CC BY-NC /
  xin phép** đều cắm được vào manifest ngay. (Dữ kiện pháp lý, **không phải
  tư vấn pháp luật** — quyết định D7 do owner chốt.)

---

## Phụ lục — kết quả `rg` tương đương V1–V8 (T0, chạy trên repo)

```
$ rg -n "conceptId" lib test packages --type dart
lib/models/concept_node.dart:6,20,22,26,36
lib/models/word_entry.dart:159,283,718,719,826,878,956
lib/providers/vocabulary_provider.dart:33,227,230,231,234,235,643,686,688,
    689,690,698,699,724,732,733,734,737,739
lib/screens/tools/word_list/concept_link_suggestions.dart:6,23,31,113,114
lib/screens/tools/word_list/concept_screens.dart:106,282,292,293
test/concept_phase_a_test.dart:3,15,21,30,38,63,64,67,68,71,72,74
```

Không có importer/seed nào khác gán `conceptId` — 3 đường provider ở mục 1
là toàn bộ nơi ghi giá trị.

---

*Ký: agent `arena/8f2d7daa-in4up` · bằng chứng đọc từ ngọn `251e` (`36ad6b4`+) ·
mọi dòng có thể tái kiểm bằng `rg`/`git show`.*
