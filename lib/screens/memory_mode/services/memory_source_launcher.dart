// lib/screens/memory_mode/services/memory_source_launcher.dart
//
// ADR-0069 (D3) · PLAN-063 (P2.2) · Quy tắc vàng #3:
// Mở lại đúng nguồn bài học từ Thẻ Nhớ (Vườn Nhớ / Flashcard / WordDetailSheet):
//   • Audio Clip  → nạp bài vào PlayerProvider tại mốc `audioStart`, đặt lặp
//                   câu `[audioStart..audioEnd]` (nếu có) và chuyển sang Tab Hiểu.
//   • PDF         → mở PdfReaderScreen đúng trang + tô sáng từ.
//   • Web         → mở WebReaderScreen đúng URL + từ khóa.
//   • Văn bản     → nạp TextProvider tại dòng gốc và chuyển sang Tab Đọc.
//   • Cabin       → mở CabinSessionReviewScreen đúng câu nguồn.
//   • Tipiṭaka    → mở TipitakaReaderScreen đúng đoạn kinh.
//
// An toàn thiết bị (Quy tắc vàng #3): nếu tệp gốc không còn trên thiết bị này,
// hiện thông báo nhẹ và bảo toàn nguyên vẹn thẻ ôn tập, không ném ngoại lệ.

import 'dart:io';

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/navigation/shell_navigation_request.dart';
import 'package:provider/provider.dart';

import '../../../features/cabin/screens/cabin_session_review_screen.dart';
import '../../../features/cabin/services/cabin_study_bridge.dart';
import '../../../features/cabin/services/cabin_vocab_bridge.dart';
import '../../../features/ocr/ocr_flow.dart';
import '../../../features/ocr/ocr_service.dart';
import '../../../features/pdf_reader/pdf_reader_screen.dart';
import '../../../features/tipitaka/screens/reader_screen.dart';
import '../../../features/tipitaka/services/tipitaka_source_resolver.dart';
import '../../../features/web_reader/web_reader_screen.dart';
import '../../../providers/player_provider.dart';
import '../../../providers/text_provider.dart';
import '../../../services/text_library_service.dart';
import '../models/memory_context_audio_logic.dart';
import '../models/memory_item.dart';

class MemorySourceLauncher {
  MemorySourceLauncher._();

  /// Seam cho widget test kiểm chứng điều hướng nguồn mà không cần I/O thật.
  static Future<bool> Function(
    BuildContext context,
    MemorySourceDescriptor descriptor,
    MemoryItem item,
  )? openOverride;

  static Future<bool> open(
    BuildContext context, {
    required MemorySourceDescriptor descriptor,
    required MemoryItem item,
    bool popSheetFirst = false,
  }) async {
    final override = openOverride;
    if (override != null) {
      if (popSheetFirst && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
      return override(context, descriptor, item);
    }

    final messenger = ScaffoldMessenger.maybeOf(context);
    final navigator = Navigator.of(context);

    void notifyMissingSource() {
      messenger?.hideCurrentSnackBar();
      messenger?.showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(
            context.uiText(
              'Không tìm thấy câu nguồn trên thiết bị này. Bản sao ôn tập vẫn được giữ.',
            ),
          ),
        ),
      );
    }

