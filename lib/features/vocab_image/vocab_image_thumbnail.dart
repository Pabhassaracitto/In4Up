import 'dart:io';
import 'package:in4up/services/image_cache_policy.dart';

import 'package:flutter/material.dart';

import 'vocab_image_service.dart';
import 'vocab_media_type.dart';
import 'vocabulary_media_widget.dart';

/// Widget hiển thị thumbnail hình ảnh từ vựng (compact, dùng trong list)
class VocabImageThumbnail extends StatefulWidget {
  final String? imageUrl;
  final double size;
  final BorderRadius? borderRadius;
  final VoidCallback? onTap;

  const VocabImageThumbnail({
    super.key,
    required this.imageUrl,
    this.size = 48,
    this.borderRadius,
    this.onTap,
  });

  @override
  State<VocabImageThumbnail> createState() => _VocabImageThumbnailState();
}

class _VocabImageThumbnailState extends State<VocabImageThumbnail> {
  String? _resolvedPath;

  /// VOCAB-SAVE-AUDIT-001 (THƯ-29): đã resolve xong hay chưa — tách bạch
  /// "đang tải" khỏi "không có file". Trước đây hai trạng thái cùng là
  /// `_resolvedPath == null` nên ảnh mất file (đường dẫn cũ của máy khác,
  /// file đã bị xoá) hiện spinner quay MÃI trong danh sách, người dùng
  /// không phân biệt được đang tải hay ảnh hỏng. Nay resolve xong mà
  /// không có file ⇒ icon ảnh hỏng, giống VocabularyMediaWidget.
  bool _resolveDone = false;

  /// VOCAB-SAVE-AUDIT-001 + phản hồi HUB 251e (PR #380): số thứ tự của lượt
  /// resolve mới nhất. `imageUrl` đổi nhanh (cuộn danh sách, ô ảnh được tái
  /// dùng cho từ khác) làm lượt cũ hoàn tất SAU lượt mới — không có guard
  /// này kết quả cũ ghi đè và hiện ảnh của từ trước. Mỗi lượt chỉ được
  /// setState khi vẫn là lượt mới nhất.
  int _resolveSeq = 0;

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didUpdateWidget(VocabImageThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl) {
      _resolvedPath = null;
      _resolveDone = false;
      _resolve();
    }
  }

  Future<void> _resolve() async {
    final seq = ++_resolveSeq;
    final raw = (widget.imageUrl ?? '').trim();
    if (raw.isEmpty || isNetworkMediaUrl(raw)) {
      // Rỗng: build() đã shrink. URL mạng: build() tự render Image.network.
      if (mounted && seq == _resolveSeq) setState(() => _resolveDone = true);
      return;
    }
    String? path;
    try {
      path = await VocabImageService.instance.resolvePath(raw);
    } catch (_) {
      // path_provider lỗi ⇒ coi như không resolve được, hiện icon hỏng
      // thay vì ném lỗi async và quay spinner vô hạn.
      path = null;
    }
    // Lượt cũ hoàn tất muộn (imageUrl đã đổi sang lượt mới) ⇒ bỏ kết quả,
    // không cho ghi đè ảnh của từ hiện tại.
    if (!mounted || seq != _resolveSeq) return;
    setState(() {
      _resolvedPath = path;
      _resolveDone = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.imageUrl == null || widget.imageUrl!.isEmpty) {
      return const SizedBox.shrink();
    }

    final radius = widget.borderRadius ?? BorderRadius.circular(8);

    // LOTTIE-IMPORT-002 (audit mục 2): thumbnail cũ chỉ biết `Image.file`
    // nên một animation Lottie đã lưu thành công vẫn hiện icon "ảnh hỏng"
    // trong danh sách từ — người dùng tưởng import thất bại. Lottie giao
    // cho VocabularyMediaWidget (animate: false = đứng frame đầu, 0 ticker
    // trong ListView theo blueprint hiệu năng).
    if (isLottieMediaUrl(widget.imageUrl)) {
      final media = VocabularyMediaWidget(
        imageUrl: widget.imageUrl,
        width: widget.size,
        height: widget.size,
        fit: BoxFit.cover,
        animate: false,
        repeat: false,
        borderRadius: radius,
      );
      return widget.onTap == null
          ? media
          : GestureDetector(onTap: widget.onTap, child: media);
    }

    final image = Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        borderRadius: radius,
        color: Theme.of(context)
            .colorScheme
            .surfaceContainerHighest
            .withValues(alpha: 0.3),
      ),
      clipBehavior: Clip.antiAlias,
      child: _resolvedPath != null
          ? Image.file(
              File(_resolvedPath!),
              // PERF-001-A: thumbnail list từ (size ~56–96 px).
              cacheWidth: ImageCachePolicy.thumbCacheWidth,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Icon(
                Icons.broken_image,
                size: widget.size * 0.4,
                color: Colors.grey,
              ),
            )
          : isNetworkMediaUrl(widget.imageUrl)
              ? Image.network(
                  widget.imageUrl!.trim(),
                  // PERF-001-A: ảnh mạng cho ô `widget.size` px ⇒ decode đúng
                  // cỡ hiển thị (×dpr), không giải nén ảnh gốc 1280 px.
                  cacheWidth: (widget.size *
                          MediaQuery.devicePixelRatioOf(context))
                      .round(),
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Icon(
                    Icons.broken_image,
                    size: widget.size * 0.4,
                    color: Colors.grey,
                  ),
                )
              : _resolveDone
                  ? Icon(
                      Icons.broken_image,
                      size: widget.size * 0.4,
                      color: Colors.grey,
                    )
                  : Center(
                      child: SizedBox(
                        width: widget.size * 0.3,
                        height: widget.size * 0.3,
                        child: const CircularProgressIndicator(strokeWidth: 1.5),
                      ),
                    ),
    );

    if (widget.onTap != null) {
      return GestureDetector(onTap: widget.onTap, child: image);
    }
    return image;
  }
}
