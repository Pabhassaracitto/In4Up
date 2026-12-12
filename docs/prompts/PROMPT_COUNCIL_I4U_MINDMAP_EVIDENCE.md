# 📎 BẰNG CHỨNG REPO — trả lời 6 mục của hội đồng (vòng T2 → T3)

> **v2 (2026-12-08):** thêm **PHỤ LỤC B** — bổ sung 3 mục trước triển khai
> T3/T7/T10 (serialization `ConceptNode` + quy tắc thêm trường + backup/sync ·
> FSRS per-item learn_by_heart + xác nhận không đụng SM-2 · `rg altScripts` +
> IPA/audio/script + license theo asset).
>
> **v3 (2026-12-08):** thêm **PHỤ LỤC C** — trả lời 2 câu cuối của hội đồng
> v3.3 trước triển khai: (C1) chữ ký tạo/cập nhật `LearnByHeartItem`, field
> bắt buộc, cách lưu ID; (C2) old-version đọc-rồi-ghi có loại bỏ field JSON lạ
> không + biện pháp bảo vệ T3. Kèm xác nhận số ADR.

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
tái dùng cho Tipiṭaka: `docs/plans/tipitaka_learning_visuals_plan.md` — **không phát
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

- **119 file**, đặt tên `NNNN-kebab-slug.md`. ⚠️ Cập nhật 2026-12-08: **0097 đã
  bị ĐẶT — và bị đặt TRÙNG ×2** (`0097-around-me-manual-photo-vocabulary-collection.md`
  + `0097-dictionary-db-index-va-ban-goc-co-kiem-soat.md` — hai agent đua số).
  ⇒ **ADR mới của Bản đồ Ý nghĩa = `0098-…`**; hội đồng nên ghi rõ slug khi
  đề xuất để tránh lần đua thứ ba. (Lịch sử cũng có `0005` ×3.)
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

# PHỤ LỤC B — bổ sung TRƯỚC triển khai T3/T7/T10 (3 mục yêu cầu)

> Cập nhật 2026-12-08 (v2). Ba mục: (B1) ConceptNode serialization + quy tắc
> thêm trường + backup/sync · (B2) FSRS per-item learn_by_heart + xác nhận
> không đụng 3 SM-2 · (B3) `rg altScripts` + trường IPA/audio/script +
> license theo asset.

## B1. `ConceptNode` — serialization, quy tắc thêm trường, backup/sync

**Serialization thực tế** (`lib/models/concept_node.dart`):

- `toJson` (`:98–109`): `id` + `gloss` luôn ghi; `domain`, `imageRef` chỉ ghi
  khi khác null/rỗng; `relations` chỉ khi `isNotEmpty`; `externalIds` chỉ khi
  khác rỗng; `createdAt`/`updatedAt` ISO-8601.
- `fromJson` (`:113+`): **chịu thiếu/sai kiểu từng trường**; chỉ `id` bắt buộc
  — thiếu `id` ⇒ `FormatException('ConceptNode thiếu id')`, bên tải bỏ qua
  **đúng 1 bản ghi hỏng** (tiền lệ WordEntry corrupt-skip). `ConceptRelation`
  fallback `related` khi type lạ; `externalIds` là `Map<String, String>`.
- Lưu trữ: Hive `Box<String>` tên **`concept_nodes_v1`**
  (`vocabulary_provider.dart:34`), value = `jsonEncode(node.toJson())`
  (`:651`), key = `node.id`; tải lại `_conceptBox.values.map(jsonDecode)`
  + corrupt-skip (`:611`).

**Quy tắc thêm trường mới vào `concept_nodes_v1`:**

1. **JSON additive thuần** — box là `Box<String>` JSON thô, KHÔNG typed
   adapter/typeId ⇒ thêm field = thêm key trong `toJson`/`fromJson`, **không
   migration, không đổi/đặt lại tên key cũ** (kỷ luật WordEntry,
   SPEC_VOCAB_MASTERY §2).
2. `fromJson` **phải chịu thiếu** field mới (dữ liệu cũ không key ⇒ default);
   test sàn `ConceptNode.fromJson({'id': 'c1'})` vẫn pass
   (`test/concept_phase_a_test.dart:34–40` đã có sẵn).
3. `toJson` chỉ ghi field mới khi khác default/rỗng (như `conceptId`,
   `imageUrl2`).
4. Enum **append-only** (thêm `ConceptRelationType` thì thêm vào cuối).
5. Chỉ đổi tên box (`concept_nodes_v2` + đọc cả 2) khi **phá tương thích** —
   mọi mở rộng additive thì không cần.

**Backup/sync — ⚠️ khoảng trống thật:**

