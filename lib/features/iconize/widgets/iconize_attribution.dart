// lib/features/iconize/widgets/iconize_attribution.dart
//
// ICONIZE-001 — ghi công nguồn dữ liệu/icon ĐỌC ĐƯỢC TRONG APP
// (assets/iconize/ATTRIBUTION.md + blueprint §7.2: dòng attribution
// Twemoji CC-BY 4.0 phải xuất hiện khi tính năng phát hành; nghiệm thu
// HUB #355 mục 3 yêu cầu nối vào UI, không chỉ bundle file markdown).
//
// App hiện CHƯA có màn About riêng — điểm vào v1 là hàng "Nguồn icon &
// giấy phép" trong sheet mật độ (một chạm từ chính tính năng). Widget
// [IconizeAttributionBody] tách riêng, stateless: khi màn About ra đời
// chỉ việc nhúng lại, không sửa nội dung.
//
// Mẫu theo OpenTipitakaCredit (PSRC-256): ghi NGUỒN + giấy phép + liên
// kết chính thức, không tuyên bố đối tác/chứng thực.

import 'package:in4up/core/language/localized_material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Liên kết chính thức đã ghi trong assets/iconize/ATTRIBUTION.md.
const String kTwemojiUrl = 'https://github.com/jdecked/twemoji';
const String kCcBy4Url = 'https://creativecommons.org/licenses/by/4.0/';

class IconizeAttributionSheet {
  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF0D1520),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) => const SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: IconizeAttributionBody(),
        ),
      ),
    );
  }
}

/// Nội dung ghi công thuần hiển thị — nhúng được vào sheet này hoặc màn
/// About tương lai mà không đổi chữ.
class IconizeAttributionBody extends StatelessWidget {
  const IconizeAttributionBody({super.key});

  Future<void> _open(BuildContext context, String url) async {
    final opened = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.uiText('Không mở được liên kết.'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final body = TextStyle(
      color: Colors.grey[400],
      fontSize: 11,
      height: 1.45,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.workspace_premium_outlined,
                size: 18, color: Color(0xFF66BB6A)),
            const SizedBox(width: 8),
            Text(
              context.uiText('Ghi công — Icon hóa'),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          context.uiText(
            'Icon cảm xúc: Twemoji — © 2020 Twitter, Inc và cộng đồng đóng góp, duy trì bởi Jdecked; đồ họa phát hành theo giấy phép CC-BY 4.0.',
          ),
          style: body,
        ),
        const SizedBox(height: 6),
        Text(
          context.uiText(
            'Độ cụ thể từ vựng: Lancaster Sensorimotor Norms — Lynott, Connell, Brysbaert, Brand & Carney (2020), Behavior Research Methods 52, giấy phép CC-BY 4.0; từ loại từ Princeton WordNet 3.0.',
          ),
          style: body,
        ),
        const SizedBox(height: 6),
        Text(
          context.uiText(
            'Map từ sang emoji dẫn xuất lúc build từ Unicode CLDR (Unicode License v3) — dữ liệu CLDR không đóng gói trong app.',
          ),
          style: body,
        ),
        const SizedBox(height: 6),
        Text(
          context.uiText(
            'Ảnh bạn tự gán cho từ vựng là của riêng bạn, chỉ lưu trên máy.',
          ),
          style: body,
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          children: [
            _LinkChip(
              label: context.uiText('Trang Twemoji'),
              onTap: () => _open(context, kTwemojiUrl),
            ),
            _LinkChip(
              label: context.uiText('Giấy phép CC-BY 4.0'),
              onTap: () => _open(context, kCcBy4Url),
            ),
          ],
        ),
      ],
    );
  }
}

class _LinkChip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _LinkChip({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFF66BB6A).withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: const Color(0xFF66BB6A).withValues(alpha: 0.35),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.open_in_new_rounded,
                size: 12, color: Color(0xFF81C784)),
            const SizedBox(width: 5),
            Text(
              label,
              style: const TextStyle(color: Color(0xFF81C784), fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}
