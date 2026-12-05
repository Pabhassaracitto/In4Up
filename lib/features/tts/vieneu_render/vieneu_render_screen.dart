// lib/features/tts/vieneu_render/vieneu_render_screen.dart
//
// PSRC-VIENEU-RENDER · ADR-0083 — màn "Tạo bản đọc": tạo trước cả văn bản bằng
// VieNeu-TTS thành file nghe + phụ đề theo câu, tự thêm vào tab Nghe, chia sẻ
// hoặc lưu ra thư mục xuất.
//
// Mở từ: thanh công cụ tab Đọc (văn bản đang mở) và thẻ VieNeu trong Cài đặt
// giọng đọc.

import 'dart:io';

import 'package:flutter/material.dart' as material;
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up_stt/utils/src/ffmpeg_runner.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../../../core/files/export_destination_service.dart';
import '../tts_text_chunker.dart';
import '../vieneu_speed_stats.dart';
import 'vieneu_render_keep_alive.dart';
import 'vieneu_render_service.dart';
import 'vieneu_render_timeline.dart';

/// Mở màn "Tạo bản đọc" cho [text]. [title] gợi ý tên file.
Future<void> openVieneuRenderScreen(
  BuildContext context, {
  required String text,
  String? title,
}) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => VieneuRenderScreen(text: text, initialTitle: title),
    ),
  );
}

String _formatDuration(Duration d) {
  final h = d.inHours;
  final m = (d.inMinutes % 60).toString().padLeft(2, '0');
  final s = (d.inSeconds % 60).toString().padLeft(2, '0');
  return h > 0 ? '$h:$m:$s' : '$m:$s';
}

class VieneuRenderScreen extends StatefulWidget {
  const VieneuRenderScreen({super.key, required this.text, this.initialTitle});

  final String text;
  final String? initialTitle;

  @override
  State<VieneuRenderScreen> createState() => _VieneuRenderScreenState();
}

class _VieneuRenderScreenState extends State<VieneuRenderScreen> {
  late final TextEditingController _title;
  late final List<String> _chunks;
  final VieneuRenderKeepAlive _keepAlive = VieneuRenderKeepAlive();
  VieneuRenderFormat _format = VieneuRenderFormat.mp3;
  FfmpegCancelToken? _cancel;
  VieneuRenderProgress? _progress;
  VieneuRenderOutput? _output;
  String? _error;
  String? _errorDetail;
  String? _notice;
  bool _addedToListen = false;

