import 'package:flutter/material.dart';
import 'package:in4up_core/vocab_level_difficulty.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../features/grammar/models/grammar_category.dart';
import '../../../features/grammar/models/grammar_highlight_settings.dart';
import '../../../features/grammar/models/grammar_palette.dart';
import '../../../features/grammar/services/grammar_style_mapper.dart';
import '../../../models/color_mode.dart';
import '../models/pdf_word_info.dart';
import '../services/pdf_geometry.dart';
import '../../../core/theme/app_colors.dart';

/// CustomPaint overlay vẽ highlight màu từng từ lên PDF page.
class PdfWordOverlay extends StatelessWidget {
  final List<PdfWordInfo> words;
  final int pageIndex;
  final ColorMode colorMode;
  final GrammarHighlightSettings grammarSettings;
  final GrammarPalette grammarPalette;
  final PdfPage page;
  final String? speakingWord;
  final String? focusWordCue;
  final Rect? focusRectCue;
  final int? focusPageIndexCue;
  final int? focusTextStartOffsetCue;
  final int? focusTextEndOffsetCue;

  /// READ-630-03: marker "từ đã lưu" chỉ vẽ khi BẬT (mặc định tắt).
  final bool showRecallMarkers;

  /// Câu đang được TTS đọc (rect theo từng dòng, không gian PDF của trang).
  /// Tô theo dòng chứ không tô một khối bao trọn: câu 3 dòng mà phủ một hình
  /// chữ nhật từ đầu dòng 1 tới cuối dòng 3 thì khoảng trắng hai bên cũng sáng
  /// theo, nhìn như lỗi render.
  final List<Rect> ttsCueRects;

  const PdfWordOverlay({
    super.key,
    required this.words,
    required this.pageIndex,
    required this.colorMode,
    required this.grammarSettings,
    required this.grammarPalette,
    required this.page,
    this.speakingWord,
    this.focusWordCue,
    this.focusRectCue,
    this.focusPageIndexCue,
    this.focusTextStartOffsetCue,
    this.focusTextEndOffsetCue,
    this.showRecallMarkers = false,
    this.ttsCueRects = const [],
  });

  @override
  Widget build(BuildContext context) {
    final hasRecallMarkers = showRecallMarkers &&
        words.any((w) =>
            w.analyzed?.isSaved == true ||
            w.analyzed?.hasSavedNotes == true ||
            w.analyzed?.hasDueReview == true);
    final hasFocusCue =
        focusWordCue != null || focusRectCue != null || focusTextStartOffsetCue != null;
    final hasTtsCue = ttsCueRects.isNotEmpty;

    if (colorMode == ColorMode.none &&
        speakingWord == null &&
        !hasRecallMarkers &&
        !hasFocusCue &&
        !hasTtsCue) {
      return const SizedBox.shrink();
    }

    return LayoutBuilder(builder: (context, constraints) {
      final scaleX = constraints.maxWidth / page.width;
      final scaleY = constraints.maxHeight / page.height;

      return CustomPaint(
        size: Size(constraints.maxWidth, constraints.maxHeight),
        painter: _WordHighlightPainter(
          words: words,
          pageIndex: pageIndex,
          colorMode: colorMode,
          grammarSettings: grammarSettings,
          grammarPalette: grammarPalette,
          scaleX: scaleX,
          scaleY: scaleY,
          speakingWord: speakingWord,
          focusWordCue: focusWordCue,
          focusRectCue: focusRectCue,
          focusPageIndexCue: focusPageIndexCue,
          focusTextStartOffsetCue: focusTextStartOffsetCue,
          focusTextEndOffsetCue: focusTextEndOffsetCue,
          pageHeight: page.height,
          showRecallMarkers: showRecallMarkers,
          ttsCueRects: ttsCueRects,
        ),
      );
    });
  }
}

class _WordHighlightPainter extends CustomPainter {
  final List<PdfWordInfo> words;
  final int pageIndex;
  final ColorMode colorMode;
  final GrammarHighlightSettings grammarSettings;
  final GrammarPalette grammarPalette;
  final double scaleX;
  final double scaleY;
  final String? speakingWord;
  final String? focusWordCue;
  final Rect? focusRectCue;
  final int? focusPageIndexCue;
  final int? focusTextStartOffsetCue;
  final int? focusTextEndOffsetCue;
  final double pageHeight;
  final bool showRecallMarkers;
  final List<Rect> ttsCueRects;

