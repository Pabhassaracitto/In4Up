// lib/screens/memory_mode/models/memory_context_audio_logic.dart
//
// ADR-0069 (D3) · PLAN-063 (P2.2 — REMEMBER-NATIVE-AUDIO-P2):
// Logic thuần (không phụ thuộc plugin/IO) cho:
//   1. Phân giải đoạn cắt âm thanh gốc `[audioStart..audioEnd]` từ MemoryItem
//      hoặc VocabContext đi kèm của WordEntry.
//   2. Ánh xạ mã ngôn ngữ bài học sang chuẩn `BCP-47` cho TTS dự phòng khi thẻ
//      không có audio gốc hoặc tệp gốc không còn trên thiết bị.
//   3. Phân giải liên kết mở lại đúng nguồn bài học (Quy tắc vàng #3):
//      Audio Clip (Tab Hiểu/Nghe) · PDF (trang) · Web (URL) · Văn bản (dòng) ·
//      Cabin · Kinh điển Tipiṭaka.

import '../../../models/tipitaka_source_anchor.dart';
import '../../../models/vocab_context.dart';
import '../../../models/word_entry.dart';
import 'memory_item.dart';

/// Đoạn cắt âm thanh người thật gốc đã phân giải cho một thẻ nhớ.
class MemoryResolvedAudioClip {
  final String audioPath;
  final Duration? start;
  final Duration? end;
  final String? sourceLabel;

  const MemoryResolvedAudioClip({
    required this.audioPath,
    this.start,
    this.end,
    this.sourceLabel,
  });

  bool get hasBoundedSegment =>
      start != null &&
      end != null &&
      start! >= Duration.zero &&
      end! > start!;

  String? get formattedRange => formatAudioClipRange(start, end);
}

/// Phân loại nguồn bài học gốc để mở lại 1 chạm (Quy tắc vàng #3).
enum MemorySourceKind {
  audioClip,
  pdf,
  web,
  localText,
  cloudText,
  ocrImage,
  cabin,
  tipitaka,
}

/// Bản mô tả nguồn gốc bài học đã hợp nhất giữa [MemoryItem] và [WordEntry].
class MemorySourceDescriptor {
  final MemorySourceKind kind;
  final String sourceRef;
  final String displayTitle;
  final String? positionLabel;
  final String actionLabel;
  final Duration? audioStart;
  final Duration? audioEnd;
  final int? pageIndexHint;
  final int? lineIndexHint;
  final VocabContext? vocabContext;
  final TipitakaSourceAnchor? tipitakaAnchor;

  const MemorySourceDescriptor({
    required this.kind,
    required this.sourceRef,
    required this.displayTitle,
    required this.actionLabel,
    this.positionLabel,
    this.audioStart,
    this.audioEnd,
    this.pageIndexHint,
    this.lineIndexHint,
    this.vocabContext,
    this.tipitakaAnchor,
  });
}

/// Định dạng mốc thời gian ngắn gọn `mm:ss` (hoặc `h:mm:ss` nếu >= 1 giờ).
String formatAudioClipTimestamp(Duration duration) {
  final safeSeconds = duration.inSeconds < 0 ? 0 : duration.inSeconds;
  final hours = safeSeconds ~/ 3600;
  final minutes = (safeSeconds % 3600) ~/ 60;
  final seconds = safeSeconds % 60;
  final mm = minutes.toString().padLeft(2, '0');
  final ss = seconds.toString().padLeft(2, '0');
  if (hours > 0) {
    return '$hours:$mm:$ss';
  }
  return '$mm:$ss';
}

/// Định dạng khoảng cắt âm thanh `mm:ss – mm:ss` (hoặc `mm:ss` nếu chỉ có mốc đầu).
String? formatAudioClipRange(Duration? start, Duration? end) {
  if (start == null) return null;
  if (end != null && end > start) {
    return '${formatAudioClipTimestamp(start)} – ${formatAudioClipTimestamp(end)}';
  }
  return formatAudioClipTimestamp(start);
}

