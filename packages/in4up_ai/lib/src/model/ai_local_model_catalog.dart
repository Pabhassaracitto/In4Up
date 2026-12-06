// packages/in4up_ai/lib/src/model/ai_local_model_catalog.dart
//
// AI-MODEL-002 — catalog model GGUF CỤ THỂ gắn với [AiLocalProfile].
//
// Phạm vi & ràng buộc cứng:
//  * KHÔNG ước tính lại RAM: mọi verdict đi qua [assessAiLocalModelFit]
//    (PSRC-253) nên `estimatedPeakBytes`, trần cứng/mềm và
//    [AiModelFitVerdict.guaranteedSafe] == false giữ nguyên một nguồn sự thật.
//  * KHÔNG tự tải model: app chỉ hiện thông tin + mở TRANG NGUỒN để người dùng
//    tự tải đúng [AiLocalModelSpec.fileName] rồi tự import .gguf (PSRC-253).
//  * KHÔNG bịa URL: [sourceUrl] chỉ điền trang đã mở kiểm tra thật, kèm NGÀY
//    KIỂM ngay trong comment và [sourceCheckedOn]. URL chưa kiểm được ⇒ để
//    `sourceUrl: ''`, `sourceCheckedOn: null` và ghi "chưa xác minh";
//    [verifiedSourceUrl] trả null để UI không thể mở link đoán.
//  * [profile] là NHÓM GỢI Ý theo mức RAM đỉnh ước tính của từng model, không
//    thay thế [profileForFileBytes] (hàm phân loại thuần theo dung lượng file
//    của PSRC-253). Ví dụ Qwen2.5-3B / Llama-3.2-3B Q4_K_M có file ~1,9–2,0 GiB
//    nhưng RAM đỉnh ước tính ~2,7–2,8 GiB nên thuộc nhóm Balanced.
//  * [approxFileMB] dùng cùng quy ước với `ai_local_model_fit.dart`: MiB nhị
//    phân (bytes / 1024², làm tròn) dù nhãn UI giữ chữ "MB". Số byte thật của
//    file tại nguồn được ghi trong comment từng model để đối chiếu.
//
// File THUẦN Dart — test chạy trên host VM, không cần Flutter/plugin/mạng.

import 'ai_local_model_fit.dart';

bool _isSameCalendarDate(DateTime date, String isoDate) {
  final year = date.year.toString().padLeft(4, '0');
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '$year-$month-$day' == isoDate;
}

/// Một bản GGUF cụ thể (một file `quant` xác định) của model mở trọng lượng.
class AiLocalModelSpec {
  /// Khoá ổn định (chữ thường, gạch nối) cho Key/UI/test — không dịch.
  final String id;

  /// Tên model hiển thị (tên riêng, giữ nguyên gốc).
  final String displayName;

  /// Bậc tham số ngắn: `'1B'`, `'1.5B'`, `'2B'`, `'3B'`, `'3.8B'`, `'7B'`.
  final String parameterLabel;

  /// Mã quantization của file, vd. `'Q4_K_M'`.
  final String quant;

  /// Dung lượng file xấp xỉ (MiB nhị phân, làm tròn từ kích thước tại nguồn).
  /// Chỉ để hiển thị + preflight sơ bộ; file thật trên máy vẫn được đo lại
  /// bằng `File.lengthSync` trong `AiServiceFacade` trước khi nạp native.
  final int approxFileMB;

  /// Nhóm profile tương ứng (Lite / Balanced / Full).
  final AiLocalProfile profile;

  /// Tên license theo metadata nguồn (không gộp mọi model thành "open").
  final String license;

  /// Tên file `.gguf` đúng tại nguồn để người dùng chọn tải thủ công.
  final String fileName;

  /// URL trang nguồn ĐÃ kiểm tra. Để `''` khi chưa xác minh — không đoán.
  final String sourceUrl;

  /// Ngày kiểm URL nguồn dạng `YYYY-MM-DD`; `null` khi chưa xác minh.
  final String? sourceCheckedOn;

  /// Model mặc định app đang dùng (Gemma-2-2B-it Q4_K_M).
  final bool isCurrentDefault;

