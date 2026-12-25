import 'package:in4up/core/language/localized_material.dart';

import '../../../core/theme/app_spacing.dart';
import '../services/dict_text_cleaner.dart';
import '../../../core/theme/tab_palette.dart';
import 'dict_entry_palette.dart';

/// Render nội dung từ điển đã cấu trúc (DICT-CLEAN-001, DICT-VIEW-002).
///
/// Hai chế độ, phục vụ đúng hai mục đích khác nhau của người sở hữu:
/// - [compact] = `true`: nhúng trong sheet PDF/Read — chỉ nghĩa cốt lõi,
///   không đổ toàn bộ HTML đã bóc (hết "dư thừa").
/// - [compact] = `false`: trang từ điển thật — nhóm loại từ, nghĩa đánh số,
///   ví dụ in nghiêng, nhãn nguồn.
///
/// DICT-VIEW-002 (owner 2026-10-25 — "các từ điển hiển thị chưa tốt, tham
/// khảo lad.css"): bám đúng thứ bậc của một trang từ điển in —
///   headword (do sheet vẽ) → **nhóm loại từ** (nhãn riêng, đếm nghĩa) →
///   **nghĩa đánh số, đánh số LẠI từ 1 ở mỗi loại từ** (như lad.css/MDict) →
///   **ví dụ** thụt lề, nghiêng, có vạch dọc. Bản cũ đánh số chạy suốt nhiều
///   nhóm loại từ nên đọc rất khó đối chiếu với từ điển giấy.
///
/// DICT-002-EUDIC-PARITY (owner 2026-12-09 — 2 ảnh Eudic): *màu* của từng vai
/// nay đọc từ [DictEntryPalette] thay vì chọn tại chỗ (`Colors.white`,
/// `#64B5F6`, `grey[400]`…). Ba điểm đổi so với trước:
///   1. số thứ tự nghĩa **cam** (token `warning`) thay vì lam nhạt;
///   2. câu ví dụ nằm trong khối có **vạch trích dẫn lam** (màu tab Đọc)
///      và có **icon loa lục** — bấm vào câu là nghe (Eudic: loa trước câu);
///   3. chữ nghĩa dùng ngà `textPrimary`, câu ví dụ xám `textMuted`.
/// Không đổi cấu trúc dữ liệu: vẫn chỉ đọc [DictPosGroup] / [DictSense].
class DictDefinitionView extends StatelessWidget {
  /// `Key` của vạch trích dẫn câu ví dụ — test widget đo ĐÚNG khối này thay vì
  /// dò cây widget theo kiểu đoán.
  static const Key exampleBarKey = Key('dict.example.bar');

  /// `Key` của icon loa trước câu ví dụ.
  static const Key exampleSpeakerKey = Key('dict.example.speaker');

  final List<DictPosGroup> groups;
  final int maxSenses;
  final bool compact;
  final Color accentColor;
  final String? sourceLabel;
  final VoidCallback? onOpenFull;

  /// `true` khi widget nằm trên nền sáng (vd WordAnalysisSheet màu trắng).
  final bool light;

  /// Bảng "vai → token". `null` ⇒ suy ra từ [light].
  final DictEntryPalette? palette;

  /// Phát âm một câu ví dụ (TTS). `null` ⇒ không vẽ icon loa, câu ví dụ vẫn
  /// hiển thị y nguyên nhưng không bấm được — không thêm affordance giả.
  final void Function(String sentence)? onSpeakExample;

  DictDefinitionView({
    super.key,
    required this.groups,
    this.maxSenses = 3,
    this.compact = true,
    Color? accentColor,
    this.sourceLabel,
    this.onOpenFull,
    this.light = false,
    this.palette,
    this.onSpeakExample,
  }) : accentColor = accentColor ?? TabPalette.read.color;

  @override
  Widget build(BuildContext context) {
    if (groups.isEmpty && (!compact || onOpenFull == null)) {
      return const SizedBox.shrink();
    }
    return compact ? _buildCompact(context) : _buildFull(context);
  }

  // ── Màu theo nền sáng/tối ───────────────────────────────────────────────

  DictEntryPalette get _p => palette ?? DictEntryPalette.of(light: light);

  Color get _primaryText => _p.senseText;
  Color get _secondaryText => _p.exampleText;
  Color get _mutedText => _p.metaText;
  Color get _dividerColor => _p.divider;