/// Kiểm tra tính hợp lệ về mặt logic của đoạn cắt âm thanh trước khi gọi player.
bool isValidAudioClipRange({
  required String? audioPath,
  Duration? start,
  Duration? end,
}) {
  final trimmed = (audioPath ?? '').trim();
  if (trimmed.isEmpty) return false;
  if (start != null && start < Duration.zero) return false;
  if (start != null && end != null && end <= start) return false;
  return true;
}

/// Chuẩn hóa mã ngôn ngữ của từ vựng sang thẻ `BCP-47` cho TTS fallback.
/// Trả về `'auto'` khi chưa xác định hoặc ngôn ngữ cổ (`pi` — Pāli) để
/// `TtsService` tự đối sánh giọng phù hợp nhất trên thiết bị.
String resolveBcp47LanguageTag(String? rawLanguage) {
  final raw = (rawLanguage ?? '').trim();
  if (raw.isEmpty) return 'auto';

  final normalized = raw.replaceAll('_', '-');
  final lower = normalized.toLowerCase();
  if (lower == 'auto' || lower == 'pi' || lower == 'pali') {
    return 'auto';
  }

  // Nếu đã là dạng BCP-47 có vùng (vd: en-US, zh-TW, en-GB) thì chuẩn hóa hoa-thường.
  final parts = normalized.split('-').where((p) => p.isNotEmpty).toList();
  if (parts.length >= 2 && parts[0].length >= 2 && parts[1].length == 2) {
    return '${parts[0].toLowerCase()}-${parts[1].toUpperCase()}';
  }

  switch (lower) {
    case 'en':
      return 'en-US';
    case 'vi':
      return 'vi-VN';
    case 'ja':
    case 'jp':
      return 'ja-JP';
    case 'zh':
    case 'zh-hans':
      return 'zh-CN';
    case 'zh-hant':
      return 'zh-TW';
    case 'ko':
    case 'kr':
      return 'ko-KR';
    case 'fr':
      return 'fr-FR';
    case 'de':
      return 'de-DE';
    case 'es':
      return 'es-ES';
    case 'ru':
      return 'ru-RU';
    case 'hi':
      return 'hi-IN';
    case 'th':
      return 'th-TH';
    case 'si':
      return 'si-LK';
    case 'my':
      return 'my-MM';
    default:
      return 'auto';
  }
}

/// Phân giải đoạn cắt âm thanh gốc ưu tiên của thẻ nhớ:
/// 1. `MemoryItem.audioPath` (`[audioStart..audioEnd]`) nếu hợp lệ.
/// 2. Ngữ cảnh gần nhất có đính audio clip trong `WordEntry.contexts`.
MemoryResolvedAudioClip? resolveMemoryAudioClip(
  MemoryItem item, {
  WordEntry? entry,
}) {
  if (isValidAudioClipRange(
    audioPath: item.audioPath,
    start: item.audioStart,
    end: item.audioEnd,
  )) {
    return MemoryResolvedAudioClip(
      audioPath: item.audioPath!.trim(),
      start: item.audioStart,
      end: item.audioEnd,
      sourceLabel: (item.sourceFile ?? '').trim().isEmpty
          ? _basename(item.audioPath!)
          : item.sourceFile!.trim(),
    );
  }

  if (entry != null && entry.contexts.isNotEmpty) {
    final sorted = List<VocabContext>.from(entry.contexts)
      ..sort((a, b) => b.encounteredAt.compareTo(a.encounteredAt));
    for (final ctx in sorted) {
      final path = ctx.resolvedAudioPath;
      final start = ctx.audioStartDuration;
      final end = ctx.audioEndDuration;
      if (isValidAudioClipRange(audioPath: path, start: start, end: end)) {
        return MemoryResolvedAudioClip(
          audioPath: path!,
          start: start,
          end: end,
          sourceLabel: (ctx.sourceName ?? '').trim().isEmpty
              ? _basename(path)
              : ctx.sourceName!.trim(),
        );
      }
    }
  }

  return null;
}

