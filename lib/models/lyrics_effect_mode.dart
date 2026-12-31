// lib/models/lyrics_effect_mode.dart
//
// THƯ-53 / LISTEN-LYRICS-EFFECTS-001 — hiệu ứng lời động cho tab Nghe.
//
// Vì sao enum nằm ở `lib/models` và KHÔNG import Flutter: provider
// (`karaoke_settings_provider`) + widget + test thuần Dart (chạy host VM)
// phải dùng chung một nguồn sự thật, đúng khuôn của `SubtitleVisibility`
// (Design 3). Nhờ vậy phần tính thời gian ngân sách hạt test được mà không
// cần dựng cây widget.
//
// Mặc định LUÔN là `plain` (chữ thường): hiệu ứng là tuỳ chọn người dùng bật,
// không bao giờ tự bật, và mọi lỗi/thiếu điều kiện đều quay về `plain`.

/// Chế độ hiệu ứng cho dòng lời đang phát.
///
/// - [plain] — chữ thường (mặc định an toàn): không ticker, không hạt, không
///   đổi bố cục. Đây là chế độ duy nhất luôn chạy được trên mọi máy.
/// - [goldDust] — «Bụi vàng hội tụ»: hạt bụi vàng bay vào đúng hình chữ của
///   dòng đang phát rồi tan ra khi hết dòng.
/// - [leafLetters] — «Lá bay xếp chữ»: lá nhỏ xoay nhẹ, xếp thành hình chữ.
enum LyricsEffectMode { plain, goldDust, leafLetters }

/// Khoá lưu bền (SharedPreferences). Cố ý KHÔNG dùng `.name` trực tiếp ở
/// nơi lưu: đổi tên enum sau này sẽ làm người dùng mất cài đặt, còn chuỗi
/// dưới đây là hợp đồng dữ liệu.
String lyricsEffectModeToId(LyricsEffectMode mode) => switch (mode) {
      LyricsEffectMode.plain => 'plain',
      LyricsEffectMode.goldDust => 'gold_dust',
      LyricsEffectMode.leafLetters => 'leaf_letters',
    };

/// Đọc khoá lưu bền. Giá trị lạ (bản cũ/bản tương lai/gõ sai) ⇒ `null` để
/// nơi gọi giữ nguyên mặc định — KHÔNG đoán, KHÔNG ném.
LyricsEffectMode? lyricsEffectModeFromId(String? value) {
  if (value == null) return null;
  return switch (value) {
    'plain' => LyricsEffectMode.plain,
    'gold_dust' => LyricsEffectMode.goldDust,
    'leaf_letters' => LyricsEffectMode.leafLetters,
    _ => null,
  };
}

extension LyricsEffectModeInfo on LyricsEffectMode {
  /// Có vẽ hạt/ dùng ticker hay không. `plain` là chế độ duy nhất trả `false`.
  bool get isAnimated => this != LyricsEffectMode.plain;

  /// Chuỗi hiển thị dạng NGUỒN (tiếng Việt) — đi qua `context.uiText(...)`
  /// để dịch; pack ưu tiên đã có đủ 8 locale (Golden Rule #5).
  String get labelSource => switch (this) {
        LyricsEffectMode.plain => 'Thường',
        LyricsEffectMode.goldDust => 'Bụi vàng hội tụ',
        LyricsEffectMode.leafLetters => 'Lá bay xếp chữ',
      };
}

/// Ngân sách hạt — trần CÓ THỂ CẤU HÌNH, không phải lời hứa 60 fps.
///
/// Thư 53 nêu rõ: trần khởi đầu 800–1200 chỉ là giả thuyết. Ở đây chọn
/// 900 hạt cho mức chuẩn và 420 cho mức nhẹ (bảng lời nhỏ/compact của tab
/// Nghe, hoặc khi người dùng thu nhỏ panel). Giá trị là **trần cứng**:
/// sampler và bộ dựng hạt đều không được vượt.
class LyricsEffectBudget {
  const LyricsEffectBudget({
    this.maxParticles = 900,
    this.sampleStep = 6.5,
    this.maxSampledCharacters = 320,
    this.minWindowMs = 480,
    this.convergeFraction = .45,
    this.disperseFraction = .32,
  })  : assert(maxParticles > 0),
        assert(sampleStep > 0),
        assert(convergeFraction > 0 && convergeFraction < 1),
        assert(disperseFraction > 0 && disperseFraction < 1);

  /// Trần số hạt được vẽ trong một khung hình.
  final int maxParticles;

  /// Bước lấy mẫu (logic px) giữa hai điểm trong cùng một ô chữ. Nhỏ hơn =
  /// nhiều điểm hơn = tốn hơn.
  final double sampleStep;

  /// Dòng dài hơn ngưỡng này thì KHÔNG lấy mẫu (hiện chữ thường): thà mất
  /// hiệu ứng còn hơn cắt chữ hoặc treo khung hình.
  final int maxSampledCharacters;

  /// Dòng ngắn hơn ngưỡng này (ms) thì không đủ chỗ cho hội tụ/giữ/phân tán —
  /// hiện chữ thường, không tạo mốc giả.
  final int minWindowMs;

  /// Tỉ lệ thời lượng dòng dành cho pha hội tụ và pha phân tán.
  final double convergeFraction;
  final double disperseFraction;

  static const LyricsEffectBudget standard = LyricsEffectBudget();

  /// Mức nhẹ: panel lời nhỏ, máy yếu hoặc người dùng chọn «nhẹ».
  static const LyricsEffectBudget light = LyricsEffectBudget(
    maxParticles: 420,
    sampleStep: 9,
    maxSampledCharacters: 220,
  );

  /// Tab Nghe dùng panel compact (cao ~140–260 dp) ⇒ mức nhẹ là mặc định
  /// hợp lý; tab Hiểu dùng mức chuẩn.
  static LyricsEffectBudget forCompact(bool compact) =>
      compact ? LyricsEffectBudget.light : LyricsEffectBudget.standard;
}
