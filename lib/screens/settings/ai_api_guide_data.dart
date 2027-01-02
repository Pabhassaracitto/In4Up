// lib/screens/settings/ai_api_guide_data.dart
//
// THƯ 60 (AI-API-GUIDE-001) — sổ thu gọn "Hướng dẫn lấy API".
//
// Dữ liệu thuần tham khảo: HIỆN link chính thức + điều kiện free/trial/paid,
// hạn mức, khu vực và quyền riêng tư. KHÔNG đăng ký provider, KHÔNG gắn key,
// KHÔNG đổi thứ tự/routing/sync, KHÔNG hứa quota hay tương thích chưa kiểm.
//
// Mọi trường văn bản là tiếng Việt canonical, được dịch qua `context.uiText`
// tại điểm hiển thị (quy tắc vàng #5: chrome UI không tiếng Việt khi locale ≠ vi).

/// Bốn nhóm của sổ hướng dẫn (đúng thứ tự THƯ 60).
enum AiApiGuideGroupKind { cloud, gateway, local, devTools }

/// Một nguồn trong sổ hướng dẫn.
class AiApiGuideEntry {
  const AiApiGuideEntry({
    required this.name,
    required this.summary,
    required this.url,
    this.docUrl,
    this.presetId,
    this.steps,
    this.hasFormBaseUrlHint = false,
  });

  /// Tên hãng / dịch vụ (proper noun, không dịch).
  final String name;

  /// Giới thiệu ngắn + loại (free/trial/paid/tự host) + điều kiện, hạn mức,
  /// khu vực và quyền riêng tư đã đối chiếu với tài liệu chính thức.
  final String summary;

  /// Link chính thức để lấy key hoặc xem bảng giá/tài liệu.
  final String url;

  /// Link chính thức bổ sung (điều khoản / hạn mức / changelog).
  final String? docUrl;

  /// Khi khác null: nguồn này trùng với một trong 3 preset hiện có, cho phép
  /// dùng lại nút "Mở trang lấy API key" + "Dùng nhà cung cấp này" của luồng cũ.
  final String? presetId;

  /// Các bước tự lấy key đã kiểm chứng (để trống ⇒ chỉ dẫn tới tài liệu).
  final String? steps;

  /// Form hiện đã có gợi ý base URL cho nhà cung cấp này (không đồng nghĩa
  /// đã xác minh đầy đủ endpoint/auth/capability).
  final bool hasFormBaseUrlHint;
}

/// Một nhóm trong sổ hướng dẫn.
class AiApiGuideGroup {
  const AiApiGuideGroup({
    required this.kind,
    required this.title,
    required this.entries,
  });

  final AiApiGuideGroupKind kind;
  final String title;
  final List<AiApiGuideEntry> entries;
}

/// Ba bước chung đã có sẵn bản dịch cho 3 preset trong luồng BYOK hiện tại.
const String kAiApiGuidePresetSteps =
    '1. Đăng nhập vào trang của nhà cung cấp\n'
    '2. Bấm Create API Key (miễn phí)\n'
    '3. Dán key vào ô bên dưới rồi bấm Kiểm tra kết nối';

/// Tiêu đề mục "Hướng dẫn lấy API" (mặc định thu gọn).
const String kAiApiGuideTitle = 'Hướng dẫn lấy API';

/// Mô tả ngắn dưới tiêu đề mục.
const String kAiApiGuideSubtitle =
    'Sổ thu gọn: nguồn chính thức, free/trial có điều kiện, hạn mức & quyền riêng tư. Mở từng nhóm để đọc.';

/// Nhãn nút mở link chính thức cho nguồn không phải preset.
const String kAiApiGuideOpenLink = 'Mở trang chính thức';

/// Nhãn cho nguồn chỉ tham khảo, chưa xác minh tích hợp trong app.
const String kAiApiGuideReferenceOnly =
    'Tham khảo — chưa xác minh tích hợp trong app';

/// Cảnh báo chung về hạn mức/billing.
const String kAiApiGuideBillingCaveat =
    'Miễn phí/dùng thử phụ thuộc model, hạn mức và khu vực; có thể thay đổi '
    'hoặc thu phí. Hãy đọc bảng giá và điều khoản của từng hãng trước khi nhập key.';

/// Cảnh báo chung về dữ liệu khi đổi provider.
const String kAiApiGuidePrivacyCaveat =
    'Đổi provider có thể gửi nội dung sang bên khác và phát sinh phí; không cam kết quyền riêng tư tuyệt đối.';

/// Phạm vi tự động chuyển provider thực tế trong code hiện tại.
const String kAiApiGuideFailoverCaveat =
    'Chat tự động chuyển tối đa 3 provider đã bật phù hợp, theo thứ tự ưu tiên, '
    'chỉ trong lượt khi chưa có nội dung trả về; vision không fallback mặc định. '
    'Lỗi thường nghỉ 60 giây, 429 nghỉ 5 phút trong tracker RAM (tối đa 30 phút) '
    '— không chứng minh quota hãng hồi phục; chat hiện không truyền Retry-After.';

