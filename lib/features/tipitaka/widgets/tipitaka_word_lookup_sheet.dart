// THƯ-52 (TIPI-TAP-WORDLIST-001) — sheet hành động cho MỘT từ vừa chạm.
//
// Nguyên tắc (lấy từ chính thư):
//  * Chạm từ = tra cứu NHANH, nhưng **lưu vào Wordlist phải do người dùng chủ
//    động** — sheet này chỉ bày hành động, không tự lưu.
//  * Nguồn phải nói THẬT: DPD cho Pāḷi, bộ từ điển đã cài cho ngôn ngữ bản
//    dịch; chưa có nguồn thì nói rõ và VẪN cho lưu. Không đoán nghĩa, không
//    tự tải từ điển, không gửi nội dung lên mạng.
//  * Từ hiển thị đúng như trong khối chữ (giữ dấu Pāḷi/Việt), kèm ngôn ngữ và
//    trích dẫn để người dùng biết mình đang lưu cái gì, từ đâu.
//
// Widget thuần (không DB, không mạng, không plugin) để test hành vi được
// trong CI: xem `test/vocabulary/tipitaka_tap_wordlist_test.dart`.
import 'package:flutter/material.dart' hide Text;
import 'package:in4up/core/language/localized_material.dart';

import '../services/tipitaka_lookup_target.dart';

/// Hành động người dùng chọn trong sheet. Sheet KHÔNG tự thực thi gì.
enum TipitakaWordAction { lookup, save, rate, copy, dismiss }

class TipitakaWordLookupSheet extends StatelessWidget {
  const TipitakaWordLookupSheet({
    super.key,
    required this.word,
    required this.languageLabel,
    required this.source,
    required this.onAction,
    this.citation = '',
    this.sourceName = '',
    this.isWholeCluster = false,
    this.showRating = true,
  });

  /// Từ/cụm đúng như trong văn bản (đã cắt dấu câu biên ở phía gọi).
  final String word;

  /// Nhãn ngôn ngữ của khối chữ (vd `Pāḷi`, `Tiếng Việt`).
  final String languageLabel;

  /// Trích dẫn nguồn (vd `DN 1.1` hoặc `Đoạn 42`).
  final String citation;

  /// Nguồn tra đã xác định trên máy.
  final TipitakaLookupSource source;

  /// Tên nguồn hiển thị (vd `DPD`, tên bộ từ điển) — rỗng thì không hiện.
  final String sourceName;

  /// Cụm chữ không khoảng trắng (Thái/Miến) ⇒ nhãn "cụm" thay vì "từ".
  final bool isWholeCluster;

  /// Chấm độ khó chỉ bày khi tính năng chấm đang bật.
  final bool showRating;

  final ValueChanged<TipitakaWordAction> onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final subtitle = [
      languageLabel.trim(),
      citation.trim(),
    ].where((part) => part.isNotEmpty).join(' · ');
    final saveLabel = isWholeCluster
        ? 'Lưu cụm từ vào Worklist'
        : 'Lưu từ vào Worklist';
    final lookupLabel = source == TipitakaLookupSource.dpd
        ? 'Look up in the Pāḷi dictionary'
        : 'Tra từ điển';

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        word,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontStyle: FontStyle.italic,
                          height: 1.3,
                        ),
                      ),
                      if (subtitle.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            subtitle,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: context.uiText('Đóng'),
                  onPressed: () => onAction(TipitakaWordAction.dismiss),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            if (source == TipitakaLookupSource.none)
              Padding(
                padding: const EdgeInsets.only(top: 10, bottom: 4),
                child: Text(
                  context.uiText(
                    'Chưa có từ điển cho ngôn ngữ này trên máy. Bạn vẫn có thể lưu từ vào Worklist.',
                  ),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              )
            else if (sourceName.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10, bottom: 4),
                child: Text(
                  sourceName,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.secondary,
                  ),
                ),
              ),
            if (source != TipitakaLookupSource.none)
              ListTile(
                leading: const Icon(Icons.search),
                title: Text(context.uiText(lookupLabel)),
                subtitle: Text(word),
                onTap: () => onAction(TipitakaWordAction.lookup),
              ),
            ListTile(
              leading: const Icon(Icons.bookmark_add_outlined),
              title: Text(context.uiText(saveLabel)),
              subtitle: Text(word),
              onTap: () => onAction(TipitakaWordAction.save),
            ),
            if (showRating)
              ListTile(
                leading: const Icon(Icons.tune),
                title: Text(context.uiText('Đánh giá độ khó từ')),
                subtitle: Text(word),
                onTap: () => onAction(TipitakaWordAction.rate),
              ),
            ListTile(
              leading: const Icon(Icons.copy),
              title: Text(context.uiText('Sao chép kèm trích dẫn')),
              subtitle: Text(word),
              onTap: () => onAction(TipitakaWordAction.copy),
            ),
          ],
        ),
      ),
    );
  }
}