    switch (descriptor.kind) {
      case MemorySourceKind.audioClip:
        final file = File(descriptor.sourceRef);
        if (!file.existsSync()) {
          notifyMissingSource();
          return false;
        }
        final player = Provider.of<PlayerProvider?>(context, listen: false);
        if (player == null) {
          notifyMissingSource();
          return false;
        }
        if (popSheetFirst && navigator.canPop()) {
          navigator.pop();
        }
        final start = descriptor.audioStart ?? Duration.zero;
        final end = descriptor.audioEnd;
        await player.loadSong(
          path: descriptor.sourceRef,
          title: descriptor.displayTitle,
          autoPlay: false,
          initialPosition: start,
        );
        if (end != null && end > start) {
          player.setLoop(
            start,
            end,
            repeatCount: player.maxLoopCount,
            gapSeconds: player.gapDuration,
            startImmediately: false,
          );
        }
        ShellNavigationRequest.openUnderstand();
        return true;

      case MemorySourceKind.pdf:
        if (!File(descriptor.sourceRef).existsSync()) {
          notifyMissingSource();
          return false;
        }
        if (popSheetFirst && navigator.canPop()) {
          navigator.pop();
        }
        await navigator.push(
          MaterialPageRoute<void>(
            builder: (_) => PdfReaderScreen(
              pdfPath: descriptor.sourceRef,
              initialPageIndex: descriptor.pageIndexHint,
              initialFocusWord: item.word,
              initialFocusContext: descriptor.vocabContext,
            ),
          ),
        );
        return true;

      case MemorySourceKind.web:
        if (popSheetFirst && navigator.canPop()) {
          navigator.pop();
        }
        await navigator.push(
          MaterialPageRoute<void>(
            builder: (_) => WebReaderScreen(
              initialUrl: descriptor.sourceRef,
              initialFocusTerm: item.word,
              initialFocusContext: descriptor.vocabContext,
            ),
          ),
        );
        return true;

      case MemorySourceKind.localText:
        if (!File(descriptor.sourceRef).existsSync()) {
          notifyMissingSource();
          return false;
        }
        final tp = Provider.of<TextProvider?>(context, listen: false);
        if (tp == null) return false;
        final loaded = await tp.loadTextFile(
          descriptor.sourceRef,
          title: descriptor.displayTitle,
        );
        if (!loaded) {
          notifyMissingSource();
          return false;
        }
        if (descriptor.lineIndexHint != null && tp.lines.isNotEmpty) {
          final target =
              descriptor.lineIndexHint!.clamp(0, tp.lines.length - 1);
          tp.focusLineCue(target);
        }
        if (popSheetFirst && navigator.canPop()) {
          navigator.pop();
        }
        ShellNavigationRequest.openRead();
        return true;

      case MemorySourceKind.cloudText:
        final tp = Provider.of<TextProvider?>(context, listen: false);
        if (tp == null) return false;
        final entry = await TextLibraryService().getById(descriptor.sourceRef);
        if (entry == null) {
          notifyMissingSource();
          return false;
        }
        tp.loadFromString(
          entry.content,
          title: entry.title,
          sourceType: TextSourceType.cloud,
          cloudId: entry.id,
          category: entry.category,
        );
        if (descriptor.lineIndexHint != null && tp.lines.isNotEmpty) {
          final target =
              descriptor.lineIndexHint!.clamp(0, tp.lines.length - 1);
          tp.focusLineCue(target);
        }
        if (popSheetFirst && navigator.canPop()) {
          navigator.pop();
        }
        ShellNavigationRequest.openRead();
        return true;

      case MemorySourceKind.ocrImage:
        if (!File(descriptor.sourceRef).existsSync()) {
          notifyMissingSource();
          return false;
        }
        if (!OcrService.instance.isAvailable) {
          messenger?.showSnackBar(
            SnackBar(
              content: Text(context.uiText('OCR chỉ chạy trên Android/iOS')),
              behavior: SnackBarBehavior.floating,
            ),
          );
          return false;
        }
        final loaded = await OcrFlow.startWithImage(
          context,
          descriptor.sourceRef,
        );
        if (!loaded) return false;
        if (popSheetFirst && navigator.canPop()) {
          navigator.pop();
        }
        ShellNavigationRequest.openRead();
        return true;

      case MemorySourceKind.cabin:
        final ctx = descriptor.vocabContext;
        final anchor = ctx != null ? CabinVocabBridge.source(ctx) : null;
        if (anchor == null) {
          notifyMissingSource();
          return false;
        }
        final session = await const CabinStudyBridge().resolve(anchor);
        if (session == null) {
          notifyMissingSource();
          return false;
        }
        if (popSheetFirst && navigator.canPop()) {
          navigator.pop();
        }
        await navigator.push(
          MaterialPageRoute<void>(
            builder: (_) => CabinSessionReviewScreen(
              session: session,
              focusSource: anchor,
              focusText: ctx != null ? CabinVocabBridge.textFocus(ctx) : null,
            ),
          ),
        );
        return true;

      case MemorySourceKind.tipitaka:
        final anchor = descriptor.tipitakaAnchor;
        if (anchor == null) {
          notifyMissingSource();
          return false;
        }
        final location = await const TipitakaSourceResolver().resolve(anchor);
        if (location == null) {
          notifyMissingSource();
          return false;
        }
        if (popSheetFirst && navigator.canPop()) {
          navigator.pop();
        }
        await navigator.push(
          MaterialPageRoute<void>(
            builder: (_) => TipitakaReaderScreen(
              bookId: location.bookId,
              bookCode: location.bookCode,
              bookName: location.bookName,
              initialSegmentId: location.segment.id,
            ),
          ),
        );
        return true;
    }
  }
}