  const AiLocalModelSpec({
    required this.id,
    required this.displayName,
    required this.parameterLabel,
    required this.quant,
    required this.approxFileMB,
    required this.profile,
    required this.license,
    required this.fileName,
    required this.sourceUrl,
    required this.sourceCheckedOn,
    this.isCurrentDefault = false,
  });

  static final RegExp _checkedDatePattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  /// Chỉ true khi có URL https VÀ ngày kiểm hợp lệ. URL rỗng/thiếu ngày kiểm
  /// được xem là chưa xác minh kể cả khi ai đó lỡ điền chuỗi.
  bool get hasVerifiedSource {
    final raw = sourceUrl.trim();
    if (raw.isEmpty) return false;
    final checked = sourceCheckedOn;
    if (checked == null || !_checkedDatePattern.hasMatch(checked)) {
      return false;
    }
    // `DateTime.tryParse` tự tràn ngày (2026-02-30 → 2026-03-02): so lại nhãn
    // YYYY-MM-DD để ngày không tồn tại trên lịch không được coi là đã kiểm.
    final parsedDate = DateTime.tryParse(checked);
    if (parsedDate == null ||
        !_isSameCalendarDate(parsedDate, checked)) {
      return false;
    }
    final uri = Uri.tryParse(raw);
    return uri != null &&
        uri.scheme == 'https' &&
        uri.host.isNotEmpty &&
        !uri.hasQuery &&
        !uri.hasFragment;
  }

  /// URL an toàn để mở trang nguồn; `null` khi chưa xác minh.
  String? get verifiedSourceUrl => hasVerifiedSource ? sourceUrl.trim() : null;

  /// Dung lượng xấp xỉ (byte nhị phân) đưa vào [assessAiLocalModelFit].
  int get approxFileBytes => approxFileMB * 1024 * 1024;

  /// Đánh giá bằng ĐÚNG hàm PSRC-253 — không nhân bản công thức/ngưỡng RAM.
  /// [AiModelFitVerdict.guaranteedSafe] vì thế luôn giữ `false`.
  AiModelFitVerdict assessFit({
    int? totalRamBytes,
    AiLocalProfile? requestedProfile,
    bool userConfirmedRisk = false,
  }) {
    return assessAiLocalModelFit(
      modelFileBytes: approxFileBytes,
      totalRamBytes: totalRamBytes,
      requestedProfile: requestedProfile,
      userConfirmedRisk: userConfirmedRisk,
    );
  }
}

/// Danh sách model mở trọng lượng (GGUF Q4_K_M), không khoá vào một vendor:
/// Qwen (Alibaba), Llama (Meta), Gemma (Google), Phi (Microsoft), Mistral AI.
///
/// Quy ước khi thêm/sửa entry:
///  1. Mở trang nguồn + đối chiếu file `Q4_K_M` thật (tên file, byte size,
///     license, trạng thái gated).
///  2. Ghi `// Kiểm YYYY-MM-DD: ...` ngay trên dòng `sourceUrl` và cập nhật
///     [AiLocalModelSpec.sourceCheckedOn] cùng ngày.
///  3. Không kiểm được ⇒ `sourceUrl: ''`, `sourceCheckedOn: null` kèm comment
///     `chưa xác minh`. Tuyệt đối không ghép URL từ tên model.
class AiLocalModelCatalog {
  AiLocalModelCatalog._();

  /// Nhãn trạng thái khi URL nguồn để trống (logic/test dùng mã này; UI dịch).
  static const String unverifiedSourceCode = 'chua_xac_minh';

