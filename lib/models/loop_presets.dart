import 'loop_advance.dart';

class LoopPresets {
  LoopPresets._(); // Không cho khởi tạo

  /// Badge cycle trên Listen Screen: tap để chuyển mode LẶP BÀI (khác với
  /// số lần lặp A-B). `-1` ở đây là "lặp bài vô hạn" — chỉ MỘT `∞`, không
  /// phải lỗi user báo (lỗi nằm ở `dropdownValues` bên dưới).
  static const List<int> badgeModes = [0, 1, 3, 5, -1];
  static const List<String> badgeLabels = ['Lặp', '1×', '3×', '5×', '∞'];

  /// Dropdown / chip chọn số lần lặp A-B.
  /// AUDIT-1.21.0 #8: trước đây `[-1, 0, 1, …]` + `labelFor(count <= 0)`
  /// ⇒ HAI mục "∞ ∞" đứng đầu (đúng lỗi user báo:
  /// "∞ ∞ 1× 3× 5× 7× … 20×"). Với A-B, `0` và `-1` ĐỀU là "không giới hạn"
  /// (`_maxLoopCount > 0` mới dừng) ⇒ giữ MỘT `∞` (= 0), `-1` chỉ gom về 0
  /// khi đọc cài đặt cũ.
  static const List<int> dropdownValues = [0, 1, 3, 5, 7, 10, 15, 20];

  /// Label cho giá trị bất kỳ
  static String labelFor(int count) {
    if (count <= 0) return '∞';
    return '${count}x';
  }

  /// Tìm index an toàn trong badgeModes
  static int safeBadgeIndex(int maxLoopCount) {
    final idx = badgeModes.indexOf(maxLoopCount);
    return idx >= 0 ? idx : 0;
  }

  /// Value an toàn cho dropdown / chip: `-1` (cài đặt cũ) được gom về `0`
  /// để danh sách chọn không bao giờ có 2 mục `∞`.
  static int safeDropdownValue(int maxLoopCount) {
    if (maxLoopCount < 0) return 0;
    return dropdownValues.contains(maxLoopCount) ? maxLoopCount : 0;
  }

  /// PSRC-178 / PSRC-275 — nhãn của nút "lặp phần tiếp theo" trong popup A–B.
  ///
  /// Nút này làm HAI việc khác nhau:
  ///   • có lời VÀ vùng A–B khớp mốc thời gian của dòng ⇒ nhảy sang **câu** kế
  ///     tiếp theo mốc dòng;
  ///   • chưa có lời (hoặc A–B không khớp mốc dòng nào) ⇒ dịch vùng lặp sang
  ///     một **đoạn** cùng độ dài B − A, bắt đầu tại B
  ///     (vd. A=5s, B=8s ⇒ đoạn mới 8s→11s).
  /// Nhãn phải nói đúng việc sắp làm, nếu không người dùng tưởng app nhảy sai.
  static String nextRepeatLabel({required bool hasLyrics}) =>
      hasLyrics ? 'Lặp câu tiếp' : 'Lặp đoạn tiếp';

  /// PSRC-275 — nhãn chính xác khi biết vùng A–B có khớp mốc dòng lời hay
  /// không. Dùng cái này ở UI để nhãn khớp đúng việc nút sắp làm (vùng A–B
  /// lệch mốc dòng thì nút lặp theo KHOẢNG THỜI GIAN, không phải theo câu).
  ///
  /// THƯ-39: chữ ký này giữ nguyên để không vỡ caller cũ, nhưng KHÔNG còn
  /// dùng ở UI production — cổng "khớp mốc trong 50 ms" là chính là nguyên
  /// nhân owner báo "có lời vẫn theo khoảng". UI nay dùng [nextRepeatLabelForBasis].
  @Deprecated('THƯ-39: dùng nextRepeatLabelForBasis (xem ADR-0102)')
  static String nextRepeatLabelFor({
    required bool hasLyrics,
    required bool alignsWithLines,
  }) =>
      (hasLyrics && alignsWithLines) ? 'Lặp câu tiếp' : 'Lặp đoạn tiếp';

  /// LISTEN-AB-CONTEXT-001 (THƯ-39) — nhãn nút lặp tiếp theo CĂN CỨ THỰC TẾ
  /// sắp dùng ([LoopAdvanceBasis] từ preview cùng phép tính với hành động):
  /// chỉ gọi là "câu" khi lần bấm tới thật sự nhảy theo mốc câu.
  static String nextRepeatLabelForBasis(LoopAdvanceBasis basis) =>
      basis == LoopAdvanceBasis.sentence ? 'Lặp câu tiếp' : 'Lặp đoạn tiếp';

  /// THƯ-39 — nhãn ba lựa chọn chế độ lặp tiếp (mặc định Tự động). Chuỗi
  /// nguồn tiếng Việt đi qua shim `uiText` ở UI nên locale ≠ vi không bao giờ
  /// thấy tiếng Việt (pack ưu tiên + English fallback — xem ADR-0102).
  static String advanceModeLabel(LoopAdvanceMode mode) {
    switch (mode) {
      case LoopAdvanceMode.auto:
        return 'Tự động';
      case LoopAdvanceMode.sentence:
        return 'Theo câu';
      case LoopAdvanceMode.interval:
        return 'Theo khoảng';
    }
  }

  /// Mọi chế độ theo đúng thứ tự hiển thị trên bộ chọn ba lựa chọn.
  static const List<LoopAdvanceMode> advanceModes = [
    LoopAdvanceMode.auto,
    LoopAdvanceMode.sentence,
    LoopAdvanceMode.interval,
  ];
}
