import 'package:flutter/material.dart';

/// One exact source fragment belonging to a possibly discontinuous selection.
/// Offsets are half-open UTF-16 ranges; PDF rects remain in stored PDF y-up
/// coordinates without normalization.
@immutable
class VocabSourceSpan {
  const VocabSourceSpan({
    this.pageIndexHint,
    this.startOffset,
    this.endOffset,
    this.anchorText,
    this.rectHint,
  });

  final int? pageIndexHint;
  final int? startOffset;
  final int? endOffset;
  final String? anchorText;
  final Rect? rectHint;

  Map<String, dynamic> toJson() => {
        'pageIndexHint': pageIndexHint,
        'startOffset': startOffset,
        'endOffset': endOffset,
        'anchorText': anchorText,
        'rectHint': rectHint == null
            ? null
            : {
                'left': rectHint!.left,
                'top': rectHint!.top,
                'right': rectHint!.right,
                'bottom': rectHint!.bottom,
              },
      };

  factory VocabSourceSpan.fromJson(Map<String, dynamic> json) {
    final raw = json['rectHint'];
    final rect = raw is Map ? Map<String, dynamic>.from(raw) : null;
    return VocabSourceSpan(
      pageIndexHint: (json['pageIndexHint'] as num?)?.toInt(),
      startOffset: (json['startOffset'] as num?)?.toInt(),
      endOffset: (json['endOffset'] as num?)?.toInt(),
      anchorText: json['anchorText'] as String?,
      rectHint: rect == null
          ? null
          : Rect.fromLTRB(
              (rect['left'] as num?)?.toDouble() ?? 0,
              (rect['top'] as num?)?.toDouble() ?? 0,
              (rect['right'] as num?)?.toDouble() ?? 0,
              (rect['bottom'] as num?)?.toDouble() ?? 0,
            ),
    );
  }
}

/// Ngữ cảnh gặp từ vựng.
/// Mỗi lần user gặp lại từ ở nguồn/vị trí mới → tạo 1 VocabContext.
/// Nguyên tắc Context-Accumulation: nhiều context = từ quan trọng hơn.
class VocabContext {
  final String id;
  final String sourceType; // 'pdf', 'web', 'youtube', 'manual', 'clipboard', 'story', 'ocr'
  final String? sourceName; // "ML_101.pdf", "https://...", "YouTube: TED Talk"
  final String? pageOrPosition; // "trang 42", "02:15", "dòng 3"
  final String? sourceRef; // reopenable ref: path / url / cloud id if available
  final String? sourceRefType; // pdfPath | webUrl | localText | cloudText | ocrImage | ocrDocument
  final String surroundingText; // Câu/đoạn văn chứa từ
  final DateTime encounteredAt;

  /// Precision metadata cho phase 10.
  final String? anchorText;
  final int? pageIndexHint;
  final int? lineIndexHint;
  final int? textStartOffset;
  final int? textEndOffset;
  final double? scrollProgressHint;
  final Rect? rectHint;

  /// All exact source fragments for selections spanning disjoint text runs.
  /// Legacy top-level anchor fields continue to store the primary span.
  final List<VocabSourceSpan> sourceSpans;

  /// ADR-0069 · PLAN-063 (P2.2) — móc đoạn âm thanh người thật gốc
  /// `[audioStartMs..audioEndMs]` của câu chứa từ (additive, dữ liệu cũ đọc null).
  final String? audioPath;
  final int? audioStartMs;
  final int? audioEndMs;

  const VocabContext({
    required this.id,
    required this.sourceType,
    this.sourceName,
    this.pageOrPosition,
    this.sourceRef,
    this.sourceRefType,
    required this.surroundingText,
    required this.encounteredAt,
    this.anchorText,
    this.pageIndexHint,
    this.lineIndexHint,
    this.textStartOffset,
    this.textEndOffset,
    this.scrollProgressHint,
    this.rectHint,
    this.sourceSpans = const [],
    this.audioPath,
    this.audioStartMs,
    this.audioEndMs,
  });