  static const List<AiLocalModelSpec> models = [
    // ── Lite — file ~0,8–2 GB thập phân; RAM đỉnh ước tính ~1,3–2,4 GiB ──
    AiLocalModelSpec(
      id: 'qwen2.5-1.5b-instruct-q4-k-m',
      displayName: 'Qwen2.5-1.5B-Instruct',
      parameterLabel: '1.5B',
      quant: 'Q4_K_M',
      // 1.117.320.736 byte = 1065,56 MiB (HF hiển thị 1.12 GB thập phân).
      approxFileMB: 1066,
      profile: AiLocalProfile.lite,
      license: 'Apache-2.0',
      fileName: 'qwen2.5-1.5b-instruct-q4_k_m.gguf',
      // Kiểm 2026-12-09: HTTP 200 trang model + HF API `?blobs=true` có đúng
      // file Q4_K_M 1117320736 byte, license `apache-2.0`, gated=false,
      // rev 91cad51170dc346986eccefdc2dd33a9da36ead9 (repo chính thức Qwen).
      sourceUrl: 'https://huggingface.co/Qwen/Qwen2.5-1.5B-Instruct-GGUF',
      sourceCheckedOn: '2026-12-09',
    ),
    AiLocalModelSpec(
      id: 'llama-3.2-1b-instruct-q4-k-m',
      displayName: 'Llama-3.2-1B-Instruct',
      parameterLabel: '1B',
      quant: 'Q4_K_M',
      // 807.694.464 byte = 770,28 MiB (HF hiển thị 0.81 GB thập phân).
      approxFileMB: 770,
      profile: AiLocalProfile.lite,
      // SPDX trên HF: `llama3.2` — yêu cầu ghi "Built with Llama" khi phát
      // hành lại và điều khoản riêng nếu >700 triệu MAU; model gốc:
      // meta-llama/Llama-3.2-1B-Instruct.
      license: 'Llama 3.2 Community License',
      fileName: 'Llama-3.2-1B-Instruct-Q4_K_M.gguf',
      // Kiểm 2026-12-09: HTTP 200 trang model + HF API (`?blobs=true` và
      // `/tree/main`) có file Q4_K_M 807694464 byte (1 file, Split=false),
      // license `llama3.2`, gated=false,
      // rev 067b946cf014b7c697f3654f621d577a3e3afd1c.
      sourceUrl: 'https://huggingface.co/bartowski/Llama-3.2-1B-Instruct-GGUF',
      sourceCheckedOn: '2026-12-09',
    ),
    AiLocalModelSpec(
      id: 'gemma-2-2b-it-q4-k-m',
      displayName: 'Gemma-2-2B-it',
      parameterLabel: '2B',
      quant: 'Q4_K_M',
      // 1.708.582.752 byte = 1629,43 MiB (HF hiển thị 1.71 GB thập phân).
      approxFileMB: 1629,
      profile: AiLocalProfile.lite,
      // Model gốc google/gemma-2-2b-it yêu cầu chấp nhận Gemma Terms of Use.
      // (Chat template Jinja gốc của model không nhận role `system`; riêng
      // native app hiện gọi completion text thuần qua `in4up_ai_generate`.)
      license: 'Gemma Terms of Use',
      fileName: 'gemma-2-2b-it-Q4_K_M.gguf',
      // Kiểm 2026-12-09: HTTP 200 trang model + HF API `?blobs=true` có đúng
      // file Q4_K_M 1708582752 byte, license `gemma`, gated=false ở mirror
      // quant này, rev 855f67caed130e1befc571b52bd181be2e858883.
      sourceUrl: 'https://huggingface.co/bartowski/gemma-2-2b-it-GGUF',
      sourceCheckedOn: '2026-12-09',
      isCurrentDefault: true,
    ),

    // ── Balanced — RAM đỉnh ước tính ~2,7–3,2 GiB ────────────────────────
    AiLocalModelSpec(
      id: 'qwen2.5-3b-instruct-q4-k-m',
      displayName: 'Qwen2.5-3B-Instruct',
      parameterLabel: '3B',
      quant: 'Q4_K_M',
      // 2.104.932.768 byte = 2007,42 MiB (HF hiển thị 2.1 GB thập phân).
      // File ≤ 2048 MiB nhưng RAM đỉnh ước tính ~2,8 GiB ⇒ nhóm Balanced;
      // trần cứng/mềm vẫn do `assessAiLocalModelFit` quyết theo byte file.
      approxFileMB: 2007,
      profile: AiLocalProfile.balanced,
      // KHÁC bản 1.5B/7B: Qwen2.5-3B dùng Qwen Research License
      // (`license: other`, `license_name: qwen-research`, phi thương mại).
      license: 'Qwen Research License',
      fileName: 'qwen2.5-3b-instruct-q4_k_m.gguf',
      // Kiểm 2026-12-09: HTTP 200 trang model + `/tree/main` + HF API
      // `?blobs=true` có file Q4_K_M 2104932768 byte (1 file),
      // license_name `qwen-research`, gated=false,
      // rev 7dabda4d13d513e3e842b20f0d435c732f172cbe (repo chính thức Qwen).
      sourceUrl: 'https://huggingface.co/Qwen/Qwen2.5-3B-Instruct-GGUF',
      sourceCheckedOn: '2026-12-09',
    ),
    AiLocalModelSpec(
      id: 'phi-3.5-mini-instruct-q4-k-m',
      displayName: 'Phi-3.5-mini-instruct',
      parameterLabel: '3.8B',
      quant: 'Q4_K_M',
      // 2.393.232.672 byte = 2282,36 MiB (HF hiển thị 2.39 GB thập phân).
      approxFileMB: 2282,
      profile: AiLocalProfile.balanced,
      license: 'MIT',
      fileName: 'Phi-3.5-mini-instruct-Q4_K_M.gguf',
      // Kiểm 2026-12-09: HTTP 200 trang model + HF API `?blobs=true` có đúng
      // file Q4_K_M 2393232672 byte (1 file, Split=false), license `mit`,
      // gated=false, rev 6d70da17e749a471ccb62ade694486011a75cda3
      // (base_model: microsoft/Phi-3.5-mini-instruct).
      sourceUrl: 'https://huggingface.co/bartowski/Phi-3.5-mini-instruct-GGUF',
      sourceCheckedOn: '2026-12-09',
    ),
    AiLocalModelSpec(
      id: 'llama-3.2-3b-instruct-q4-k-m',
      displayName: 'Llama-3.2-3B-Instruct',
      parameterLabel: '3B',
      quant: 'Q4_K_M',
      // 2.019.377.696 byte = 1925,83 MiB (HF hiển thị 2.02 GB thập phân).
      // File ≤ 2048 MiB nhưng RAM đỉnh ước tính ~2,7 GiB ⇒ nhóm Balanced.
      approxFileMB: 1926,
      profile: AiLocalProfile.balanced,
      license: 'Llama 3.2 Community License',
      fileName: 'Llama-3.2-3B-Instruct-Q4_K_M.gguf',
      // Kiểm 2026-12-09: HTTP 200 trang model + HF API (`?blobs=true` và
      // `/tree/main`) có file Q4_K_M 2019377696 byte (1 file, Split=false),
      // license `llama3.2`, gated=false,
      // rev 5ab33fa94d1d04e903623ae72c95d1696f09f9e8.
      sourceUrl: 'https://huggingface.co/bartowski/Llama-3.2-3B-Instruct-GGUF',
      sourceCheckedOn: '2026-12-09',
    ),

    // ── Full — file ~4,4–4,7 GB thập phân; RAM đỉnh ước tính ~5,5–5,8 GiB ─
    AiLocalModelSpec(
      id: 'qwen2.5-7b-instruct-q4-k-m',
      displayName: 'Qwen2.5-7B-Instruct',
      parameterLabel: '7B',
      quant: 'Q4_K_M',
      // 4.683.074.240 byte = 4466,13 MiB (HF hiển thị 4.68 GB thập phân).
      approxFileMB: 4466,
      profile: AiLocalProfile.full,
      license: 'Apache-2.0',
      fileName: 'Qwen2.5-7B-Instruct-Q4_K_M.gguf',
      // Kiểm 2026-12-09: HTTP 200 trang model + HF API `?blobs=true` có đúng
      // file Q4_K_M 4683074240 byte (1 file, Split=false), license
      // `apache-2.0`, gated=false,
      // rev 8911e8a47f92bac19d6f5c64a2e2095bd2f7d031.
      // Ghi chú: repo Qwen/Qwen2.5-7B-Instruct-GGUF (rev bb5d59e, cùng kiểm
      // 2026-12-09) tách Q4_K_M thành 2 phần 00001/00002; chọn bản 1 file
      // này để khớp luồng user tự tải rồi import một file .gguf.
      sourceUrl: 'https://huggingface.co/bartowski/Qwen2.5-7B-Instruct-GGUF',
      sourceCheckedOn: '2026-12-09',
    ),
    AiLocalModelSpec(
      id: 'mistral-7b-instruct-v0.3-q4-k-m',
      displayName: 'Mistral-7B-Instruct-v0.3',
      parameterLabel: '7B',
      quant: 'Q4_K_M',
      // 4.372.812.000 byte = 4170,24 MiB (HF hiển thị 4.37 GB thập phân).
      approxFileMB: 4170,
      profile: AiLocalProfile.full,
      license: 'Apache-2.0',
      fileName: 'Mistral-7B-Instruct-v0.3-Q4_K_M.gguf',
      // Kiểm 2026-12-09: HTTP 200 trang model + HF API `?blobs=true` có đúng
      // file Q4_K_M 4372812000 byte, license `apache-2.0`, gated=false,
      // rev 61fd4167fff3ab01ee1cfe0da183fa27a944db48
      // (base_model: mistralai/Mistral-7B-Instruct-v0.3; chat template Jinja
      // gốc chỉ nhận user/assistant — native app gọi completion text thuần).
      sourceUrl:
          'https://huggingface.co/bartowski/Mistral-7B-Instruct-v0.3-GGUF',
      sourceCheckedOn: '2026-12-09',
    ),
  ];

