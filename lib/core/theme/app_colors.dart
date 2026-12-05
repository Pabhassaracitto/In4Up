import 'package:flutter/material.dart';

/// 3-tier Apple HIG Dark Mode color system & semantic workspace tokens.
///
/// GLASS-SYNC-001 (owner 2026-11-24) — nền tảng màu nay là **bảng màu Sara
/// (Jade · Deep Ocean)** thay cho xanh tím cũ:
///
///   * `#06121E` — đại dương sâu (canvas)
///   * `#0B1B2B` — mặt kính chìm (AppBar / dock / drawer / panel)
///   * `#12283C` — mặt kính nổi (card / sheet / dialog / bubble)
///   * `#53D6BD` — ngọc bích (jade): vân phản chiếu + viền sáng
///   * `#F8F4EA` — ngà (ivory): chữ chính
///   * `#F4C95D` — vàng Bodhi: điểm nhấn
///
/// Vì mọi bề mặt đều tối (L* thấp), chữ trắng/ngà KHÔNG BAO GIỜ chạm vào
/// vùng sáng chói — đây là gốc của luật «gương sáng không trùng chữ trắng»
/// (xem `app_glass.dart` — sàn tối tối thiểu 0.74 alpha).
abstract final class AppColors {
  // ── 3-Tier Elevated Dark Surfaces (Sara Jade palette) ──────────────────
  /// Level 0: Root Scaffold / canvas background — đại dương sâu.
  static const Color bgBase = Color(0xFF06121E);

  /// Level 1: Cards, workspace headers, bottom docks, toolbars.
  static const Color surfaceElevated = Color(0xFF0B1B2B);

  /// Level 2: Modal bottom sheets, dialogs, floating bubbles & popovers.
  static const Color surfaceModal = Color(0xFF12283C);

  // ── Sara Jade Glass tokens (single source of truth cho hiệu ứng gương) ──
  /// Đại dương sâu nhất — đáy gradient kính.
  static const Color glassDeep = Color(0xFF06121E);

  /// Mặt kính chìm — nền sheet Sara (`_kSheetBg` cũ trong chat Sara).
  static const Color glassSheet = Color(0xFF0B1B2B);

  /// Mặt kính nổi — nền card Sara (`_kCardBg` cũ trong chat Sara).
  static const Color glassCard = Color(0xFF12283C);

  /// Tầng trung gian đại dương (avatar Sara `#163148`).
  static const Color glassOceanMid = Color(0xFF163148);

  /// Ngọc bích — vân phản chiếu, viền sáng, con trỏ. Chữ sáng trên nền này
  /// đạt tương phản ≥ 8:1 nên dùng được cho cả chữ lẫn icon.
  static const Color jade = Color(0xFF53D6BD);

  /// Ngọc bích nhạt (highlight specular).
  static const Color jadeSoft = Color(0xFF8FE6D4);

  /// Ngà — chữ chính (thay trắng tinh để dịu mắt trên nền đại dương).
  static const Color ivory = Color(0xFFF8F4EA);

  /// Vàng Bodhi — điểm nhấn thứ cấp (huy hiệu, streak, icon Sara).
  static const Color gold = Color(0xFFF4C95D);

  // ── Semantic Workspace Accents ─────────────────────────────────────────
  //
  // GLASS-TAB-003 #32 — nhóm này TRƯỚC ĐÂY là bảng màu Material gốc
  // (`#6C63FF` indigo, `#B388FF` purple-A, `#2196F3` blue, `#26C6DA` cyan,
  // `#FFB300` amber, `#4CAF50` green) — đúng nhóm "xanh còn sót từ đợt đổi
  // màu cũ". Ba vấn đề đo được:
  //
  // 1. **Trượt AA.** `accentPrimary #6C63FF` chỉ 3.49:1 trên `surfaceModal`
  //    và 3.08:1 trên card của mức nền "Nhẹ" — dưới 4.5 cho chữ.
  // 2. **Trỗi vào bảng tab.** `accentUnderstand #FFB300` có hue 77.9°, chỉ
  //    cách tab Hiểu `#C38D17` (80.1°) **2.1°** với chroma tương đương: trong
  //    tab Hiểu, màu accent KHÔNG phân biệt được với màu tab — đúng kiểu
  //    trỗi tệ nhất (không xấu, mà MẤT TÍN HIỆU). `accentRemember #4CAF50`
  //    cách tab Nhớ 5.7°, `accentRead #2196F3` cách tab Đọc 4.2°.
  // 3. **Xanh lạc quẻ.** Hue 279.8° / 298.7° / 208.3° không có trong ngôn
  //    ngữ màu của Sara.
  //
  // Nay cả sáu TRỎ VỀ MÀU TAB cùng tên. Không phải "màu mới": tab đã là hệ
  // accent duy nhất đúng, nên accent thứ cấp trong tab đó phải CHÍNH LÀ màu
  // tab. Đo lại trên cả ba mức nền: 4.52:1 – 7.00:1, không chỗ nào dưới AA.
  //
  // Giữ dạng `AppColors.accentX` (không xoá) vì 95 chỗ đang dùng; chỉ đổi
  // giá trị. `accentListen`/`accentSpeak` gộp về tab Nghe: trước đây chúng
  // là hai màu tím khác nhau cho cùng một khái niệm.
  static const Color accentPrimary = Color(0xFF419DE2); // = tab Đọc
  static const Color accentListen = Color(0xFFA886E1); // = tab Nghe
  static const Color accentSpeak = Color(0xFFA886E1); // = tab Nghe
  static const Color accentRead = Color(0xFF419DE2); // = tab Đọc
  static const Color accentWrite = Color(0xFF14A9CA); // = success (lam ngọc)
  static const Color accentUnderstand = Color(0xFFC38D17); // = tab Hiểu
  static const Color accentRemember = Color(0xFF4BA964); // = tab Nhớ