  bool get hasAudioClip {
    final resolvedPath = (audioPath ?? '').trim().isNotEmpty
        ? audioPath!.trim()
        : (sourceRefType == 'audioClip' ? (sourceRef ?? '').trim() : '');
    return resolvedPath.isNotEmpty;
  }

  String? get resolvedAudioPath {
    if ((audioPath ?? '').trim().isNotEmpty) return audioPath!.trim();
    if (sourceRefType == 'audioClip' && (sourceRef ?? '').trim().isNotEmpty) {
      return sourceRef!.trim();
    }
    return null;
  }

  Duration? get audioStartDuration =>
      audioStartMs == null ? null : Duration(milliseconds: audioStartMs!);

  Duration? get audioEndDuration =>
      audioEndMs == null ? null : Duration(milliseconds: audioEndMs!);

  /// Source name remains user/document content; generated position labels are
  /// exposed separately so presentation code can localize only that UI value.
  String get displaySourceName {
    if (sourceName != null && sourceName!.isNotEmpty) {
      return sourceName!.length > 30
          ? '${sourceName!.substring(0, 27)}...'
          : sourceName!;
    }
    return sourceType;
  }

  bool get hasGeneratedPositionLabel =>
      sourceType == 'pdf' || sourceType == 'story';

  /// Backward-compatible unlocalized summary. New UI should localize a
  /// generated [pageOrPosition] before passing it to [composeDisplaySource].
  String get displaySource => composeDisplaySource(pageOrPosition);

  String composeDisplaySource(String? displayPosition) {
    if (sourceName != null &&
        sourceName!.isNotEmpty &&
        displayPosition != null &&
        displayPosition.isNotEmpty) {
      return '$displaySourceName, $displayPosition';
    }
    return displaySourceName;
  }

  /// Icon theo loại nguồn
  String get sourceIcon {
    switch (sourceType) {
      case 'pdf':
        return '📄';
      case 'web':
        return '🌐';
      case 'youtube':
        return '▶️';
      case 'clipboard':
        return '📋';
      case 'story':
        return '📖';
      case 'tipitaka':
        return '📜';
      case 'cabin':
      case 'listen':
      case 'understand':
        return '🎧';
      case 'ocr':
        // Nguồn ảnh đã quét chữ (ADR-0009 · OCR-001).
        return '📷';
      default:
        return '✏️';
    }
  }

  bool get canReopenSource =>
      sourceRef != null &&
      sourceRef!.trim().isNotEmpty &&
      sourceRefType != null &&
      sourceRefType!.trim().isNotEmpty;

  String get reopenActionLabel {
    switch (sourceRefType) {
      case 'pdfPath':
        return 'Mở PDF';
      case 'webUrl':
        return 'Mở Web';
      case 'localText':
      case 'cloudText':
        return 'Mở vào Đọc';
      case 'audioClip':
        return 'Mở đoạn nghe';
      case 'tipitaka':
        return 'Mở nguồn Tipiṭaka';
      case 'ocrDocument':
        return 'Mở bản quét đã lưu';
      case 'ocrImage':
        // ADR-0009 · OCR-001: nguồn là ẢNH đã quét, không phải file text —
        // mở lại nghĩa là chạy OCR lại trên ảnh đó. Không dùng 'localText'
        // vì đường đó readAsString() trên JPEG → throw.
        return 'Quét lại ảnh';
      default:
        return 'Mở lại';
    }
  }

  int? get numericPositionHint {
    final raw = pageOrPosition ?? '';
    final match = RegExp(r'(\d+)').firstMatch(raw);
    if (match == null) return null;
    return int.tryParse(match.group(1)!);
  }

  bool get hasTextRangeHint =>
      textStartOffset != null &&
      textEndOffset != null &&
      textEndOffset! > textStartOffset!;

  bool get hasRectHint => rectHint != null && !rectHint!.isEmpty;

  bool get hasPreciseAnchor =>
      hasTextRangeHint ||
      hasRectHint ||
      pageIndexHint != null ||
      lineIndexHint != null ||
      scrollProgressHint != null ||
      (anchorText ?? '').trim().isNotEmpty;