/// Phân giải nguồn gốc bài học khả mở (Quy tắc vàng #3) cho một thẻ nhớ.
MemorySourceDescriptor? resolveMemorySourceDescriptor(
  MemoryItem item, {
  WordEntry? entry,
}) {
  // 1. Ưu tiên ngữ cảnh giàu metadata trong WordEntry (nếu có).
  if (entry != null) {
    if (entry.contexts.isNotEmpty) {
      final sorted = List<VocabContext>.from(entry.contexts)
        ..sort((a, b) => b.encounteredAt.compareTo(a.encounteredAt));
      for (final ctx in sorted) {
        final fromCtx = _descriptorFromVocabContext(ctx);
        if (fromCtx != null) return fromCtx;
      }
    }

    final tipitaka = entry.latestTipitakaAnchor;
    if (tipitaka != null) {
      final title = tipitaka.reference.trim().isNotEmpty
          ? tipitaka.reference.trim()
          : tipitaka.bookCode.trim();
      return MemorySourceDescriptor(
        kind: MemorySourceKind.tipitaka,
        sourceRef: tipitaka.stableKey,
        displayTitle: title.isEmpty ? 'Tipiṭaka' : title,
        positionLabel: tipitaka.paragraphNo != null
            ? 'đoạn ${tipitaka.paragraphNo}'
            : null,
        actionLabel: 'Mở nguồn Tipiṭaka',
        tipitakaAnchor: tipitaka,
      );
    }
  }

  // 2. Fallback sang dữ liệu nguồn lưu trực tiếp trên MemoryItem.
  final ownAudio = (item.audioPath ?? '').trim();
  if (ownAudio.isNotEmpty) {
    final title = (item.sourceFile ?? '').trim().isNotEmpty
        ? item.sourceFile!.trim()
        : _basename(ownAudio);
    return MemorySourceDescriptor(
      kind: MemorySourceKind.audioClip,
      sourceRef: ownAudio,
      displayTitle: title,
      positionLabel: formatAudioClipRange(item.audioStart, item.audioEnd) ??
          (item.sourceLine != null ? 'dòng ${item.sourceLine! + 1}' : null),
      actionLabel: 'Mở đoạn nghe',
      audioStart: item.audioStart,
      audioEnd: item.audioEnd,
      lineIndexHint: item.sourceLine,
    );
  }

  final ownSource = (item.sourceFile ?? '').trim();
  if (_looksLikeFilePathOrUrl(ownSource)) {
    final lower = ownSource.toLowerCase();
    if (lower.startsWith('http://') || lower.startsWith('https://')) {
      return MemorySourceDescriptor(
        kind: MemorySourceKind.web,
        sourceRef: ownSource,
        displayTitle: ownSource,
        actionLabel: 'Mở Web',
      );
    }
    if (lower.endsWith('.pdf')) {
      return MemorySourceDescriptor(
        kind: MemorySourceKind.pdf,
        sourceRef: ownSource,
        displayTitle: _basename(ownSource),
        pageIndexHint: item.sourceLine,
        positionLabel:
            item.sourceLine != null ? 'trang ${item.sourceLine! + 1}' : null,
        actionLabel: 'Mở PDF',
      );
    }
    if (_looksLikeTextExtension(lower)) {
      return MemorySourceDescriptor(
        kind: MemorySourceKind.localText,
        sourceRef: ownSource,
        displayTitle: _basename(ownSource),
        lineIndexHint: item.sourceLine,
        positionLabel:
            item.sourceLine != null ? 'dòng ${item.sourceLine! + 1}' : null,
        actionLabel: 'Mở vào Đọc',
      );
    }
  }

  return null;
}