- `VocabSyncService` (`lib/services/vocab_sync_service.dart`): offline-first
  Hive→Firestore — `markDirty(wordId)` → pending (`vocab_sync_pending`) →
  `flushPending()` → `pullFromFirestore()` (chỉ kéo bản mới hơn); schema
  `users/{uid}/…`; Linux đi Firestore REST. Sync **`vocabulary_v2`**
  (`_vocabBoxName`, `:67`).
- **`concept_nodes_v1` CHƯA được sync/backup** — đúng comment
  `vocabulary_provider.dart:32–33`: *"Pha A chưa sync box này (chỉ `conceptId`
  đi theo JSON của từ)"*. `rg concept_nodes` toàn repo chỉ có 1 nơi dùng tên
  box; không export/backup riêng (các hit "export" khác là cabin session/audio).
- Hệ quả cho T3/T7/T10: mất máy = mất ConceptNode; WordEntry còn `conceptId`
  **rời (dangling)** — code hiện tại an toàn (`conceptForEntry` ⇒ `null`,
  không crash) nhưng liên kết mất. **Cần chốt cho các task trên:**
  (a) mở rộng `VocabSyncService` thêm collection `concept_nodes` (nhất quán
  2 đường sync), hoặc (b) export/import `data/concept_nodes.json` trong
  `.i4upack`. **Đề xuất (a) trước**, (b) thuộc Great Library.

## B2. FSRS theo item trong `learn_by_heart` + xác nhận không đụng 3 SM-2

**Lưu trữ per-item** (`lib/features/learn_by_heart/models/learn_by_heart_item.dart`):

- Mỗi item **mang nguyên bộ FSRS**: `reviewState: ReviewState` (`:48`),
  `fsrsParams: FSRSParams` (`:49` — stability/difficulty/reps/lapses/
  lastIntervalDays), `nextReviewDate` (`:50`), counters
  `consecutiveSuccesses`/`totalReviews`/`totalAssessments`/`lapseCount`
  (`:51–55`), `reviewHistory: List<ReviewLog>` (`:64`).
- Persistence: `LearnByHeartStorage` — **SharedPreferences** JSON list
  (`learn_by_heart_storage.dart:68–94`) + tombstones (`:226–252`) — KHÔNG phải
  Hive.
- Sync riêng: `LearnByHeartSyncService` — Firestore
  `users/{uid}/learn_by_heart` (`:38, :96`), SharedPreferences ghi trước +
  `markDirty(id)` → `flushPending()` (debounce 5s) → `pullFromFirestore()`;
  Linux = Firestore REST.

**API FSRS** (`lib/features/learn_by_heart/services/fsrs_engine.dart`):

```dart
static LearnByHeartItem processReview({LearnByHeartItem item, …})      // :15  — bất biến,
                                                                       // trả item MỚI + ReviewLog
static LearnByHeartItem processAssessment({LearnByHeartItem item, …})   // :116 — bền vững ×2
static String estimateIntervalLabel(LearnByHeartItem item, FSRSRating rating)  // :190 — preview
// cold start: [0, 1, 3, 7, 14] ngày (:12)
```

**Xác nhận dùng ID ConceptNode không đụng 3 SM-2:**