  _WordHighlightPainter({
    required this.words,
    required this.pageIndex,
    required this.colorMode,
    required this.grammarSettings,
    required this.grammarPalette,
    required this.scaleX,
    required this.scaleY,
    this.speakingWord,
    this.focusWordCue,
    this.focusRectCue,
    this.focusPageIndexCue,
    this.focusTextStartOffsetCue,
    this.focusTextEndOffsetCue,
    required this.pageHeight,
    this.showRecallMarkers = false,
    this.ttsCueRects = const [],
  });

  @override
  void paint(Canvas canvas, Size size) {
    var matchedPreciseCue = false;

    for (final word in words) {
      final screenRect = _toScreenRect(word.bounds);

      if (colorMode != ColorMode.none) {
        Color color = word.getHighlightColor(colorMode);
        Color? outlineColor;
        Color? underlineColor;
        double underlineThickness = 0;

        // CEFR and difficulty use a light tint plus a restrained hue edge,
        // rather than a flat translucent block that can obscure small PDF text.
        if (word.analyzed != null && colorMode == ColorMode.cefrLevel) {
          final hue = word.analyzed!.cefrLevel.color;
          outlineColor = hue.withValues(alpha: 0.62);
          underlineColor = hue.withValues(alpha: 0.78);
          underlineThickness = 1.25;
        } else if (word.analyzed?.userDifficulty != null &&
            colorMode == ColorMode.difficulty) {
          final hue = word.analyzed!.userDifficulty!.color;
          outlineColor = hue.withValues(alpha: 0.58);
          underlineColor = hue.withValues(alpha: 0.76);
          underlineThickness = 1.35;
        }

        if (colorMode == ColorMode.wordType && grammarSettings.enabled) {
          final analyzed = word.analyzed;
          if (analyzed != null) {
            final category = grammarCategoryFromLegacyWordType(analyzed.wordType);
            final resolved = GrammarStyleMapper.resolve(
              category: category,
              palette: grammarPalette,
              settings: grammarSettings,
              defaultTextColor: Colors.white,
            );
            color = resolved.background;
            outlineColor = resolved.outline;
            underlineColor = resolved.underline;
            underlineThickness = resolved.underline != null ? 2 : 0;
            if (!grammarSettings.isVisible(category)) {
              color = Colors.transparent;
            }
          }
        }

        if (color != Colors.transparent) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(screenRect, const Radius.circular(2)),
            Paint()..color = color,
          );
        }
        if (outlineColor != null) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(screenRect.inflate(1.2), const Radius.circular(3)),
            Paint()
              ..color = outlineColor
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1,
          );
        }
        if (underlineThickness > 0) {
          canvas.drawLine(
            Offset(screenRect.left, screenRect.bottom - 1),
            Offset(screenRect.right, screenRect.bottom - 1),
            Paint()
              ..color = underlineColor ?? outlineColor ?? const Color(0xFF64B5F6)
              ..strokeWidth = underlineThickness,
          );
        }
      }

      // READ-630-03: recall marker chỉ vẽ khi người dùng BẬT
      final analyzed = word.analyzed;
      if (showRecallMarkers) {
        if (analyzed?.isSaved == true) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(screenRect.inflate(1), const Radius.circular(3)),
            Paint()
              ..color = AppColors.success.withValues(alpha: 0.45)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1,
          );
        }
        if (analyzed?.hasSavedNotes == true) {
          canvas.drawCircle(
            Offset(screenRect.right - 3, screenRect.top + 3),
            2.4,
            Paint()..color = Colors.amberAccent,
          );
        }
        if (analyzed?.hasDueReview == true) {
          canvas.drawCircle(
            Offset(screenRect.left + 3, screenRect.top + 3),
            2.4,
            Paint()..color = Colors.redAccent,
          );
        }
      }

      if (_matchesPreciseCue(word)) {
        matchedPreciseCue = true;
        _drawFocusCue(canvas, screenRect);
      } else if (focusWordCue != null && word.normalizedText == focusWordCue) {
        _drawFocusCue(canvas, screenRect);
      }

      if (speakingWord != null && word.text.toLowerCase() == speakingWord!.toLowerCase()) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            screenRect.inflate(2),
            const Radius.circular(3),
          ),
          Paint()
            ..color = AppColors.warning.withValues(alpha: 0.6)
            ..style = PaintingStyle.fill,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            screenRect.inflate(2),
            const Radius.circular(3),
          ),
          Paint()
            ..color = AppColors.warning
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      }
    }

    _drawTtsCue(canvas);

    final shouldDrawFallbackRect = focusRectCue != null &&
        !matchedPreciseCue &&
        (focusPageIndexCue == null || focusPageIndexCue == pageIndex);
    if (shouldDrawFallbackRect) {
      _drawFocusCue(canvas, _toScreenRect(focusRectCue!));
    }
  }

  bool _matchesPreciseCue(PdfWordInfo word) {
    if (focusPageIndexCue != null && focusPageIndexCue != word.pageIndex) return false;

    if (focusTextStartOffsetCue != null && focusTextEndOffsetCue != null) {
      return word.overlapsTextRange(
        focusTextStartOffsetCue!,
        focusTextEndOffsetCue!,
      );
    }

    if (focusRectCue != null) {
      return word.bounds.overlaps(focusRectCue!.inflate(1));
    }

    return false;
  }

  /// Rect → không gian nhìn. `pdfRectToViewerRect` là nơi duy nhất định nghĩa
  /// phép quy đổi (rect PDF có `top > bottom`, nên `pdfRect.height` là số ÂM —
  /// dùng trực tiếp sẽ cho highlight lộn ngược / cao độ 0).
  Rect _toScreenRect(Rect pdfRect) => pdfRectToViewerRect(
        pdfRect,
        pageHeight: pageHeight,
        scaleX: scaleX,
        scaleY: scaleY,
      );

  void _drawTtsCue(Canvas canvas) {
    if (ttsCueRects.isEmpty) return;
    final fill = Paint()
      ..color = AppColors.warning.withValues(alpha: 0.16);
    final line = Paint()
      ..color = AppColors.warning.withValues(alpha: 0.85)
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;
    for (final rect in ttsCueRects) {
      final screenRect = _toScreenRect(rect);
      if (screenRect.isEmpty) continue;
      final rrect = RRect.fromRectAndRadius(screenRect, const Radius.circular(3));
      canvas.drawRRect(rrect, fill);
      canvas.drawLine(
        Offset(screenRect.left, screenRect.bottom + 1.4),
        Offset(screenRect.right, screenRect.bottom + 1.4),
        line,
      );
    }
  }

  void _drawFocusCue(Canvas canvas, Rect screenRect) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        screenRect.inflate(3),
        const Radius.circular(4),
      ),
      Paint()
        ..color = const Color(0xFF64B5F6).withValues(alpha: 0.28)
        ..style = PaintingStyle.fill,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        screenRect.inflate(3),
        const Radius.circular(4),
      ),
      Paint()
        ..color = const Color(0xFF64B5F6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );
  }

  @override
  bool shouldRepaint(_WordHighlightPainter old) =>
      old.pageIndex != pageIndex ||
      old.colorMode != colorMode ||
      old.grammarSettings != grammarSettings ||
      old.grammarPalette.id != grammarPalette.id ||
      old.speakingWord != speakingWord ||
      old.showRecallMarkers != showRecallMarkers ||
      old.focusWordCue != focusWordCue ||
      old.focusRectCue != focusRectCue ||
      old.focusPageIndexCue != focusPageIndexCue ||
      old.focusTextStartOffsetCue != focusTextStartOffsetCue ||
      old.focusTextEndOffsetCue != focusTextEndOffsetCue ||
      old.words.length != words.length ||
      old.ttsCueRects.length != ttsCueRects.length ||
      (old.ttsCueRects.isNotEmpty &&
          ttsCueRects.isNotEmpty &&
          old.ttsCueRects.first != ttsCueRects.first);
}