  // ── Chế độ cô đọng (nhúng trong sheet từ PDF/Read) ──────────────────────

  Widget _buildCompact(BuildContext context) {
    final pairs = <_SenseRef>[
      for (final group in groups)
        for (var s = 0; s < group.senses.length; s++)
          _SenseRef(senseIndex: s, group: group),
    ];
    final shown = pairs.take(maxSenses).toList();
    final hidden = pairs.length - shown.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (var i = 0; i < shown.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      // Chấm đánh dấu nghĩa — cùng vai với số thứ tự ở chế độ
                      // đầy đủ, nên cùng màu cam (trước đây là accent lam).
                      color: _p.senseNumber,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      // Nhãn loại từ chỉ hiện ở nghĩa ĐẦU của mỗi nhóm (không
                      // lặp "noun noun noun").
                      if (_showsPosLabel(shown, i))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 2),
                          child: _PosLabel(
                            pos: shown[i].group.pos!,
                            palette: _p,
                            dense: true,
                          ),
                        ),
                      Text(
                        shown[i].sense.text,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: _primaryText,
                          fontSize: 13.5,
                          height: 1.45,
                        ),
                      ),
                      // Ví dụ đầu tiên: đủ để thấy cách dùng, không chiếm chỗ.
                      if (shown[i].sense.examples.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            shown[i].sense.examples.first,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: _secondaryText,
                              fontSize: 12,
                              fontStyle: FontStyle.italic,
                              height: 1.35,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        if (hidden > 0 || onOpenFull != null)
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              if (hidden > 0)
                Text(
                  context.uiText('+$hidden nghĩa khác'),
                  style: TextStyle(
                    color: _mutedText,
                    fontSize: 11.5,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              if (onOpenFull != null)
                TextButton.icon(
                  onPressed: onOpenFull,
                  icon: Icon(Icons.menu_book, size: 14, color: accentColor),
                  label: Text(
                    context.uiText('Xem từ điển đầy đủ'),
                    style: TextStyle(color: accentColor, fontSize: 12),
                  ),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 0,
                    ),
                    minimumSize: const Size(0, 30),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
            ],
          ),
        if ((sourceLabel ?? '').trim().isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              context.uiText('Nguồn: ${sourceLabel!.trim()}'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: _mutedText, fontSize: 11),
            ),
          ),
      ],
    );
  }

  /// Nghĩa thứ [index] trong danh sách đã cắt có mở một nhóm mới không?
  bool _showsPosLabel(List<_SenseRef> shown, int index) {
    final pos = shown[index].group.pos;
    if (pos == null || pos.trim().isEmpty) return false;
    if (index == 0) return true;
    return shown[index - 1].group.pos != pos;
  }

  // ── Chế độ đầy đủ (trang từ điển) ──────────────────────────────────────

  Widget _buildFull(BuildContext context) {
    final sections = <Widget>[];

    for (final group in groups) {
      final pos = (group.pos ?? '').trim();
      final count = group.senses.length;
      if (count == 0) continue;

      sections.add(
        Padding(
          padding: EdgeInsets.only(
            top: sections.isEmpty ? 4 : 18,
            bottom: 6,
          ),
          child: Row(
            children: <Widget>[
              if (pos.isNotEmpty) ...<Widget>[
                _PosLabel(pos: pos, palette: _p),
                const SizedBox(width: 8),
                Text(
                  // Template `{value0} nghĩa` (không ghép chuỗi đã dịch) để
                  // locale ≠ vi ra đúng "3 senses".
                  context.uiText('$count nghĩa'),
                  style: TextStyle(color: _mutedText, fontSize: 11),
                ),
              ],
              const SizedBox(width: 8),
              Expanded(
                child: Container(height: 1, color: _dividerColor),
              ),
            ],
          ),
        ),
      );

      // Đánh số LẠI từ 1 cho mỗi loại từ — chuẩn từ điển in (lad.css/MDict).
      for (var i = 0; i < group.senses.length; i++) {
        sections.add(_senseRow(context, i + 1, group.senses[i]));
      }
    }

    if (sections.isEmpty) {
      // Có nhóm nhưng không có nghĩa nào dùng được ⇒ đừng im lặng.
      return Text(
        context.uiText('Chưa có nội dung cho từ này'),
        style: TextStyle(color: _mutedText, fontSize: 13),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: sections,
    );
  }

  Widget _senseRow(BuildContext context, int number, DictSense sense) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 24,
            child: Text(
              context.uiText('$number.'),
              style: TextStyle(
                // Ảnh Eudic: số thứ tự nghĩa CAM đậm, chữ nghĩa trắng.
                color: _p.senseNumber,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                height: 1.5,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  sense.text,
                  style: TextStyle(
                    color: _primaryText,
                    fontSize: 14.5,
                    height: 1.5,
                  ),
                ),
                for (final example in sense.examples.take(3))
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: _ExampleSentence(
                      sentence: example,
                      palette: _p,
                      onPlay: onSpeakExample,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Một nghĩa kèm nhóm loại từ của nó (để render compact đúng thứ bậc).
class _SenseRef {
  final int senseIndex;
  final DictPosGroup group;

  const _SenseRef({
    required this.senseIndex,
    required this.group,
  });

  DictSense get sense => group.senses[senseIndex];
}

/// Một câu ví dụ: vạch trích dẫn bên trái + icon loa (nếu nghe được).
///
/// DICT-002-EUDIC-PARITY — ảnh Eudic thứ hai cho thấy câu ví dụ tiếng Anh nằm
/// trong **khối trích dẫn có vạch trái xanh dương**, chữ **xám in nghiêng**, và
/// có **icon loa xanh lá** trước câu. Trước đây I4U chỉ có vạch accent 35%
/// alpha và không có loa — vạch gần như không thấy, và câu ví dụ không nghe
/// được dù sheet đã có TTS cho từ khoá.
class _ExampleSentence extends StatelessWidget {
  final String sentence;
  final DictEntryPalette palette;
  final void Function(String sentence)? onPlay;

  const _ExampleSentence({
    required this.sentence,
    required this.palette,
    this.onPlay,
  });

  @override
  Widget build(BuildContext context) {
    final body = Container(
      key: DictDefinitionView.exampleBarKey,
      padding: const EdgeInsets.only(left: 8, top: 4, bottom: 4),
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(color: palette.exampleBar, width: 2),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (onPlay != null)
            Padding(
              padding: const EdgeInsets.only(top: 1, right: 6),
              child: Icon(
                Icons.volume_up_rounded,
                key: DictDefinitionView.exampleSpeakerKey,
                size: 16,
                color: palette.exampleSpeaker,
              ),
            ),
          Expanded(
            child: Text(
              sentence,
              style: TextStyle(
                color: palette.exampleText,
                fontSize: 12.5,
                fontStyle: FontStyle.italic,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );

    if (onPlay == null) return body;
    // Vùng chạm = CẢ câu (rộng hết dòng) và cao ≥ 44pt: icon 16sp chỉ là dấu
    // hiệu, không phải mục tiêu chạm 16×16.
    return Semantics(
      button: true,
      label: context.uiText('Nghe câu ví dụ'),
      child: InkWell(
        onTap: () => onPlay!(sentence),
        borderRadius: BorderRadius.circular(6),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
          child: Align(alignment: Alignment.centerLeft, child: body),
        ),
      ),
    );
  }
}

/// Nhãn loại từ (`noun`, `verb`…) — kiểu "small caps" của từ điển giấy.
class _PosLabel extends StatelessWidget {
  final String pos;
  final DictEntryPalette palette;
  final bool dense;

  const _PosLabel({
    required this.pos,
    required this.palette,
    this.dense = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: dense ? 6 : 8,
        vertical: dense ? 1 : 3,
      ),
      decoration: BoxDecoration(
        color: palette.posSurface,
        borderRadius: BorderRadius.circular(dense ? 5 : 6),
        border: Border.all(color: palette.posBorder),
      ),
      // DICT-I18N-001: `pos` là MÃ (`noun`, `verb`…) để gộp được nhiều bộ từ
      // điển; người dùng phải đọc "Danh từ". Mã lạ (từ điển tự do) thì hiện
      // nguyên văn nhãn gốc thay vì đoán.
      child: Text(
        context.uiText(DictTextCleaner.posDisplaySource(pos) ?? pos),
        style: TextStyle(
          color: palette.posText,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.3,
          height: 1.1,
        ),
      ),
    );
  }
}