  List<String> get precisionSummaryParts {
    final parts = <String>[];
    if (pageIndexHint != null) parts.add('trang ${pageIndexHint! + 1}');
    if (lineIndexHint != null) parts.add('dòng ${lineIndexHint! + 1}');
    if (hasTextRangeHint) {
      parts.add('offset $textStartOffset-$textEndOffset');
    }
    if (scrollProgressHint != null) {
      parts.add('cuộn ${(scrollProgressHint! * 100).round()}%');
    }
    if (hasRectHint) {
      parts.add('tọa độ neo');
    }
    final anchor = (anchorText ?? '').trim();
    if (anchor.isNotEmpty) {
      parts.add('neo "${_shortText(anchor, 36)}"');
    }
    return parts;
  }

  String get precisionSummary => precisionSummaryParts.join(' · ');

  VocabContext copyWith({
    String? id,
    String? sourceType,
    String? sourceName,
    String? pageOrPosition,
    String? sourceRef,
    String? sourceRefType,
    String? surroundingText,
    DateTime? encounteredAt,
    String? anchorText,
    int? pageIndexHint,
    int? lineIndexHint,
    int? textStartOffset,
    int? textEndOffset,
    double? scrollProgressHint,
    Rect? rectHint,
    List<VocabSourceSpan>? sourceSpans,
    String? audioPath,
    int? audioStartMs,
    int? audioEndMs,
  }) {
    return VocabContext(
      id: id ?? this.id,
      sourceType: sourceType ?? this.sourceType,
      sourceName: sourceName ?? this.sourceName,
      pageOrPosition: pageOrPosition ?? this.pageOrPosition,
      sourceRef: sourceRef ?? this.sourceRef,
      sourceRefType: sourceRefType ?? this.sourceRefType,
      surroundingText: surroundingText ?? this.surroundingText,
      encounteredAt: encounteredAt ?? this.encounteredAt,
      anchorText: anchorText ?? this.anchorText,
      pageIndexHint: pageIndexHint ?? this.pageIndexHint,
      lineIndexHint: lineIndexHint ?? this.lineIndexHint,
      textStartOffset: textStartOffset ?? this.textStartOffset,
      textEndOffset: textEndOffset ?? this.textEndOffset,
      scrollProgressHint: scrollProgressHint ?? this.scrollProgressHint,
      rectHint: rectHint ?? this.rectHint,
      sourceSpans: sourceSpans ?? this.sourceSpans,
      audioPath: audioPath ?? this.audioPath,
      audioStartMs: audioStartMs ?? this.audioStartMs,
      audioEndMs: audioEndMs ?? this.audioEndMs,
    );
  }

  bool isLikelyDuplicateOf(VocabContext other) {
    if (sourceType != other.sourceType) return false;

    final selfRef = (sourceRef ?? sourceName ?? '').trim();
    final otherRef = (other.sourceRef ?? other.sourceName ?? '').trim();
    if (selfRef.isNotEmpty && otherRef.isNotEmpty && selfRef != otherRef) {
      return false;
    }

    if (pageIndexHint != null || other.pageIndexHint != null) {
      if (pageIndexHint != other.pageIndexHint) return false;
    }

    if (lineIndexHint != null || other.lineIndexHint != null) {
      if (lineIndexHint != other.lineIndexHint) return false;
    }

    if (sourceSpans.isNotEmpty || other.sourceSpans.isNotEmpty) {
      if (sourceSpans.length != other.sourceSpans.length) return false;
      for (var i = 0; i < sourceSpans.length; i++) {
        final a = sourceSpans[i];
        final b = other.sourceSpans[i];
        if (a.pageIndexHint != b.pageIndexHint ||
            a.startOffset != b.startOffset ||
            a.endOffset != b.endOffset ||
            a.anchorText != b.anchorText) return false;
        if ((a.rectHint == null) != (b.rectHint == null)) return false;
        if (a.rectHint != null && !_sameRect(a.rectHint!, b.rectHint!)) return false;
      }
      return true;
    }

    if (hasTextRangeHint && other.hasTextRangeHint) {
      return textStartOffset == other.textStartOffset &&
          textEndOffset == other.textEndOffset;
    }

    if (hasRectHint && other.hasRectHint) {
      return _sameRect(rectHint!, other.rectHint!);
    }

    final selfAnchor = (anchorText ?? '').trim().toLowerCase();
    final otherAnchor = (other.anchorText ?? '').trim().toLowerCase();
    if (selfAnchor.isNotEmpty && otherAnchor.isNotEmpty && selfAnchor != otherAnchor) {
      return false;
    }

    return pageOrPosition == other.pageOrPosition &&
        surroundingText == other.surroundingText;
  }