  /// Model thuộc một profile, giữ nguyên thứ tự khai báo.
  static List<AiLocalModelSpec> forProfile(AiLocalProfile profile) => models
      .where((model) => model.profile == profile)
      .toList(growable: false);

  /// Tra theo [AiLocalModelSpec.id]; trả `null` nếu không có (không đoán).
  static AiLocalModelSpec? byId(String id) {
    for (final model in models) {
      if (model.id == id) return model;
    }
    return null;
  }
}

/// Phần số `X.X` (GiB, 1 chữ số thập phân) của RAM đỉnh ƯỚC TÍNH do
/// [assessAiLocalModelFit] trả về. UI đặt vào template dịch
/// `'≈ {value0} GB RAM đỉnh (ước tính) · {value1} MB tải'` — không tự nhân
/// hệ số RAM ở tầng hiển thị.
String formatAiEstimatedPeakGb(int estimatedPeakBytes) =>
    (estimatedPeakBytes / (1024 * 1024 * 1024)).toStringAsFixed(1);

// ──────────────────────────────────────────────────────────────────────
// PHẦN SONG SONG — giữ nguyên cam kết của commit item-4 (rebase 251e):
// `kAiLocalModelCatalog` là danh sách URL tải TRỰC TIẾP (resolve/main,
// size đo thật 2026-12-05) dùng bởi dialog chọn URL trong
// stt_model_settings_screen (luồng HEAD-probe + preflight, KHÔNG bypass).
// `AiLocalModelCatalog.models` phía trên là AI-MODEL-002 (trang nguồn,
// app không tự tải). Hai API cùng tồn tại tới khi hợp nhất có chủ đích.
// ──────────────────────────────────────────────────────────────────────
// packages/in4up_ai/lib/src/model/ai_local_model_catalog.dart
//
// Catalog model AI local "curated" — URL THẬT và kích thước THẬT (byte).
//
// Số liệu đo từ HuggingFace API (`GET /api/models/<repo>/tree/main`) ngày
// 2026-12-05: mỗi entry ghi đúng file .gguf và `sizeBytes` lúc soạn catalog.
//
// Nguyên tắc chọn entry (để khỏi phải bịa URL "giống thật"):
//  * Chỉ file .gguf THUẦN một mảnh — downloader tải MỘT URL, không gộp
//    shard `-0000N-of-0000M` (vd Qwen2.5-7B Q4_K_M bị chia 2 file ⇒ loại).
//  * Chỉ quant Q4_K_M — cân bằng chất lượng/kích thước cho điện thoại.
//  * Repo ungated, còn sống đã kiểm tra qua API cùng ngày (repo mặc định cũ
//    `cognitivecomputations/Gemma-2-2b-it-GGUF` đã bị xoá ⇒ thay bằng bản
//    bartowski cùng quant — `AiModelConfig.defaultDownloadUrl` trỏ theo).
//
// `sizeBytes` chỉ là số đo lúc soạn catalog — KHÔNG phải cam kết thời gian
// tải hay RAM chạy: trước khi tải app vẫn HEAD-probe bằng
// `probeModelDownloadFit` rồi chạy preflight `assessAiLocalModelFit`
// (cùng bộ ngưỡng với file import tay) — catalog không bypass bước nào.


