// lib/widgets/karaoke_lyrics_line.dart
//
// Dòng lyrics kiểu karaoke: dòng đang phát sáng, dòng khác mờ; trong dòng
// đang phát, từng từ sáng dần theo timestamp (word-level highlight).
// Hỗ trợ tuỳ chỉnh: cỡ chữ, màu, căn lề, 2 trục phụ đề Gốc × Dịch
// (KaraokeStyle.sourceVisibility / translationVisibility — Design 3,
// kế thừa TranscriptVisibility của tab Viết: rõ → mờ → ẩn).
// Fix audit: thêm hỗ trợ hiện bản dịch nếu có (từ TextProvider hoặc LRC translation).

import 'dart:math' as math;

import 'package:flutter/material.dart' as material;
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/models/lyrics_effect_mode.dart';
import 'package:in4up/models/subtitle_visibility.dart';
import 'package:in4up/providers/karaoke_settings_provider.dart';
import 'package:in4up/services/lyrics_effect_timing.dart';
import 'package:in4up/widgets/lyrics_effects/lyrics_effect_overlay.dart';
import 'package:in4up_stt/stt_lrc_converter.dart';

class KaraokeLyricsLine extends StatelessWidget {
  final LrcLine line;
  final bool isActive;
  final List<LrcWord> words;
  final int activeWordIndex;
  final KaraokeStyle style;
  final String? translation; // optional bản dịch

  /// Hiện tạm lớp gốc (Design 3 — bấm dòng đang phát để soi đáp án).
  final bool sourceRevealed;

  /// Hiện tạm lớp dịch (bấm vào khối dịch để soi rồi ẩn lại).
  final bool translationRevealed;

  /// Bấm khối dịch — KHÔNG seek (con thắng cha trong gesture arena), đúng
  /// như `_TranslationText` của tab Đọc.
  final VoidCallback? onTranslationTap;

  /// Cửa sổ thời gian của dòng (mốc dòng → mốc dòng kế). `null` = thiếu mốc
  /// hoặc mốc không hợp lệ ⇒ chữ thường, không tạo timestamp giả.
  ///
  /// Chế độ hiệu ứng đọc từ [style] (`KaraokeStyle.lyricsEffect`) — MỘT nguồn
  /// sự thật. Trước đây có thêm tham số `effectMode` song song và đó chính là
  /// lỗi test 2027-01-02 của HUB (đặt chế độ ở `style` nhưng widget đọc tham
  /// số ⇒ không có lớp phủ). Đừng dựng lại tham số thứ hai.
  final LyricsEffectWindow? effectWindow;

  /// Vị trí phát thật — nguồn thời gian duy nhất của hiệu ứng.
  final Duration Function()? positionOf;

  /// Đang phát thật hay không (tín hiệu từ player). `null` ⇒ không bật hiệu ứng.
  final bool Function()? playingOf;

  /// Báo khi trạng thái phát đổi (dừng/chạy lại ticker đáng tin cậy).
  final Listenable? playbackSignal;

  /// Ngân sách hạt (trần số hạt/ bước lấy mẫu). `null` = mức chuẩn.
  final LyricsEffectBudget? effectBudget;

  const KaraokeLyricsLine({
    super.key,
    required this.line,
    required this.isActive,
    this.words = const [],
    this.activeWordIndex = -1,
    this.style = const KaraokeStyle(),
    this.translation,
    this.sourceRevealed = false,
    this.translationRevealed = false,
    this.onTranslationTap,
    this.effectWindow,
    this.positionOf,
    this.playingOf,
    this.playbackSignal,
    this.effectBudget,
  });

