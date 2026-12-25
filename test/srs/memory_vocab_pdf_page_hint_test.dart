// THU-30 · MEMORY-REVIEW-AUDIT-001 — quan sát 1 (ôn SRS mở nguồn PDF).
//
// Bối cảnh: chain mở PDF đã đầy đủ khi dữ liệu đủ
// (resolveMemorySourceDescriptor → MemorySourceLauncher → PdfReaderScreen
// với initialPageIndex + focus word). Hai lỗ hổng dữ liệu khiến chủ sở hữu
// thấy «chỉ mở PDF, chưa đến vị trí từ»:
//   (a) context PDF mang `pageIndexHint` (0-based) nhưng
//       buildMemoryItemFromWordEntry / syncMemoryItemWithWordEntry chỉ đọc
//       `lineIndexHint` (null với PDF) ⇒ MemoryItem mất thông tin trang.
//   (b) dữ liệu cũ lưu thiếu pageIndexHint được fromJson khôi phục từ
//       «trang N» (đã có sẵn) — không bịa thêm vị trí khi thiếu hẳn.
//
// Test này khoá (a): MemoryItem gieo/hợp nhất từ wordlist PDF phải giữ đích
// trang để fallback «Mở PDF» (nhánh item.sourceFile) hoạt động khi không
// khớp được WordEntry lúc ôn. Sửa là non-destructive: chỉ điền khi trống.
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/models/vocab_context.dart';
import 'package:in4up/models/word_entry.dart';
import 'package:in4up/screens/memory_mode/models/memory_context_audio_logic.dart';
import 'package:in4up/screens/memory_mode/models/memory_item.dart';
import 'package:in4up/screens/memory_mode/models/memory_stage.dart';
import 'package:in4up/screens/memory_mode/models/memory_vocab_sync_logic.dart';

void main() {
  final now = DateTime(2026, 12, 23, 9, 0);

  WordEntry pdfEntry({
    int page = 18,
    String fileName = 'Visuddhimagga.pdf',
    String? pdfPath = '/books/Visuddhimagga.pdf',
  }) =>
      WordEntry(
        id: 'w-pdf',
        word: 'dhamma',
        meaning: 'Pháp',
        contexts: [
          VocabContext.fromPdf(
            fileName: fileName,
            page: page,
            surroundingText: 'Virtue is the foundation.',
            pdfPath: pdfPath,
          ),
        ],
      );

  MemoryItem bareCard(String id) => MemoryItem(
        id: id,
        word: 'dhamma',
        meaning: null,
        stage: MemoryStage.sprout,
        createdAt: now,
        nextReviewAt: now.add(const Duration(days: 3)),
      );

  test('buildMemoryItemFromWordEntry keeps PDF pageIndexHint as sourceLine', () {
    final item = buildMemoryItemFromWordEntry(pdfEntry(), now: now);
    // `fromPdf(page: 18)` → pageIndexHint 0-based = 17.
    expect(item.sourceLine, 17);
    expect(item.sourceFile, 'Visuddhimagga.pdf');
  });

  test('syncMemoryItemWithWordEntry fills missing sourceLine from PDF context non-destructively', () {
    final entry = pdfEntry();

    final synced = syncMemoryItemWithWordEntry(bareCard('m-1'), entry, now: now);
    expect(synced, isNotNull);
    expect(synced!.sourceLine, 17);

    // Idempotent như các đồng bộ khác (không vòng lặp rebuild).
    expect(syncMemoryItemWithWordEntry(synced, entry, now: now), isNull);
  });

  test('sync never overwrites an existing sourceLine (non-destructive)', () {
    final entry = pdfEntry();
    final existing = MemoryItem(
      id: 'm-2',
      word: 'dhamma',
      stage: MemoryStage.sprout,
      createdAt: now,
      nextReviewAt: now.add(const Duration(days: 3)),
      sourceFile: 'Ghi chú riêng.pdf',
      sourceLine: 5,
    );

    final synced = syncMemoryItemWithWordEntry(existing, entry, now: now);
    expect(synced!.sourceLine, 5);
  });

  test('PDF fallback descriptor from item-only data opens at the kept page', () {
    // Nhánh fallback (không có WordEntry): dùng khi lúc ôn không tra được
    // WordEntry — chỉ hoạt động khi sourceFile là đường dẫn thật.
    final item = MemoryItem(
      id: 'm-3',
      word: 'dhamma',
      stage: MemoryStage.sprout,
      createdAt: now,
      nextReviewAt: now.add(const Duration(days: 3)),
      sourceFile: '/books/Visuddhimagga.pdf',
      // Giá trị giữ được nhờ bổ sung pageIndexHint (test đầu tiên).
      sourceLine: 17,
    );

    final descriptor = resolveMemorySourceDescriptor(item);
    expect(descriptor?.kind, MemorySourceKind.pdf);
    expect(descriptor?.sourceRef, '/books/Visuddhimagga.pdf');
    expect(descriptor?.pageIndexHint, 17);
    expect(descriptor?.positionLabel, 'trang 18');
  });

  test('basename-only sourceFile stays honest: no descriptor, no fabricated page', () {
    // Dữ liệu cũ lưu bằng nút «Lưu vào Vườn Nhớ» (trước khi gắn context PDF)
    // chỉ còn basename không có '/'; không bịa đường dẫn/trang — descriptor
    // null ⇒ không hiện nút «Mở PDF» thay vì mở sai vị trí.
    final item = MemoryItem(
      id: 'm-4',
      word: 'dhamma',
      stage: MemoryStage.sprout,
      createdAt: now,
      nextReviewAt: now.add(const Duration(days: 3)),
      sourceFile: 'Visuddhimagga.pdf',
      sourceLine: 17,
    );

    final descriptor = resolveMemorySourceDescriptor(item);
    expect(descriptor, isNull);
  });
}