/// Bốn nhóm nguồn, sắp theo bằng chứng chính thức đã đối chiếu ngày 2027-01-02.
/// Không đưa Agnes/OpenCode vào vì chưa có tài liệu chính thức đủ kiểm chứng.
const List<AiApiGuideGroup> aiApiGuideGroups = [
  AiApiGuideGroup(
    kind: AiApiGuideGroupKind.cloud,
    title: '1. Đám mây có gói miễn phí / hạn mức',
    entries: [
      AiApiGuideEntry(
        name: 'Google AI Studio (Gemini)',
        summary: 'Miễn phí có hạn / trả phí · đã có preset. Dịch vụ không trả phí '
            '(AI Studio, quota unpaid) có thể dùng prompt và phản hồi để cải tiến '
            'sản phẩm, có người duyệt; không gửi dữ liệu nhạy cảm. API client tại '
            'EEA/UK/Thụy Sĩ cần gói trả phí; hạn mức theo model.',
        url: 'https://aistudio.google.com/app/apikey',
        docUrl: 'https://ai.google.dev/gemini-api/terms',
        presetId: 'gemini',
        steps: kAiApiGuidePresetSteps,
      ),
      AiApiGuideEntry(
        name: 'Groq',
        summary: 'Miễn phí có hạn / trả phí · đã có preset. Giới hạn theo tổ chức '
            '(RPM/RPD/TPM/TPD…), mức chính xác xem trong trang Limits của tài '
            'khoản; model và điều kiện gói có thể thay đổi.',
        url: 'https://console.groq.com/keys',
        docUrl: 'https://console.groq.com/docs/rate-limits',
        presetId: 'groq',
        steps: kAiApiGuidePresetSteps,
      ),
      AiApiGuideEntry(
        name: 'Cloudflare Workers AI',
        summary: 'Miễn phí theo Neurons/ngày + trả phí · từ 2026-07-28 một số model '
            '(Kimi K2.6/K2.7 Code, GLM-5.2) chỉ chạy trên gói Workers Paid; hạn '
            'mức miễn phí đặt lại 00:00 UTC. Chưa xác minh tương thích client '
            'OpenAI-compatible của app.',
        url: 'https://developers.cloudflare.com/workers-ai/platform/pricing/',
        docUrl: 'https://developers.cloudflare.com/changelog/post/2026-07-28-models-require-workers-paid/',
      ),
    ],
  ),
  AiApiGuideGroup(
    kind: AiApiGuideGroupKind.gateway,
    title: '2. Cổng trung gian & model miễn phí có điều kiện',
    entries: [
      AiApiGuideEntry(
        name: 'OpenRouter',
        summary: 'Model miễn phí có điều kiện / trả phí · đã có preset. Chưa mua '
            '10 credits: model free 50 req/ngày; từ 10 credits: 1000 req/ngày. '
            'Model/plugin trả phí có thể tính tiền. Mặc định không log prompt/'
            'completion nhưng log metadata cơ bản; cổng chuyển tiếp tới hãng gốc '
            'với chính sách lưu trữ khác nhau.',
        url: 'https://openrouter.ai/keys',
        docUrl: 'https://openrouter.ai/docs/faq',
        presetId: 'openrouter',
        steps: kAiApiGuidePresetSteps,
      ),
      AiApiGuideEntry(
        name: 'Kilo (kilo-auto/free)',
        summary: 'Công cụ lập trình (IDE/CLI), không phải endpoint API của app · '
            'bộ lọc free định tuyến tới model miễn phí sẵn có, phụ thuộc hãng nguồn '
            'và thay đổi theo thời gian. Không suy ra base URL hay key dùng được '
            'trong In4Up.',
        url: 'https://docs.kilo.ai/docs/getting-started/using-kilo-for-free',
      ),
    ],
  ),
  AiApiGuideGroup(
    kind: AiApiGuideGroupKind.local,
    title: '3. Chạy cục bộ / tự host',
    entries: [
      AiApiGuideEntry(
        name: 'Ollama',
        summary: 'Chạy cục bộ · server VÀ model đều ở máy thì prompt không rời '
            'máy; server local vẫn có thể gọi model cloud nếu không tắt '
            '(disable_ollama_cloud / OLLAMA_NO_CLOUD=1). Tải model cần mạng. Form '
            'chỉ gợi ý base URL LAN; app không tự bật chế độ local-only.',
        url: 'https://docs.ollama.com/faq',
        docUrl: 'https://ollama.com/download',
        hasFormBaseUrlHint: true,
      ),
      AiApiGuideEntry(
        name: 'NVIDIA NIM',
        summary: 'API catalog cho thử nghiệm/POC, không đồng nghĩa quyền production '
            '· tự host NIM qua NVIDIA AI Enterprise cho phép kiểm soát dữ liệu/IP '
            'hơn. Không hứa miễn phí vĩnh viễn; chưa xác minh tích hợp app.',
        url: 'https://docs.api.nvidia.com/nim/docs/product',
      ),
    ],
  ),
  AiApiGuideGroup(
    kind: AiApiGuideGroupKind.devTools,
    title: '4. Công cụ dev & bản dùng thử / điều kiện đặc biệt',
    entries: [
      AiApiGuideEntry(
        name: 'Cerebras',
        summary: 'Dùng thử hữu hạn / trả phí · có thể áp dụng điều kiện phương '
            'thức thanh toán; giới hạn theo tổ chức gồm hai nhóm token '
            '(uncached/total) và RPM/RPD/TPM, lấy mức chạm trước. Không trình '
            'bày như miễn phí không thẻ bền vững; chưa xác minh tích hợp app.',
        url: 'https://inference-docs.cerebras.ai/support/rate-limits',
        docUrl: 'https://inference-docs.cerebras.ai/support/change-log',
      ),
      AiApiGuideEntry(
        name: 'API.airforce',
        summary: 'Tài liệu nêu endpoint OpenAI-compatible /v1 và gói Free (1 RPM / '
            '1.000 RPD), nhưng dịch vụ, quyền riêng tư, độ tin cậy và tương thích '
            'thực tế chưa được xác minh độc lập; không mặc định tin hoặc bật.',
        url: 'https://api.airforce/docs/quickstart/',
        docUrl: 'https://api.airforce/terms/',
      ),
    ],
  ),
];