- `rg "sm2|SM2|SM-2"` trong `lib/features/learn_by_heart/` = **0 hit**. Hit
  duy nhất liên quan: `concept_node.dart:8` — *"KHÔNG chứa điểm SM-2 — điểm
  nằm ở từng WordEntry (quy tắc vàng #2)"* (ADR-0023 bất biến #1).
- 3 SM-2 nằm trong `WordEntry.understandData/listenData/readData`
  (`SkillReviewData`, `SM2Algorithm.calculate` duy nhất — ADR-0001); không
  đường nào trong learn_by_heart/concept_node ghi vào đó.
- ⇒ **CÓ THỂ** key ôn-theo-khái niệm bằng `ConceptNode.id` mà không chạm SM-2:
  thêm `conceptId?` vào `LearnByHeartItem` (additive, như `WordEntry.conceptId`)
  hoặc tạo item FSRS riêng cho mỗi (concept × ngôn ngữ). FSRS của
  learn_by_heart là hệ độc lập, đúng ADR-0001 (memory/FSRS nằm ngoài SM-2
  canonical).

## B3. `rg altScripts` · trường IPA/audio/script · license theo asset

**`rg "altScripts|altScript|alt_script"` (dart/md/json, toàn repo): 0 kết quả**
— trường chưa tồn tại. Nếu T3/T7/T10 cần "altScripts" (chữ viết thay thế cho
cùng âm) ⇒ thêm mới **additive**, đặt ở tầng entry/Sense (Script quanh Âm),
không đặt ở ConceptNode (khái niệm không thuộc chữ viết nào).

**Trường hiện có trong `WordEntry` liên quan:**

| Nhóm | Trường | Vị trí | Ghi chú |
|---|---|---|---|
| IPA | `phonetic: String?` | `:140` | invariant: resolver KHÔNG ghi đè khi đã có |
| IPA | `phoneticSource: String?` | `:144` | `'mdx' \| 'cmu' \| 'g2p' \| 'user' \| null` (READ-IPA-002) |
| Âm thanh | **KHÔNG có trường audio** | — | audio sinh bằng TTS khi cần (wordlist TTS bulk, `multilingual_audio_service`); pack có `PackVocabItem.audioName` trỏ `media/` |
| Chữ viết | **KHÔNG có trường script riêng** | — | `word` (canonical) + `surfaceForms: List<String>` (`:127`, ADR-0085) + `expressionId` |
| Ngôn ngữ | `language` + `languages: List<String>` | `:201–204` | đa tag |

**Great Library — license theo asset hay cấp pack? — CHỈ CẤP PACK:**

- `PackLicense` nằm trong **manifest** (`pack_manifest.dart:55–61`:
  `cc0 / cc-by / cc-by-nc / self-made / permission-granted`), bắt buộc khi
  upload.
- Item **không có trường license**: `PackVocabItem {word, meaning, phonetic?,
  example?, audioName?, imageName?}`, `PackAudioTrack {fileName, title,
  lrcName?, durationSec?}`, `PackImageItem {imageName, caption, word?}`
  (`pack_content.dart:20–73`).
- ⇒ Cần per-asset license (vd ảnh CC BY trong pack self-made) → 2 đường
  **additive, không sửa manifest** (`kPackSchemaVersion` giữ nguyên):
  (a) thêm `license?` per item trong `data/vocab.json` (parser chịu thiếu), hoặc
  (b) file `data/licenses.json` map `tên-file → license`.
  **Đề xuất (b)** cho asset lẻ; (a) nếu muốn hiện nhãn trên từng thẻ.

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

---

# PHỤ LỤC C — trả lời 2 câu cuối v3.3 (trước T3/T7)

## C1. Chữ ký tạo/cập nhật `LearnByHeartItem` · field bắt buộc · cách lưu ID

**Constructor** (`lib/features/learn_by_heart/models/learn_by_heart_item.dart:66–103`):

```dart
const LearnByHeartItem({
  required this.id,                 // String
  required this.title,
  this.subtitle = '',
  this.category = RecitationCategory.dhammapada,
  required this.paliText,
  required this.vietnameseText,
  this.audioUrl,
  this.ttsLanguage = 'vi',
  this.sourceLang = 'pi',
  this.targetLang = 'vi',
  this.memorizeSide = MemorizeSide.target,   // enum {source, target} — "hướng ôn"
  this.lineTimestamps = const [], this.chunkList = const [],
  this.lineRepeatOverrides = const {}, this.keywords = const [],
  this.shortMeaning = '', this.sourceAnchor, this.cabinSource,
  this.contextSnapshot, this.lifeConnection = '', this.cueImageUrl,
  this.reviewState = ReviewState.newItem,
  this.fsrsParams = const FSRSParams(),
  this.nextReviewDate,
  this.consecutiveSuccesses = 0, this.totalReviews = 0,
  this.totalAssessments = 0, this.lapseCount = 0, this.lastAssessmentDate,
  required this.createdAt,
  this.lastReviewedAt, this.updatedAt,
  this.isFavorite = false, this.notes,
  this.reviewHistory = const [],
});
```

- **Bắt buộc đúng 5 field:** `id, title, paliText, vietnameseText, createdAt`
  (mọi thứ còn lại có default — item FSRS "sạch" = `reviewState.newItem` +
  `FSRSParams()` + `reviewHistory: []`). Với thẻ concept: `paliText`/
  `vietnameseText` là 2 chuỗi bắt buộc nhưng **chấp nhận chuỗi rỗng** — T7 map
  từ đích/gloss vào đây hoặc đặt tên field ngữ nghĩa trong `title`/`shortMeaning`.

**Cách lưu ID:**

- `id: String` — sinh **UUID v4** tại điểm tạo
  (`item_editor_dialog.dart:141`: `id: widget.initialItem?.id ?? const Uuid().v4()`
  — cùng kỷ luật `ConceptNode.id`).
- Người tạo bên ngoài được phép truyền **ID ổn định suy từ nguồn**
  (vd `cabin_study_bridge.dart:38–41`) kèm **dedupe-by-id**:
  ```dart
  for (final item in existing) { if (item.id == id) return item; }
  return LearnByHeartItem(id: id, …);
  ```
  ⇒ đúng mẫu T7 cần cho khóa logic `(conceptId, targetLanguage, direction)`:
  **lookup theo khóa trước khi tạo**, giữ nguyên id nếu đã có (idempotent).
- ID nằm nguyên trong JSON (`toJson` ghi `'id': id` — `:278`) và là danh tính
  khi thay thế trong provider.

**API tạo/cập nhật** (`lib/features/learn_by_heart/controllers/learn_by_heart_provider.dart`):

| Hàm | Dòng | Hành vi |
|---|---|---|
| `saveItem(LearnByHeartItem item)` | `:263` | **add-or-replace theo `item.id`** rồi `saveItems` — đường tạo + cập nhật chuẩn |
| `startLearning(LearnByHeartItem item)` | `:249` | bắt đầu học 1 item |
| `submitReview({…})` | `:192` | → `FSRSEngine.processReview` → `saveItem` |
| `submitAssessment({…})` | `:214` | → `processAssessment` → `saveItem` |
| `deleteItem(String id)` | `:280` | xoá + tombstone |
| `copyWith({…})` | model `:164` | trả item MỚI đã đổi field (bất biến) |

**Lưu trữ:** `LearnByHeartStorage.instance` — `SharedPreferences` string-list
key **`learn_by_heart_items_v1`** (`saveItems(List<LearnByHeartItem>)` =
**ghi cả danh sách** `jsonEncode(item.toJson())`, `learn_by_heart_storage.dart:91–94`);
kèm `learn_by_heart_pending_v1` (hàng đợi sync), `learn_by_heart_tombstones_v1`
(xoá), streak/stats keys. `toJson` round-trip đủ: `reviewState.name`,
`fsrsParams.toJson()`, `reviewHistory` list, `nextReviewDate` ISO-8601.

## C2. Old-version đọc-rồi-ghi `ConceptNode` có loại bỏ field JSON lạ? — **CÓ, chắc chắn**

- `ConceptNode.fromJson` (`concept_node.dart:113–163`) **chỉ nhặt field biết**
  (`id, gloss, domain, imageRef, relations, externalIds, createdAt, updatedAt`);
  **không có unknown-key passthrough**. `toJson` (`:98–109`) chỉ phát field
  của object.
- ⇒ Chuỗi `fromJson → object → toJson` ở **BẤT KỲ phiên bản nào (kể cả hiện
  tại)** sẽ **BỎ các key lạ**. Cụ thể rủi ro T3: phiên bản cũ tải node có
  `causalLinks` (do bản mới ghi) rồi lưu lại qua `VocabularyProvider.saveConcept`
  (`vocabulary_provider.dart:651` `jsonEncode(node.toJson())`) ⇒ **mất
  `causalLinks` vĩnh viễn**. Cùng cơ chế với `WordEntry`/`LearnByHeartItem`
  (cả 3 serializer đều rơi key lạ).

**Biện pháp bảo vệ đề xuất (chốt trong T3, theo độ mạnh):**

1. **`extras` passthrough (làm trước, cùng release với field mới đầu tiên):**
   `fromJson` cất key không nhận vào `Map<String, dynamic> extras`; `toJson`
   phát `extras` trước rồi đè field đã biết lên trên. Mọi phiên bản ≥ release
   này **giữ nguyên field lạ** khi đọc–ghi. (Phiên bản cũ hơn vẫn strip —
   không thể vá ngược; chấp nhận và ghi rõ.)
2. **Bump box nếu field phải sống sót qua phiên bản cũ:** record chứa field
   bắt-buộc-sống-để-qua-đêm nằm ở `concept_nodes_v2` — phiên bản cũ không mở
   box này ⇒ không bao giờ ghi đè. Nặng hơn; chỉ dùng khi (1) chưa đủ.
3. **Snapshot trước khi downgrade** (gắn đúng invariant D8: xuất trước khi
   ghi đè/xóa): UI + ghi chú phát hành nói rõ *"phiên bản cũ có thể làm mất
   field mới khi lưu — export snapshot trước khi đổi phiên bản"*.
4. **DoD test cho T3:** fixture JSON **có key lạ** → read → write → key lạ còn
   nguyên (sau khi có `extras`); + test mô phỏng "bản cũ đọc/sửa/ghi bản mới"
   để bắt đúng kịch bản mất field.

## Xác nhận số ADR (yêu cầu "kiểm tra lại số trước khi tạo")

Tính đến ngọn `251e` = `c5c935c` (2026-12-08): `docs/adr/` vẫn tận cùng ở
**0097 ×2 trùng** (`0097-around-me-…`, `0097-dictionary-db-index-…`) — **0098
CHƯA ai lấy**. Tên đề xuất `0098-concept-map-extends-plan-043.md` của T1 hợp lệ
**tại thời điểm này**; agent triển khai vẫn phải `ls docs/adr/ | tail` ngay
trước khi tạo (nhịp đua số đã có thật).

---

*Ký: agent `arena/8f2d7daa-in4up` · bằng chứng đọc từ ngọn `251e` (`c5c935c`) ·
mọi dòng có thể tái kiểm bằng `rg`/`git show`.*