  // ── Status & Feedback ──────────────────────────────────────────────────
  //
  // GLASS-TAB-001 — ba màu này được DỜI HUE để không đụng bảng tab. Đo được:
  //
  //   success `#66BB6A`  H=144.9°  ←→  tab Nhớ `#4BA964` H=149.9°  (cách 5°)
  //   warning `#FFB300`  H= 77.9°  ←→  tab Hiểu `#C38D17` H= 80.1°  (cách 2°)
  //
  // Cùng chroma, cùng độ sáng ⇒ trong tab Nhớ, dấu "trả lời đúng" KHÔNG phân
  // biệt được với màu tab; trong tab Hiểu, cảnh báo cũng vậy. Đây là kiểu
  // trỗi tệ nhất: không phải xấu, mà là **mất tín hiệu**.
  //
  // Nay: success về lam ngọc 219° (cách tab Đọc 26°, cách jade 41°, cách
  // tab Nhớ 69°); warning sang cam 55° (cách tab Hiểu 25°). Cả hai ≥ 4.5:1
  // trên `surfaceModal`.
  //
  // GLASS-TAB-002 — vì sao success phải HẠ ĐỘ SÁNG (8.10:1 → 5.42:1):
  //
  // Bản `#43CFE5` đã đúng HUE nhưng sai ĐỘ SÁNG: L=.790 so với tab L=.660–.688.
  // Chroma bằng nhau (C=.120) nên nó không "gào" về sắc — nó gào về **sáng**:
  // tương phản 8.10:1, gấp 1.59× mọi màu tab (5.1:1). Đặt cạnh «Tạo tự động»
  // hay nhãn "Đang nghe trực tiếp", mắt đọc nó như một **màu thứ sáu sáng hơn
  // cả năm tab** — đúng cảm giác "xanh lạc quẻ" dù hue hợp lệ.
  //
  // Đo lại: dời H 210°→219°, hạ L .790→.680 (ĐÚNG dải tab), giữ C=.120 (đúng
  // chroma jade). Kết quả 5.42:1 — chỉ nhô 1.05× thay vì 1.59×, và vẫn cách
  // tab gần nhất (Đọc) 25.7°, cách jade 40.7°.
  //
  // Bài học ghi ở SKILL.md quy tắc #7: trỗi có BỐN cơ chế — chroma, hue,
  // theme seed, và **độ sáng (tương phản)**. Cổng chroma không bắt được cái
  // thứ tư.

  /// Thành công — lam ngọc đậm vừa. 5.42:1 trên `surfaceModal` (bằng dải tab).
  static const Color success = Color(0xFF14A9CA);

  /// Cảnh báo — cam. 5.41:1 trên `surfaceModal`.
  static const Color warning = Color(0xFFE0843E);

  /// Nguy hiểm — đỏ san hô. Giữ nguyên: không tab nào ở vùng 25°.
  static const Color danger = Color(0xFFEF5350);

  // ── Màu cấp 3 (phân loại trong một danh sách) ──────────────────────────
  //
  // Ba thứ dưới đây KHÔNG phải màu tab và cũng không phải màu trạng thái:
  // chúng phân biệt các HẠNG MỤC trong một danh sách đã có màu chủ. Trước
  // đây cả ba dùng chung `#9C27B0` (tím) — một màu không thuộc bảng nào,
  // chroma 0.215. Khi nó nằm cạnh tab Đọc (xanh dương) thì không gào, nhưng
  // nằm cạnh tab Nghe (violet) thì lại là "tím khác tím" mà không rõ nghĩa.
  //
  // Quy tắc: mỗi màu cấp 3 phải cách MỌI tab ≥ 25° và cách jade ≥ 25°, để
  // nó luôn đọc là "một thứ khác", không phải tab thứ sáu.

  /// Từ loại trong từ điển (danh từ · động từ · tính từ). Hồng san hô:
  /// cách tab gần nhất 70°, không trùng `danger` (25°).
  static const Color categoryGrammar = Color(0xFFD48490);

  /// Nguyên âm đôi / phụ âm trong bảng âm vị. Xám ấm — trung tính có chủ ý:
  /// đây là nhãn KHOA HỌC, không được tranh màu với điểm số phát âm.
  static const Color categoryPhoneme = Color(0xFFA99A90);

  /// Nhóm video (thư viện + trình phát). Cam đất, TỐI hơn `warning` 0.12
  /// độ sáng OKLCH ⇒ cùng vùng ấm nhưng đọc ra hai bậc khác nhau, không
  /// tranh nhau. 5.47:1 trên `surfaceModal`.
  static const Color categoryVideo = Color(0xFFCD8D6D);

  // ── Typography & Hairline Borders ──────────────────────────────────────
  static const Color textPrimary = Color(0xFFF8F4EA);
  static const Color textSecondary = Color(0xFFCBD5E1);
  static const Color textMuted = Color(0xFF94A3B8);

  /// 1px hairline border (`rgba(255, 255, 255, 0.07)`).
  static const Color borderSubtle = Color(0x12FFFFFF);
  static const Color borderStrong = Color(0x24FFFFFF);

  /// Viền ngọc bích của mặt kính (0.28 alpha) — luôn đủ mảnh để không thành
  /// mảng sáng lớn sau lưng chữ.
  static const Color borderJade = Color(0x4753D6BD);
}