  bool get _running => _cancel != null;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialTitle?.trim();
    _title = TextEditingController(
      text: (initial != null && initial.isNotEmpty)
          ? initial
          : suggestRenderTitle(widget.text),
    );
    _chunks = chunkTextForTts(widget.text.trim(), kVieneuTtsChunkChars);
  }

  @override
  void dispose() {
    // Rời màn khi đang chạy ⇒ huỷ (các đoạn đã tạo được giữ để làm tiếp).
    _cancel?.cancel();
    _keepAlive.stop();
    _title.dispose();
    super.dispose();
  }

  String _progressText(BuildContext context, VieneuRenderProgress progress) {
    switch (progress.phase) {
      case VieneuRenderPhase.preparing:
        return context.uiText('Đang khởi động VieNeu-TTS…');
      case VieneuRenderPhase.synthesizing:
        final base = context
            .uiText('Đang tạo đoạn {value0}/{value1}')
            .replaceAll('{value0}', '${progress.done}')
            .replaceAll('{value1}', '${progress.total}');
        final remaining = progress.remaining;
        if (remaining == null) return base;
        return '$base · ${context.uiText('còn khoảng {value0}').replaceAll('{value0}', _formatDuration(remaining))}';
      case VieneuRenderPhase.assembling:
        return context.uiText('Đang ghép các đoạn…');
      case VieneuRenderPhase.encoding:
        return context.uiText('Đang nén file nghe…');
      case VieneuRenderPhase.done:
        return context.uiText('Đã tạo xong bản đọc');
    }
  }

  Future<void> _start() async {
    if (_running) return;
    final token = FfmpegCancelToken();
    setState(() {
      _cancel = token;
      _output = null;
      _error = null;
      _errorDetail = null;
      _notice = null;
      _addedToListen = false;
      _progress = null;
    });
    final title = _title.text.trim().isEmpty
        ? suggestRenderTitle(widget.text)
        : _title.text.trim();
    await _keepAlive.start(
      title: context.uiText('Tạo bản đọc'),
      text: title,
      cancelLabel: context.uiText('Huỷ'),
      onCancel: () => token.cancel(),
    );
    try {
      final output = await VieneuRenderService.instance.render(
        text: widget.text,
        title: title,
        format: _format,
        cancel: token,
        onProgress: (progress) {
          if (!mounted) return;
          setState(() => _progress = progress);
          _keepAlive.update(
            text: _progressText(context, progress),
            done: progress.done,
            total: progress.total,
          );
        },
      );
      var added = false;
      try {
        await VieneuRenderService.instance.addToListenLibrary(output);
        added = true;
      } catch (e) {
        debugPrint('⚠️ VieNeu render → Nghe: $e');
      }
      if (!mounted) return;
      setState(() {
        _output = output;
        _addedToListen = added;
      });
    } on VieneuRenderException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _errorDetail = e.detail;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Không tạo được bản đọc.';
        _errorDetail = e.toString();
      });
    } finally {
      await _keepAlive.stop();
      if (mounted) setState(() => _cancel = null);
    }
  }

  Future<void> _share(VieneuRenderOutput output) async {
    final files = <XFile>[];
    for (final path in [output.audioPath, output.srtPath]) {
      if (await File(path).exists()) files.add(XFile(path));
    }
    if (files.isEmpty) return;
    await SharePlus.instance.share(ShareParams(files: files, subject: output.title));
  }

  Future<void> _saveToExportFolder(VieneuRenderOutput output) async {
    try {
      final service = ExportDestinationService.instance;
      final saved = await service.exportLocalFile(
        sourceFile: File(output.audioPath),
        desiredFileName: p.basename(output.audioPath),
      );
      final srt = File(output.srtPath);
      if (await srt.exists()) {
        await service.exportLocalFile(
          sourceFile: srt,
          desiredFileName: p.basename(output.srtPath),
        );
      }
      if (!mounted) return;
      setState(() => _notice = context
          .uiText('Đã lưu vào {value0}')
          .replaceAll('{value0}', saved.displayPath));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Không lưu được ra thư mục xuất.';
        _errorDetail = e.toString();
      });
    }
  }

  Widget _section({required Widget child}) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    final estimate = VieneuSpeedStats.instance.estimateSynthesis(widget.text.trim().length);
    final progress = _progress;
    final output = _output;
    return Scaffold(
      backgroundColor: AppColors.bgBase,
      appBar: AppBar(
        backgroundColor: AppColors.surfaceElevated,
        title: Text(context.uiText('Tạo bản đọc')),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _section(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context
                        .uiText('{value0} ký tự · {value1} đoạn')
                        .replaceAll('{value0}', '${widget.text.trim().length}')
                        .replaceAll('{value1}', '${_chunks.length}'),
                    style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    estimate == null
                        ? context.uiText('Thời gian tạo: chưa ước lượng được — đọc thử vài câu bằng VieNeu để đo tốc độ máy.')
                        : context
                            .uiText('Thời gian tạo ước tính: khoảng {value0}')
                            .replaceAll('{value0}', _formatDuration(estimate)),
                    style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _title,
                    enabled: !_running,
                    style: const TextStyle(color: AppColors.textPrimary),
                    decoration: InputDecoration(
                      labelText: context.uiText('Tên bản đọc'),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<VieneuRenderFormat>(
                    segments: const [
                      ButtonSegment(value: VieneuRenderFormat.mp3, label: Text('MP3')),
                      ButtonSegment(value: VieneuRenderFormat.m4a, label: Text('M4A')),
                    ],
                    selected: <VieneuRenderFormat>{_format},
                    onSelectionChanged: _running
                        ? null
                        : (value) => setState(() => _format = value.first),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    context.uiText('MP3 mở được ở mọi nơi; M4A nhỏ hơn với cùng chất lượng. Kèm phụ đề theo câu (.srt, .lrc).'),
                    style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (_running || progress != null) ...[
              _section(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LinearProgressIndicator(
                      key: const Key('vieneu-render-progress'),
                      value: progress == null ||
                              progress.phase == VieneuRenderPhase.preparing
                          ? null
                          : progress.fraction,
                      color: AppColors.jade,
                      backgroundColor: Colors.white.withValues(alpha: 0.08),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      progress == null
                          ? context.uiText('Đang khởi động VieNeu-TTS…')
                          : _progressText(context, progress),
                      style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                    ),
                    if (progress != null && progress.reusedChunks > 0)
                      Text(
                        context
                            .uiText('Dùng lại {value0} đoạn đã tạo trước đó')
                            .replaceAll('{value0}', '${progress.reusedChunks}'),
                        style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                      ),
                    if (_running) ...[
                      const SizedBox(height: 4),
                      Text(
                        context.uiText('Có thể rời app — tiến độ hiện trên thanh thông báo.'),
                        style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (_error != null) ...[
              _section(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.uiText(_error!),
                      style: const TextStyle(fontSize: 13, color: AppColors.warning),
                    ),
                    if (_errorDetail != null && _errorDetail!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: material.Text(
                          _errorDetail!,
                          style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (output != null) ...[
              _section(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.check_circle_rounded, color: AppColors.jade, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: material.Text(
                            p.basename(output.audioPath),
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      context
                          .uiText('Thời lượng {value0} · {value1} câu có phụ đề')
                          .replaceAll('{value0}', _formatDuration(Duration(milliseconds: output.durationMs)))
                          .replaceAll('{value1}', '${output.chunkCount}'),
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                    if (output.format == 'wav')
                      Text(
                        context.uiText('Máy chưa có bộ nén âm thanh nên giữ định dạng WAV (file lớn hơn).'),
                        style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                      ),
                    const SizedBox(height: 4),
                    Text(
                      _addedToListen
                          ? context.uiText('Đã thêm vào danh sách gần đây của tab Nghe.')
                          : context.uiText('Chưa thêm được vào tab Nghe — file vẫn được lưu.'),
                      style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(minimumSize: const Size(44, 44)),
                          onPressed: () => _share(output),
                          icon: const Icon(Icons.ios_share_rounded, size: 18),
                          label: Text(context.uiText('Chia sẻ')),
                        ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(minimumSize: const Size(44, 44)),
                          onPressed: () => _saveToExportFolder(output),
                          icon: const Icon(Icons.download_rounded, size: 18),
                          label: Text(context.uiText('Lưu ra thư mục xuất')),
                        ),
                      ],
                    ),
                    if (_notice != null) ...[
                      const SizedBox(height: 6),
                      material.Text(
                        _notice!,
                        style: const TextStyle(fontSize: 12, color: AppColors.jade),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            SizedBox(
              width: double.infinity,
              height: 48,
              child: _running
                  ? OutlinedButton.icon(
                      key: const Key('vieneu-render-cancel'),
                      style: OutlinedButton.styleFrom(foregroundColor: AppColors.warning),
                      onPressed: () => _cancel?.cancel(),
                      icon: const Icon(Icons.stop_rounded),
                      label: Text(context.uiText('Huỷ')),
                    )
                  : FilledButton.icon(
                      key: const Key('vieneu-render-start'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.jade,
                        foregroundColor: AppColors.bgBase,
                      ),
                      onPressed: _chunks.isEmpty ? null : _start,
                      icon: const Icon(Icons.graphic_eq_rounded),
                      label: Text(
                        output == null && _error == null
                            ? context.uiText('Bắt đầu tạo')
                            : context.uiText('Tạo lại'),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
