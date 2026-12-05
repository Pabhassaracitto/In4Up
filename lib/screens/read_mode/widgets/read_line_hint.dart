// lib/screens/read_mode/widgets/read_line_hint.dart
//
// I4U18-READ-IPA-001 (F1.2 + F1.3) — snackbar + sheet hướng dẫn chế độ dòng.
//
// F1.2: mở file Word/DOCX (hoặc nguồn chữ theo dòng khác) → hiện một snackbar
//       dưới đáy nhắc "chạm dòng để hiện IPA, chạm từ để tra nghĩa", kèm nút
//       mở bảng hướng dẫn đầy đủ.
// F1.3: bảng hướng dẫn mở lại được bất cứ lúc nào qua nút Trợ giúp trên
//       ReadTopBar → người dùng bấm "Hiểu rồi" không bị mất tính năng.
//
// i18n: mọi nhãn đi qua `context.uiText(...)`/shim `Text`; bản dịch
// en/hi/zh/zh_TW/si nằm trong `lib/core/language/priority_ui_overrides.dart`
// (quy tắc vàng #5 + ADR-0002 — T2 phải có ngay trong cùng PR).

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';

import '../services/read_line_hint_service.dart';
import '../../../core/theme/tab_palette.dart';
class ReadLineHint {
  ReadLineHint._();