MemorySourceDescriptor? _descriptorFromVocabContext(VocabContext ctx) {
  final audioPath = ctx.resolvedAudioPath;
  if (audioPath != null && audioPath.isNotEmpty) {
    final title = (ctx.sourceName ?? '').trim().isNotEmpty
        ? ctx.sourceName!.trim()
        : _basename(audioPath);
    return MemorySourceDescriptor(
      kind: MemorySourceKind.audioClip,
      sourceRef: audioPath,
      displayTitle: title,
      positionLabel: ctx.pageOrPosition ??
          formatAudioClipRange(ctx.audioStartDuration, ctx.audioEndDuration),
      actionLabel: 'Mở đoạn nghe',
      audioStart: ctx.audioStartDuration,
      audioEnd: ctx.audioEndDuration,
      lineIndexHint: ctx.lineIndexHint,
      vocabContext: ctx,
    );
  }

  if (!ctx.canReopenSource) return null;
  final ref = ctx.sourceRef!.trim();
  final type = ctx.sourceRefType!.trim();
  final title = (ctx.sourceName ?? '').trim().isNotEmpty
      ? ctx.sourceName!.trim()
      : _basename(ref);

  switch (type) {
    case 'pdfPath':
      return MemorySourceDescriptor(
        kind: MemorySourceKind.pdf,
        sourceRef: ref,
        displayTitle: title,
        positionLabel: ctx.pageOrPosition,
        actionLabel: 'Mở PDF',
        pageIndexHint: ctx.pageIndexHint ??
            (ctx.numericPositionHint != null
                ? ctx.numericPositionHint! - 1
                : null),
        vocabContext: ctx,
      );
    case 'webUrl':
      return MemorySourceDescriptor(
        kind: MemorySourceKind.web,
        sourceRef: ref,
        displayTitle: title,
        positionLabel: ctx.pageOrPosition,
        actionLabel: 'Mở Web',
        vocabContext: ctx,
      );
    case 'localText':
      return MemorySourceDescriptor(
        kind: MemorySourceKind.localText,
        sourceRef: ref,
        displayTitle: title,
        positionLabel: ctx.pageOrPosition,
        actionLabel: 'Mở vào Đọc',
        lineIndexHint: ctx.lineIndexHint ??
            (ctx.numericPositionHint != null
                ? ctx.numericPositionHint! - 1
                : null),
        vocabContext: ctx,
      );
    case 'cloudText':
      return MemorySourceDescriptor(
        kind: MemorySourceKind.cloudText,
        sourceRef: ref,
        displayTitle: title,
        positionLabel: ctx.pageOrPosition,
        actionLabel: 'Mở vào Đọc',
        lineIndexHint: ctx.lineIndexHint ??
            (ctx.numericPositionHint != null
                ? ctx.numericPositionHint! - 1
                : null),
        vocabContext: ctx,
      );
    case 'ocrImage':
      return MemorySourceDescriptor(
        kind: MemorySourceKind.ocrImage,
        sourceRef: ref,
        displayTitle: title,
        positionLabel: ctx.pageOrPosition,
        actionLabel: 'Quét lại ảnh',
        vocabContext: ctx,
      );
    case 'cabinSession':
      return MemorySourceDescriptor(
        kind: MemorySourceKind.cabin,
        sourceRef: ref,
        displayTitle: title,
        positionLabel: ctx.pageOrPosition,
        actionLabel: 'Về câu nguồn Cabin',
        vocabContext: ctx,
      );
    default:
      return null;
  }
}

String _basename(String path) {
  final normalized = path.replaceAll('\\', '/').trim();
  if (normalized.isEmpty) return path;
  final parts = normalized.split('/').where((p) => p.isNotEmpty).toList();
  return parts.isEmpty ? normalized : parts.last;
}

bool _looksLikeFilePathOrUrl(String value) {
  if (value.isEmpty) return false;
  return value.contains('/') ||
      value.contains('\\') ||
      value.startsWith('http://') ||
      value.startsWith('https://');
}

bool _looksLikeTextExtension(String lowerPath) {
  return lowerPath.endsWith('.txt') ||
      lowerPath.endsWith('.md') ||
      lowerPath.endsWith('.markdown') ||
      lowerPath.endsWith('.lrc') ||
      lowerPath.endsWith('.srt') ||
      lowerPath.endsWith('.docx');
}