  @override
  Widget build(BuildContext context) {
    final align = style.textAlign;
    final hasTranslation =
        translation != null && translation!.trim().isNotEmpty;
    final sourceHidden = style.sourceVisibility == SubtitleVisibility.hidden &&
        !sourceRevealed;
    final sourceBlurred = style.sourceVisibility == SubtitleVisibility.blurred &&
        !sourceRevealed;
    // Lớp Dịch ẩn hẳn thì KHÔNG dựng khối (giống TranslationDisplayMode
    // .hidden của tab Đọc); hiện tạm mới dựng → không nhảy cuộn khi soi.
    final showTrans = hasTranslation &&
        (style.translationVisibility != SubtitleVisibility.hidden ||
            translationRevealed);
    final transBlurred = showTrans &&
        style.translationVisibility == SubtitleVisibility.blurred &&
        !translationRevealed;

    // These are source/user strings, never UI chrome to translate.
    Widget plainLine() => material.Text(
      line.text,
      textAlign: align,
      style: TextStyle(
        color: isActive ? style.activeColor : style.inactiveColor,
        fontSize: isActive
            ? style.fontSize
            : math.min(style.inactiveFontSize, style.fontSize * .85),
        fontWeight: isActive ? FontWeight.w700 : FontWeight.normal,
        height: 1.4,
      ),
    );

    // Design 3 — chữ nhoè: kỹ thuật double-shadow smear của YT-AUDIT-02 /
    // IN4-98 (đã nghiệm thu trên thiết bị). KHÔNG ImageFilter.blur (Impeller
    // raster trống), KHÔNG MaskFilter (Impeller bỏ qua): glyph gần như trong
    // suốt + shadow đen kép bệt theo đúng hình chữ — giữ nguyên cao dòng,
    // không đọc được. Background rèm Nghe tối (0xFF121212) nên dùng đúng
    // hằng số đã ship trên video tối.
    TextStyle ghostStyle(double fontSize, {bool italic = false}) => TextStyle(
      color: const Color(0x33FFFFFF),
      fontSize: fontSize,
      height: italic ? 1.3 : 1.4,
      fontStyle: italic ? FontStyle.italic : FontStyle.normal,
      shadows: const [
        Shadow(color: Color(0xCC000000), blurRadius: 12, offset: Offset.zero),
        Shadow(color: Color(0x99000000), blurRadius: 7, offset: Offset.zero),
      ],
    );

    final ghostFontSize = isActive
        ? style.fontSize
        : math.min(style.inactiveFontSize, style.fontSize * .85);

    Widget mainLine;
    if (sourceHidden) {
      if (isActive) {
        // Dòng đang phát bị ẩn: một affordance nhỏ (icon + semantic đúng
        // chuỗi tooltip đã 8 locale) để biết bấm vào để hiện tạm.
        mainLine = Semantics(
          label: context.uiText(style.sourceVisibility.chromeLabel),
          button: true,
          child: Icon(
            style.sourceVisibility.icon,
            size: 18,
            color: style.inactiveColor.withValues(alpha: .7),
          ),
        );
      } else {
        // Giữ nguyên cao dòng để cuộn không nhảy — đúng chiêu của
        // TranscriptCard tab Viết (Opacity 0, KHÔNG ImageFilter).
        mainLine = Opacity(opacity: 0, child: plainLine());
      }
    } else if (sourceBlurred) {
      // Mờ thì bỏ qua word-highlight: nền tô từng từ sẽ làm chữ đọc được.
      mainLine = material.Text(
        line.text,
        textAlign: align,
        style: ghostStyle(ghostFontSize),
      );
    } else if (!isActive || words.isEmpty || line.text.isEmpty) {
      mainLine = plainLine();
    } else {
      // Match each timed token back into the original text rather than joining
      // tokens with invented spaces (which corrupts punctuation/CJK text).
      final spans = <TextSpan>[];
      var cursor = 0;
      var matchesOriginal = true;
      final unspoken = Color.lerp(style.inactiveColor, style.activeColor, .6)!;
      for (var i = 0; i < words.length; i++) {
        final word = words[i].word.trim();
        if (word.isEmpty) continue;
        final offset = line.text.indexOf(word, cursor);
        if (offset < 0) {
          matchesOriginal = false;
          break;
        }
        if (offset > cursor) {
          spans.add(TextSpan(text: line.text.substring(cursor, offset)));
        }
        final isSpoken = activeWordIndex >= i;
        spans.add(TextSpan(
          text: line.text.substring(offset, offset + word.length),
          style: TextStyle(
            color: isSpoken ? style.activeColor : unspoken,
            fontWeight: isSpoken ? FontWeight.w800 : FontWeight.w500,
            backgroundColor: i == activeWordIndex
                ? style.highlightBackground.withValues(alpha: 0.45)
                : Colors.transparent,
          ),
        ));
        cursor = offset + word.length;
      }
      if (!matchesOriginal || cursor == 0) {
        // Some STT engines tokenize differently from their transcript. Keep
        // the exact transcript visible rather than showing wrong words.
        mainLine = plainLine();
      } else {
        if (cursor < line.text.length) {
          spans.add(TextSpan(text: line.text.substring(cursor)));
        }
        mainLine = RichText(
          textAlign: align,
          text: TextSpan(
            style: TextStyle(
              color: style.activeColor,
              fontSize: style.fontSize,
              height: 1.4,
            ),
            children: spans,
          ),
        );
      }
    }

    // THƯ-53 — hiệu ứng lời: chỉ cho DÒNG ĐANG PHÁT, chỉ khi lớp Gốc đang rõ
    // (ẩn/mờ thì đã có affordance riêng, thêm hạt chỉ làm rối), và chỉ khi có
    // đủ mốc thời gian. Widget chữ vẫn là con của lớp phủ ⇒ văn bản, shaping,
    // ngắt dòng và semantics không đổi; hỏng/thiếu điều kiện thì lớp phủ trả
    // lại đúng widget chữ (chữ thường đầy đủ).
    if (isActive &&
        style.lyricsEffect.isAnimated &&
        effectWindow != null &&
        positionOf != null &&
        !sourceHidden &&
        !sourceBlurred) {
      mainLine = LyricsEffectOverlay(
        mode: style.lyricsEffect,
        window: effectWindow,
        positionOf: positionOf,
        playingOf: playingOf,
        playbackSignal: playbackSignal,
        budget: effectBudget ?? LyricsEffectBudget.standard,
        child: mainLine,
      );
    }

    if (!showTrans) return mainLine;

    Widget transBox = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(6),
      ),
      child: material.Text(
        translation!,
        textAlign: align,
        style: transBlurred
            ? ghostStyle((style.fontSize - 3).clamp(11.0, 18.0), italic: true)
            : TextStyle(
                color: (isActive ? Colors.white70 : Colors.grey[500]),
                fontSize: (style.fontSize - 3).clamp(11.0, 18.0),
                fontStyle: FontStyle.italic,
                height: 1.3,
              ),
      ),
    );

    // Lớp Dịch không ở trạng thái rõ (đang mờ, hoặc ẩn mà vừa bấm hiện):
    // bấm vào đây để hiện/thu tạm — chỉ khối này nuốt tap, dòng vẫn seek
    // khi bấm chỗ khác.
    if (style.translationVisibility != SubtitleVisibility.clear &&
        onTranslationTap != null) {
      transBox = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTranslationTap,
        child: transBox,
      );
    }

    return Column(
      crossAxisAlignment: align == TextAlign.center
          ? CrossAxisAlignment.center
          : align == TextAlign.right
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
      children: [
        mainLine,
        const SizedBox(height: 4),
        transBox,
      ],
    );
  }
}