  /// Snackbar đáy màn hình (F1.2). Không tự mở sheet — người đọc đang muốn
  /// đọc, không muốn bị chặn bởi modal.
  static void showSnackBar(BuildContext context, {required bool wordSource}) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 7),
        backgroundColor: AppSurfaceTone.modal,
        content: Text(
          // READ-HINT-001 (audit 1.e): chạm một từ chỉ PHÁT ÂM; bảng tra từ
          // mở bằng cách GIỮ. Câu nhắc cũ hứa sai nên người dùng tưởng
          // bảng tra từ bị hỏng.
          wordSource
              ? context.uiText(
                  'Đã mở theo dòng: chạm một từ để nghe, chạm đúp để đọc và dịch cả dòng.')
              : context.uiText(
                  'Chạm một từ để nghe, chạm đúp để đọc và dịch cả dòng.'),
          style: const TextStyle(color: Colors.white, fontSize: 13),
        ),
        action: SnackBarAction(
          label: context.uiText('Xem hướng dẫn'),
          textColor: const Color(0xFF64B5F6),
          onPressed: () => showSheet(context),
        ),
      ),
    );
  }

  /// Bảng hướng dẫn đầy đủ (F1.3 — mở lại từ nút Trợ giúp).
  static Future<void> showSheet(BuildContext context) {
    return showAppGlassModalSheet<void>(
      context: context,
      backgroundColor: AppSurfaceTone.modal,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        top: false,
        // READ-SELECT-002: bảng có thêm dòng hướng dẫn mới ⇒ phải cuộn được,
        // nếu không sẽ tràn (RenderFlex overflow) trên máy thấp.
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey[600],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                sheetContext.uiText('Hướng dẫn đọc theo dòng'),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              // READ-HINT-001 (audit 1.e): thứ tự theo đúng việc người dùng
              // làm — dòng trước, từ sau; ghi chú IPA nằm NGAY DƯỚI dòng
              // nói về IPA (trong ngoặc) thay vì rơi xuống cuối bảng.
              // PSRC-248 (owner 2026-11-15): rà lại TỪNG dòng theo cử chỉ
              // thật trong mã sau PSRC-234 / READ-SELECT-002 / PSRC-236:
              //   * `TextLineWidget.onTap`  → chọn dòng (+ seek audio)
              //   * `WordTapPlainText`      → chạm từ = đọc từ + thẻ tra nhanh;
              //                              chạm đúp (từ HAY dòng) = đọc +
              //                              dịch CẢ DÒNG (popup dịch);
              //                              giữ từ = chọn nhiều từ (kéo);
              //   * `TextLineWidget.onLongPress` → bảng hành động của dòng
              //     ("Sửa dòng…" nằm TRONG bảng — giữ dòng không sửa ngay).
              // Bản cũ hứa "chạm hai lần vào từ: xem nghĩa nhanh" (không
              // còn) và "giữ một dòng: sửa nội dung" (đã bỏ từ IN4-36).
              const _HintRow(
                icon: Icons.touch_app_outlined,
                label:
                    'Chạm một dòng: chọn dòng đó (và nhảy audio tới đúng dòng nếu đang nghe).',
              ),
              const _HintRow(
                icon: Icons.spellcheck,
                label:
                    'Chưa thấy phiên âm? Bật IPA ở thanh công cụ phía trên.',
                parenthetical: true,
              ),
              const _HintRow(
                icon: Icons.record_voice_over_outlined,
                label:
                    'Chạm một từ hoặc một dòng: nghe phát âm và mở thẻ tra của từ đó.',
              ),
              // GLASS-TAB-003 — TÁCH BA DÒNG, vì "chạm hai lần" làm BA việc
              // khác nhau tuỳ nơi chạm. Bản cũ gộp thành "chạm hai lần vào một
              // từ hoặc một dòng: đọc và dịch cả dòng" — SAI với hành vi thật:
              //
              //   chạm đúp vào TỪ  → mở thẻ tra nhanh của từ
              //   chạm đúp vào DÒNG → mở bảng hành động (đọc/dịch/lưu)
              //   chạm đúp vùng TRỐNG → ẩn/hiện thanh công cụ
              //
              // Người dùng đã thử đúng thao tác được mô tả và thấy thanh bị ẩn
              // — vì họ chạm vào vùng trống giữa các dòng. Mô tả gộp không chỉ
              // thiếu chính xác, nó chỉ sai đường.
              const _HintRow(
                icon: Icons.flash_on_outlined,
                label: 'Chạm hai lần vào một TỪ: mở thẻ tra nhanh của từ đó.',
              ),
              const _HintRow(
                icon: Icons.format_line_spacing,
                label:
                    'Chạm hai lần vào một DÒNG: mở bảng hành động của dòng (đọc, dịch, lưu).',
              ),
              const _HintRow(
                icon: Icons.visibility_off_outlined,
                label:
                    'Chạm hai lần vào vùng trống: ẩn hoặc hiện thanh công cụ.',
              ),
              // READ-SELECT-002 (audit 1.e): GIỮ một từ ở chế độ ô chữ nay vào
              // chế độ CHỌN NHIỀU TỪ (kéo ngang để mở rộng) — bảng tra từ đầy
              // đủ chuyển sang nút "Từ chi tiết" trên thanh hành động của vùng
              // chọn. Bảng hướng dẫn phải nói đúng thao tác thật.
              const _HintRow(
                icon: Icons.menu_book_outlined,
                label:
                    'Giữ một từ ở chế độ ô chữ: vào chế độ chọn nhiều từ; nút Từ chi tiết mở bảng tra từ đầy đủ.',
              ),
              const _HintRow(
                icon: Icons.touch_app,
                label:
                    'Giữ một dòng: mở bảng hành động của dòng (đọc, lưu, sửa dòng…).',
              ),
              const _HintRow(
                icon: Icons.select_all,
                label:
                    'Muốn xử lý nhiều từ: giữ một từ rồi kéo ngang để chọn cả cụm (nút ✕ để thoát).',
              ),
              const _HintRow(
                icon: Icons.touch_app_outlined,
                label:
                    'Chưa chọn từ nào: 4 nút Dịch / Ngữ pháp / Phát âm / Từ điển chạy trên cả dòng đang đọc.',
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        ReadLineHintService.instance.dismissForever();
                        Navigator.of(sheetContext).pop();
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white70,
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.2),
                        ),
                      ),
                      child: Text(sheetContext.uiText('Đừng nhắc lại')),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.of(sheetContext).pop(),
                      style: FilledButton.styleFrom(
                        backgroundColor: TabPalette.read.color,
                      ),
                      child: Text(sheetContext.uiText('Hiểu rồi')),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HintRow extends StatelessWidget {
  final IconData icon;
  final String label;

  /// Ghi chú phụ của dòng ngay trên: thụt vào, chữ nhỏ hơn, đặt trong
  /// ngoặc đơn (ngoặc do widget thêm nên KHÔNG đẻ thêm khoá i18n).
  final bool parenthetical;

  const _HintRow({
    required this.icon,
    required this.label,
    this.parenthetical = false,
  });

  @override
  Widget build(BuildContext context) {
    final text = parenthetical
        ? '(${context.uiText(label)})'
        : context.uiText(label);
    return Padding(
      padding: EdgeInsets.only(bottom: 10, left: parenthetical ? 28 : 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: parenthetical ? 15 : 18,
            color: parenthetical
                ? const Color(0xFF64B5F6).withValues(alpha: 0.7)
                : const Color(0xFF64B5F6),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: parenthetical ? Colors.grey[400] : Colors.grey[300],
                fontSize: parenthetical ? 12 : 13,
                height: 1.35,
                fontStyle: parenthetical ? FontStyle.italic : FontStyle.normal,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
