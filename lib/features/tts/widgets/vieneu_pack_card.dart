// lib/features/tts/widgets/vieneu_pack_card.dart
//
// PSRC-VIENEU-PACK · ADR-0091 — thẻ "Gói tiếng Việt VieNeu": kiểm khả năng
// của máy TRƯỚC (nền tảng có engine không, engine có nạp được không) rồi mới
// mời tải ~250 MB. Không bao giờ tự tải — người dùng bấm và xác nhận.

import 'dart:async';

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';

import '../vieneu_pack_installer.dart';

/// Định dạng MB cho thông báo dung lượng.
String vieneuPackSizeLabel([int bytes = kVieneuPackApproxBytes]) =>
    '${(bytes / 1000000).round()} MB';

class VieneuPackCard extends StatefulWidget {
  const VieneuPackCard({super.key, this.onInstalled, this.hideWhenInstalled = true});

  /// Gọi khi cài xong (màn gọi để hỏi lại engine).
  final VoidCallback? onInstalled;

  /// Đã đủ gói ⇒ không hiện gì.
  final bool hideWhenInstalled;

  @override
  State<VieneuPackCard> createState() => _VieneuPackCardState();
}

class _VieneuPackCardState extends State<VieneuPackCard> {
  VieneuPackStatus? _status;
  VieneuPackProgress? _progress;
  String? _error;
  Completer<void>? _cancel;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    try {
      final status = await VieneuPackInstaller.instance.status();
      if (mounted) setState(() => _status = status);
    } catch (_) {}
  }

  Future<void> _confirmAndInstall() async {
    final ok = await showAppGlassDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.uiText('Cài gói tiếng Việt VieNeu?')),
        content: Text(
          ctx
              .uiText('Tải model VieNeu-TTS và từ điển phát âm (khoảng {value0}) từ Hugging Face và GitHub. Nên dùng Wi-Fi; mạng đứt thì lần sau tải tiếp.')
              .replaceAll('{value0}', vieneuPackSizeLabel()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(ctx.uiText('Để sau')),
          ),
          FilledButton(
            key: const Key('vieneu-pack-confirm'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(ctx.uiText('Tải về')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final cancel = Completer<void>();
    setState(() {
      _cancel = cancel;
      _error = null;
      _progress = const VieneuPackProgress(VieneuPackPhase.downloading, 0);
    });
    try {
      final status = await VieneuPackInstaller.instance.install(
        cancel: cancel.future,
        onProgress: (progress) {
          if (mounted) setState(() => _progress = progress);
        },
      );
      if (!mounted) return;
      setState(() {
        _status = status;
        _progress = null;
        _cancel = null;
      });
      if (status.installed) widget.onInstalled?.call();
    } on VieneuPackException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _progress = null;
        _cancel = null;
      });
      unawaited(_refresh());
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    if (status == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final hint = theme.textTheme.bodySmall?.copyWith(fontSize: 12) ??
        const TextStyle(fontSize: 12);
    if (!status.engineShips) {
      return Text(
        context.uiText('VieNeu-TTS chỉ có trên Android (arm64) và Windows (x64). Trên nền tảng này app đọc bằng Piper (ngoại tuyến) hoặc Edge (trực tuyến).'),
        key: const Key('vieneu-pack-unsupported'),
        style: hint.copyWith(color: AppColors.warning),
      );
    }
    if (!status.nativeLibrary) {
      return Text(
        context.uiText('Không nạp được engine VieNeu-TTS đi kèm bản cài — cài lại bản phát hành chính thức. Trong lúc đó, khi VieNeu được ưu tiên, app đọc bằng nguồn phát kế tiếp.'),
        key: const Key('vieneu-pack-native-missing'),
        style: hint.copyWith(color: AppColors.warning),
      );
    }
    if (status.installed && _progress == null) {
      if (widget.hideWhenInstalled) return const SizedBox.shrink();
      return Text(
        context.uiText('Gói tiếng Việt VieNeu đã cài.'),
        key: const Key('vieneu-pack-installed'),
        style: hint,
      );
    }
    final progress = _progress;
    return Card(
      key: const Key('vieneu-pack-card'),
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.uiText('Gói tiếng Việt VieNeu'),
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            Text(
              context
                  .uiText('Engine đã có sẵn trong app; cần tải thêm model và từ điển phát âm (khoảng {value0}) để đọc tiếng Việt bằng VieNeu.')
                  .replaceAll('{value0}', vieneuPackSizeLabel()),
              style: hint,
            ),
            if (_error != null) ...[
              const SizedBox(height: 4),
              Text(context.uiText(_error!), style: hint.copyWith(color: AppColors.warning)),
            ],
            const SizedBox(height: 8),
            if (progress != null) ...[
              LinearProgressIndicator(
                key: const Key('vieneu-pack-progress'),
                value: progress.fraction <= 0 ? null : progress.fraction,
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${(progress.fraction * 100).round()}%${progress.file == null ? '' : ' · ${progress.file}'}',
                      style: hint,
                    ),
                  ),
                  TextButton(
                    key: const Key('vieneu-pack-cancel'),
                    style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
                    onPressed: _cancel == null || _cancel!.isCompleted
                        ? null
                        : () => _cancel!.complete(),
                    child: Text(context.uiText('Huỷ')),
                  ),
                ],
              ),
            ] else
              FilledButton.icon(
                key: const Key('vieneu-pack-install'),
                style: FilledButton.styleFrom(minimumSize: const Size(44, 44)),
                onPressed: VieneuPackInstaller.instance.isBusy ? null : _confirmAndInstall,
                icon: const Icon(Icons.download_rounded, size: 18),
                label: Text(
                  context
                      .uiText('Cài gói tiếng Việt ({value0})')
                      .replaceAll('{value0}', vieneuPackSizeLabel()),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