  VocabContext mergeWith(VocabContext other) {
    String? chooseText(String? a, String? b) {
      final otherText = (b ?? '').trim();
      if (otherText.isNotEmpty) return b;
      return a;
    }

    return copyWith(
      sourceName: chooseText(sourceName, other.sourceName),
      pageOrPosition: chooseText(pageOrPosition, other.pageOrPosition),
      sourceRef: chooseText(sourceRef, other.sourceRef),
      sourceRefType: chooseText(sourceRefType, other.sourceRefType),
      surroundingText: chooseText(surroundingText, other.surroundingText) ??
          surroundingText,
      encounteredAt: other.encounteredAt.isAfter(encounteredAt)
          ? other.encounteredAt
          : encounteredAt,
      anchorText: chooseText(anchorText, other.anchorText),
      pageIndexHint: other.pageIndexHint ?? pageIndexHint,
      lineIndexHint: other.lineIndexHint ?? lineIndexHint,
      textStartOffset: other.textStartOffset ?? textStartOffset,
      textEndOffset: other.textEndOffset ?? textEndOffset,
      scrollProgressHint: other.scrollProgressHint ?? scrollProgressHint,
      rectHint: other.rectHint ?? rectHint,
      sourceSpans: other.sourceSpans.isNotEmpty ? other.sourceSpans : sourceSpans,
      audioPath: chooseText(audioPath, other.audioPath),
      audioStartMs: other.audioStartMs ?? audioStartMs,
      audioEndMs: other.audioEndMs ?? audioEndMs,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'sourceType': sourceType,
        'sourceName': sourceName,
        'pageOrPosition': pageOrPosition,
        'sourceRef': sourceRef,
        'sourceRefType': sourceRefType,
        'surroundingText': surroundingText,
        'encounteredAt': encounteredAt.toIso8601String(),
        'anchorText': anchorText,
        'pageIndexHint': pageIndexHint,
        'lineIndexHint': lineIndexHint,
        'textStartOffset': textStartOffset,
        'textEndOffset': textEndOffset,
        'scrollProgressHint': scrollProgressHint,
        'rectHint': rectHint == null
            ? null
            : {
                'left': rectHint!.left,
                'top': rectHint!.top,
                'right': rectHint!.right,
                'bottom': rectHint!.bottom,
              },
        if (sourceSpans.isNotEmpty)
          'sourceSpans': sourceSpans.map((span) => span.toJson()).toList(),
        if (audioPath != null && audioPath!.trim().isNotEmpty)
          'audioPath': audioPath,
        if (audioStartMs != null) 'audioStartMs': audioStartMs,
        if (audioEndMs != null) 'audioEndMs': audioEndMs,
      };

  factory VocabContext.fromJson(Map<String, dynamic> json) {
    final pageOrPosition = json['pageOrPosition'] as String?;
    final inferredIndex = _parseNumericHint(pageOrPosition);
    final rectRaw = json['rectHint'];
    final rectMap = rectRaw is Map ? Map<String, dynamic>.from(rectRaw) : null;

    return VocabContext(
      id: json['id'] as String? ?? '',
      sourceType: json['sourceType'] as String? ?? 'manual',
      sourceName: json['sourceName'] as String?,
      pageOrPosition: pageOrPosition,
      sourceRef: json['sourceRef'] as String?,
      sourceRefType: json['sourceRefType'] as String?,
      surroundingText: json['surroundingText'] as String? ?? '',
      encounteredAt: json['encounteredAt'] != null
          ? DateTime.parse(json['encounteredAt'] as String)
          : DateTime.now(),
      anchorText: json['anchorText'] as String?,
      pageIndexHint: (json['pageIndexHint'] as num?)?.toInt() ??
          ((json['sourceType'] == 'pdf' && inferredIndex != null)
              ? inferredIndex - 1
              : null),
      lineIndexHint: (json['lineIndexHint'] as num?)?.toInt() ??
          ((json['sourceType'] == 'story' && inferredIndex != null)
              ? inferredIndex - 1
              : null),
      textStartOffset: (json['textStartOffset'] as num?)?.toInt(),
      textEndOffset: (json['textEndOffset'] as num?)?.toInt(),
      scrollProgressHint: (json['scrollProgressHint'] as num?)?.toDouble(),
      rectHint: rectMap == null
          ? null
          : Rect.fromLTRB(
              (rectMap['left'] as num?)?.toDouble() ?? 0,
              (rectMap['top'] as num?)?.toDouble() ?? 0,
              (rectMap['right'] as num?)?.toDouble() ?? 0,
              (rectMap['bottom'] as num?)?.toDouble() ?? 0,
            ),
      sourceSpans: (json['sourceSpans'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((span) => VocabSourceSpan.fromJson(
                Map<String, dynamic>.from(span),
              ))
          .toList(growable: false),
      audioPath: json['audioPath'] as String?,
      audioStartMs: (json['audioStartMs'] as num?)?.toInt(),
      audioEndMs: (json['audioEndMs'] as num?)?.toInt(),
    );
  }

  /// Tạo nhanh context "thủ công" (user tự nhập, không từ file)
  factory VocabContext.manual({String? note}) => VocabContext(
        id: 'ctx_${DateTime.now().millisecondsSinceEpoch}',
        sourceType: 'manual',
        surroundingText: note ?? '',
        encounteredAt: DateTime.now(),
      );

  /// Tạo context từ PDF
  factory VocabContext.fromPdf({
    required String fileName,
    required int page,
    required String surroundingText,
    String? pdfPath,
    String? anchorText,
    int? pageIndexHint,
    int? textStartOffset,
    int? textEndOffset,
    Rect? rectHint,
    List<VocabSourceSpan> sourceSpans = const [],
  }) =>
      VocabContext(
        id: 'ctx_${DateTime.now().millisecondsSinceEpoch}',
        sourceType: 'pdf',
        sourceName: fileName,
        pageOrPosition: 'trang $page',
        sourceRef: pdfPath,
        sourceRefType:
            pdfPath == null || pdfPath.trim().isEmpty ? null : 'pdfPath',
        surroundingText: surroundingText,
        encounteredAt: DateTime.now(),
        anchorText: anchorText,
        pageIndexHint: pageIndexHint ?? (page > 0 ? page - 1 : null),
        textStartOffset: textStartOffset,
        textEndOffset: textEndOffset,
        rectHint: rectHint,
        sourceSpans: sourceSpans,
      );

  /// Tạo context từ Web Reader
  factory VocabContext.fromWeb({
    required String url,
    String? pageTitle,
    required String surroundingText,
    String? anchorText,
    double? scrollProgressHint,
  }) {
    String host;
    String normalizedUrl = url.trim();
    try {
      final uri = Uri.parse(url);
      host = uri.host.replaceFirst('www.', '');
      normalizedUrl = uri.toString();
    } catch (_) {
      host = url;
    }

    return VocabContext(
      id: 'ctx_${DateTime.now().millisecondsSinceEpoch}',
      sourceType: 'web',
      sourceName: (pageTitle != null && pageTitle.trim().isNotEmpty)
          ? pageTitle.trim()
          : host,
      pageOrPosition: host,
      sourceRef: normalizedUrl,
      sourceRefType: normalizedUrl.trim().isEmpty ? null : 'webUrl',
      surroundingText: surroundingText,
      encounteredAt: DateTime.now(),
      anchorText: anchorText,
      scrollProgressHint: scrollProgressHint,
    );
  }

  /// Tạo context từ Read Mode / Story
  factory VocabContext.fromStory({
    required String storyTitle,
    required int lineIndex,
    required String surroundingText,
    String? sourceRef,
    String? sourceRefType,
    String? anchorText,
    int? textStartOffset,
    int? textEndOffset,
  }) =>
      VocabContext(
        id: 'ctx_${DateTime.now().millisecondsSinceEpoch}',
        sourceType: 'story',
        sourceName: storyTitle,
        pageOrPosition: 'dòng ${lineIndex + 1}',
        sourceRef: sourceRef,
        sourceRefType: sourceRefType,
        surroundingText: surroundingText,
        encounteredAt: DateTime.now(),
        anchorText: anchorText,
        lineIndexHint: lineIndex,
        textStartOffset: textStartOffset,
        textEndOffset: textEndOffset,
      );

  /// ADR-0069 · PLAN-063 (P2.2) — Tạo context gắn kèm đoạn cắt âm thanh gốc
  /// `[start..end]` từ Tab Hiểu / Tab Nghe (Quy tắc vàng #3).
  factory VocabContext.fromAudioClip({
    required String audioPath,
    String? sourceTitle,
    Duration? start,
    Duration? end,
    required String surroundingText,
    int? lineIndex,
    String? anchorText,
    int? textStartOffset,
    int? textEndOffset,
  }) {
    final cleanPath = audioPath.trim();
    final inferredTitle = (sourceTitle != null && sourceTitle.trim().isNotEmpty)
        ? sourceTitle.trim()
        : cleanPath.replaceAll('\\', '/').split('/').last;
    final posLabel = _formatTimestampRange(start, end) ??
        (lineIndex != null ? 'dòng ${lineIndex + 1}' : null);

    return VocabContext(
      id: 'ctx_${DateTime.now().millisecondsSinceEpoch}',
      sourceType: 'understand',
      sourceName: inferredTitle,
      pageOrPosition: posLabel,
      sourceRef: cleanPath.isEmpty ? null : cleanPath,
      sourceRefType: cleanPath.isEmpty ? null : 'audioClip',
      surroundingText: surroundingText,
      encounteredAt: DateTime.now(),
      anchorText: anchorText,
      lineIndexHint: lineIndex,
      textStartOffset: textStartOffset,
      textEndOffset: textEndOffset,
      audioPath: cleanPath.isEmpty ? null : cleanPath,
      audioStartMs: start?.inMilliseconds,
      audioEndMs: end?.inMilliseconds,
    );
  }

  static String? _formatTimestampRange(Duration? start, Duration? end) {
    if (start == null) return null;
    String fmt(Duration d) {
      final totalSec = d.inSeconds < 0 ? 0 : d.inSeconds;
      final min = (totalSec ~/ 60).toString().padLeft(2, '0');
      final sec = (totalSec % 60).toString().padLeft(2, '0');
      return '$min:$sec';
    }

    if (end != null && end > start) {
      return '${fmt(start)}–${fmt(end)}';
    }
    return fmt(start);
  }

  static int? _parseNumericHint(String? raw) {
    final text = raw ?? '';
    final match = RegExp(r'(\d+)').firstMatch(text);
    if (match == null) return null;
    return int.tryParse(match.group(1)!);
  }

  static String _shortText(String value, int maxLength) {
    final normalized = value.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (normalized.length <= maxLength) return normalized;
    return '${normalized.substring(0, maxLength - 1)}…';
  }

  static bool _sameRect(Rect a, Rect b) {
    const epsilon = 0.5;
    return (a.left - b.left).abs() <= epsilon &&
        (a.top - b.top).abs() <= epsilon &&
        (a.right - b.right).abs() <= epsilon &&
        (a.bottom - b.bottom).abs() <= epsilon;
  }
}