/// Một model trong danh sách chọn sẵn.
class AiCatalogModelEntry {
  const AiCatalogModelEntry({
    required this.id,
    required this.label,
    required this.repo,
    required this.fileName,
    required this.sizeBytes,
  });

  /// id ổn định cho test pin — không dịch, không đổi (nếu đổi thì đổi test).
  final String id;

  /// Tên hiển thị — giữ nguyên tên model gốc (ASCII, không cần dịch).
  final String label;

  /// `<org>/<repo>` trên HuggingFace.
  final String repo;

  /// Tên file .gguf trong repo (một mảnh, quant Q4_K_M).
  final String fileName;

  /// Kích thước file đo được lúc soạn catalog (byte).
  final int sizeBytes;

  /// URL tải trực tiếp (`resolve/main` — không cần JS/redirection).
  String get url => 'https://huggingface.co/$repo/resolve/main/$fileName';

  /// Profile gợi ý theo CÙNG ngưỡng của preflight RAM — để UI đặt nhãn
  /// lite/balanced/full cạnh size, không tự bịa ngưỡng mới.
  AiLocalProfile get suggestedProfile => profileForFileBytes(sizeBytes);
}

/// Sắp theo kích thước tăng dần — máy yếu thấy model nhẹ trước.
/// Thứ tự này là một phần của API test pin (đổi thứ tự = đổi test).
const List<AiCatalogModelEntry> kAiLocalModelCatalog = <AiCatalogModelEntry>[
  AiCatalogModelEntry(
    id: 'qwen2.5-0.5b-it-q4km',
    label: 'Qwen2.5 0.5B Instruct',
    repo: 'Qwen/Qwen2.5-0.5B-Instruct-GGUF',
    fileName: 'qwen2.5-0.5b-instruct-q4_k_m.gguf',
    sizeBytes: 491400032,
  ),
  AiCatalogModelEntry(
    id: 'qwen2.5-1.5b-it-q4km',
    label: 'Qwen2.5 1.5B Instruct',
    repo: 'Qwen/Qwen2.5-1.5B-Instruct-GGUF',
    fileName: 'qwen2.5-1.5b-instruct-q4_k_m.gguf',
    sizeBytes: 1117320736,
  ),
  AiCatalogModelEntry(
    id: 'gemma-2-2b-it-q4km',
    label: 'Gemma 2 2B it',
    repo: 'bartowski/gemma-2-2b-it-GGUF',
    fileName: 'gemma-2-2b-it-Q4_K_M.gguf',
    sizeBytes: 1708582752,
  ),
  AiCatalogModelEntry(
    id: 'llama-3.2-3b-it-q4km',
    label: 'Llama 3.2 3B Instruct',
    repo: 'bartowski/Llama-3.2-3B-Instruct-GGUF',
    fileName: 'Llama-3.2-3B-Instruct-Q4_K_M.gguf',
    sizeBytes: 2019377696,
  ),
  AiCatalogModelEntry(
    id: 'phi-3.5-mini-it-q4km',
    label: 'Phi 3.5 mini Instruct',
    repo: 'bartowski/Phi-3.5-mini-instruct-GGUF',
    fileName: 'Phi-3.5-mini-instruct-Q4_K_M.gguf',
    sizeBytes: 2393232672,
  ),
  AiCatalogModelEntry(
    id: 'llama-3.1-8b-it-q4km',
    label: 'Llama 3.1 8B Instruct',
    repo: 'bartowski/Meta-Llama-3.1-8B-Instruct-GGUF',
    fileName: 'Meta-Llama-3.1-8B-Instruct-Q4_K_M.gguf',
    sizeBytes: 4920739232,
  ),
];
