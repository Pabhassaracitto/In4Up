// lib/features/slides/slides_viewer_screen.dart
//
// PLAN-065 Phase 2 lát S3 — màn hình slide tối thiểu *bên cạnh* PDF reader
// (PDF viewer/pdfrx không đổi một dòng): mỗi slide hiện bằng bitmap engine
// (RGBA qua shim Document Engine) + lớp chữ thuần của slide, điều hướng
// trước/sau, trình chiếu toàn màn hình và đọc-aloud slide hiện tại bằng
// đúng cơ chế cue của reader (`PdfTtsMachine` làm trọng tài phiên +
// `TtsService.speakLines`, giọng đọc theo pref `TtsReader.pdf`).
//
// Engine chưa cài (gate Tier 2 đóng) ⇒ màn hình hiện lối mở quản lý gói
// engine như sheet công cụ PDF — sheet tải "đúng lúc cần" là việc của lát
// S5 cắm lên cùng điểm này, lát này không tự chế nút tải.

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Text;
import 'package:in4up_docs/in4up_docs.dart';
import 'package:path/path.dart' as p;

import '../../core/language/localized_material.dart';
import '../../core/theme/app_colors.dart';
import '../../knowledge/models/evidence.dart';
import '../../screens/settings/engine_pack_screen.dart';
import '../pdf_reader/services/pdf_tts_machine.dart';
import '../tts/reader_voice_preference.dart';
import '../tts/tts_service.dart';
import 'services/slides_adapter.dart';

/// Lái giọng đọc của màn slide — tách interface để widget test giả lập
/// được mà không chạm TtsService thật (plugin/khoá giống).
abstract interface class SlidesSpeechDriver {
  Future<void> speakLines(
    List<String> lines, {
    void Function(int index)? onLineChanged,
  });

  Future<void> pause();

  Future<void> resume();

  Future<void> stop();
}

/// Driver thật: đúng đường `speakLines` của PDF reader, pref giọng theo
/// `TtsReader.pdf` (slide là tài liệu đọc như PDF — không thêm reader mới).
class _TtsServiceSlidesSpeechDriver implements SlidesSpeechDriver {
  final TtsService _tts = TtsService();

  @override
  Future<void> speakLines(
    List<String> lines, {
    void Function(int index)? onLineChanged,
  }) =>
      _tts.speakLines(
        lines,
        reader: TtsReader.pdf,
        language: 'auto',
        pauseBetween: const Duration(milliseconds: 140),
        onLineChanged: onLineChanged,
      );

  @override
  Future<void> pause() => _tts.pause();

  @override
  Future<void> resume() => _tts.resume();

  @override
  Future<void> stop() => _tts.stop();
}

/// Màn hình xem bản trình chiếu `.pptx` (PLAN-065 S3).
///
/// [pptxPath] phải là đường dẫn TUYỆT ĐỐI (điểm mở viewer dùng chung —
/// `IncomingFileRouter` — đã chép file vào thư mục bền vững của app trước
/// khi tới đây; adapter cũng chặn path tương đối ở cổng vào).
class SlidesViewerScreen extends StatefulWidget {
  const SlidesViewerScreen({
    super.key,
    required this.pptxPath,
    this.adapter,
    this.speechDriver,
    this.onLocatorChanged,
  });

  final String pptxPath;

  /// Cổng mở engine; null ⇒ adapter thật qua gate Tier 2.
  final SlidesAdapter? adapter;

  /// Lái giọng đọc; null ⇒ `TtsService` thật.
  final SlidesSpeechDriver? speechDriver;

  /// Bắn mỗi khi slide hiện tại đổi — locator `kind=slides` để tầng trên
  /// neo Evidence đúng slide (mở lại đúng vị trí nguồn).
  final ValueChanged<EvidenceLocator>? onLocatorChanged;

  @override
  State<SlidesViewerScreen> createState() => _SlidesViewerScreenState();
}

class _SlidesViewerScreenState extends State<SlidesViewerScreen> {
  late final SlidesAdapter _adapter = widget.adapter ?? SlidesAdapter();
  late final SlidesSpeechDriver _speech =
      widget.speechDriver ?? _TtsServiceSlidesSpeechDriver();

  /// Trọng tài phiên đọc — dùng lại máy trạng thái của PDF reader (thuần
  /// Dart): phiên cũ không được đạp lên phiên mới, double-tap bị chặn.
  final PdfTtsMachine _ttsMachine = PdfTtsMachine();

  SlidesHandle? _handle;
  bool _loading = true;
  bool _engineAbsent = false;
  String? _errorKey;
  int _slideIndex = 0;
  ui.Image? _image;
  String _slideText = '';
  bool _showText = true;
  bool _presenting = false;

  int get _slideCount => _handle?.slideCount ?? 0;
  bool get _isFirst => _slideIndex <= 0;
  bool get _isLast => _slideCount == 0 || _slideIndex >= _slideCount - 1;

  @override
  void initState() {
    super.initState();
    unawaited(_open());
  }

  @override
  void dispose() {
    _ttsMachine.markStopped();
    unawaited(_speech.stop());
    _image?.dispose();
    _handle?.close();
    super.dispose();
  }

  Future<void> _open() async {
    // Đường tuyệt đối cho engine (INV 2) — điểm mở đã bền hoá file, đây là
    // chốt chặn cuối nếu ai đó push màn hình với path lạ.
    final absolutePath = p.isAbsolute(widget.pptxPath)
        ? widget.pptxPath
        : p.absolute(widget.pptxPath);
    try {
      final handle = await _adapter.open(absolutePath);
      if (!mounted) {
        handle?.close();
        return;
      }
      if (handle == null) {
        setState(() {
          _loading = false;
          _engineAbsent = true;
        });
        return;
      }
      setState(() {
        _handle = handle;
        _loading = false;
        _slideIndex = 0;
      });
      widget.onLocatorChanged?.call(handle.locatorFor(0));
      unawaited(_loadSlide(0));
    } on DocEngineException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorKey = e.messageKey;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorKey = 'Không đọc được tài liệu bằng Document Engine.';
      });
    }
  }

  /// Nạp bitmap + chữ của slide [index] (gọi NGOÀI setState — INV: không
  /// gọi hàm async bên trong callback setState).
  Future<void> _loadSlide(int index) async {
    if (!mounted) return;
    final handle = _handle;
    if (handle == null) return;
    final page = handle.info.pages[index];
    final width = MediaQuery.sizeOf(context).width;
    final scale = (width / page.width).clamp(0.25, 3.0);
    final RenderedDocPage rendered;
    final String text;
    try {
      rendered = handle.renderSlide(index, scale: scale);
      text = handle.slideText(index);
    } on Object {
      if (!mounted || index != _slideIndex) return;
      setState(() {
        _errorKey = 'Không đọc được tài liệu bằng Document Engine.';
      });
      return;
    }
    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      rendered.rgba,
      rendered.width,
      rendered.height,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    final image = await completer.future;
    if (!mounted || index != _slideIndex || !identical(_handle, handle)) {
      image.dispose();
      return;
    }
    final previous = _image;
    setState(() {
      _image = image;
      _slideText = text;
      _errorKey = null;
    });
    previous?.dispose();
  }

  void _goToSlide(int index) {
    final count = _slideCount;
    if (count == 0) return;
    final target = index.clamp(0, count - 1);
    if (target == _slideIndex) return;
    // Đổi slide giữa chừng đọc ⇒ dừng phiên đọc của slide cũ (trọng tài
    // phiên của PdfTtsMachine cũng vô hiệu callback đến muộn).
    if (_ttsMachine.isActive) {
      _stopReadingSync();
    }
    setState(() {
      _slideIndex = target;
      _image = null;
      _slideText = '';
    });
    final handle = _handle;
    if (handle != null) {
      widget.onLocatorChanged?.call(handle.locatorFor(target));
    }
    unawaited(_loadSlide(target));
  }

  // ── Đọc-aloud: cue + máy trạng thái dùng lại từ PDF reader ─────────────

  void _stopReadingSync() {
    _ttsMachine.markStopped();
    unawaited(_speech.stop());
  }

  Future<void> _toggleReadAloud() async {
    final handle = _handle;
    if (handle == null) return;
    if (_ttsMachine.isPlaying) {
      if (!_ttsMachine.beginTransition()) return;
      final session = _ttsMachine.session;
      try {
        await _speech.pause();
        _ttsMachine.markPaused(session);
        if (mounted) setState(() {});
      } finally {
        _ttsMachine.endTransition();
      }
      return;
    }
    if (_ttsMachine.isPaused) {
      if (!_ttsMachine.beginTransition()) return;
      final session = _ttsMachine.session;
      try {
        await _speech.resume();
        _ttsMachine.markResumed(session);
        if (mounted) setState(() {});
      } finally {
        _ttsMachine.endTransition();
      }
      return;
    }
    if (!_ttsMachine.beginTransition()) return;
    final session = _ttsMachine.beginSession();
    try {
      final cues = handle.cuesForSlide(_slideIndex);
      if (cues.isEmpty) {
        _ttsMachine.markFinished(session);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                context.uiText('Chưa có chữ để đọc trên slide này.'),
              ),
            ),
          );
        }
        return;
      }
      final lines = [for (final cue in cues) cue.speakText];
      await _speech.speakLines(
        lines,
        onLineChanged: (i) {
          if (!_ttsMachine.isCurrent(session) || !mounted) return;
          _ttsMachine.markPlaying(session);
          setState(() {});
        },
      );
      if (_ttsMachine.isCurrent(session)) {
        _ttsMachine.markFinished(session);
        if (mounted) {
          setState(() {
                });
        }
      }
    } finally {
      _ttsMachine.endTransition();
    }
  }

  Future<void> _stopReadAloud() async {
    _ttsMachine.markStopped();
    await _speech.stop();
    if (mounted) {
      setState(() {
        });
    }
  }

  void _setPresenting(bool value) {
    setState(() {
      _presenting = value;
    });
  }

  String get _title {
    final info = _handle?.info;
    final fromInfo = info?.title?.trim() ?? '';
    if (fromInfo.isNotEmpty) return fromInfo;
    if (info != null && info.name.isNotEmpty) return info.name;
    return p.basename(widget.pptxPath);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_presenting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _presenting) {
          _setPresenting(false);
        }
      },
      child: Scaffold(
        // Nền trình chiếu = token canvas tối của hệ thống (design_lint
        // cấm Colors.black trần — ratchet baseline đã kín chỗ).
        backgroundColor: _presenting ? AppColors.bgBase : null,
        appBar: _presenting
            ? null
            : AppBar(
                title: Text(_title),
                actions: [
                  IconButton(
                    tooltip: context.uiText(
                      _showText ? 'Ẩn chữ trên slide' : 'Hiện chữ trên slide',
                    ),
                    icon: Icon(
                      _showText
                          ? Icons.text_fields
                          : Icons.text_fields_outlined,
                    ),
                    onPressed: _handle == null
                        ? null
                        : () {
                            setState(() {
                              _showText = !_showText;
                            });
                          },
                  ),
                  IconButton(
                    tooltip: context.uiText('Trình chiếu'),
                    icon: const Icon(Icons.fullscreen),
                    onPressed: _handle == null
                        ? null
                        : () => _setPresenting(true),
                  ),
                ],
              ),
        body: _buildBody(context),
        bottomNavigationBar: _handle == null ? null : _buildControls(context),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_engineAbsent) {
      return _messageBody(
        context,
        icon: Icons.handyman_outlined,
        text: context.uiText('Document Engine chưa được cài trên máy này.'),
        action: FilledButton(
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const EnginePackScreen(),
              ),
            );
          },
          child: Text(context.uiText('Mở quản lý gói engine')),
        ),
      );
    }
    if (_errorKey != null) {
      return _messageBody(
        context,
        icon: Icons.error_outline,
        text: context.uiText(_errorKey!),
        action: TextButton(
          onPressed: () => Navigator.of(context).maybePop(),
          child: Text(context.uiText('Đóng')),
        ),
      );
    }
    final image = _image;
    return Column(
      children: [
        Expanded(
          child: GestureDetector(
            onHorizontalDragEnd: (details) {
              final velocity = details.primaryVelocity ?? 0;
              if (velocity < -200) {
                _goToSlide(_slideIndex + 1);
              } else if (velocity > 200) {
                _goToSlide(_slideIndex - 1);
              }
            },
            child: Center(
              child: image == null
                  ? const CircularProgressIndicator()
                  : RawImage(
                      image: image,
                      fit: BoxFit.contain,
                      // Slide chiếm trọn bề ngang khả dụng, đúng tỉ lệ gốc.
                      width: MediaQuery.sizeOf(context).width,
                    ),
            ),
          ),
        ),
        if (_showText && !_presenting)
          Container(
            constraints: const BoxConstraints(maxHeight: 160),
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
            ),
            child: SingleChildScrollView(
              child: SelectableText(
                _slideText,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildControls(BuildContext context) {
    final playing = _ttsMachine.isPlaying;
    final paused = _ttsMachine.isPaused;
    final active = _ttsMachine.isActive;
    final foreground = _presenting ? Colors.white : null;
    return SafeArea(
      child: Container(
        color: _presenting ? AppColors.bgBase : null,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          children: [
            IconButton(
              tooltip: context.uiText('Slide trước'),
              icon: const Icon(Icons.chevron_left),
              color: foreground,
              onPressed: _isFirst ? null : () => _goToSlide(_slideIndex - 1),
            ),
            IconButton(
              tooltip: context.uiText(
                playing
                    ? 'Tạm dừng đọc'
                    : paused
                        ? 'Tiếp tục đọc'
                        : 'Đọc slide hiện tại',
              ),
              icon: Icon(playing ? Icons.pause : Icons.play_arrow),
              color: foreground,
              onPressed: _toggleReadAloud,
            ),
            if (active)
              IconButton(
                tooltip: context.uiText('Dừng đọc'),
                icon: const Icon(Icons.stop),
                color: foreground,
                onPressed: () => unawaited(_stopReadAloud()),
              ),
            Expanded(
              child: Text(
                context.uiText('Slide ${_slideIndex + 1} / $_slideCount'),
                textAlign: TextAlign.center,
                style: TextStyle(color: foreground),
              ),
            ),
            if (_presenting)
              IconButton(
                tooltip: context.uiText('Thoát trình chiếu'),
                icon: const Icon(Icons.fullscreen_exit),
                color: foreground,
                onPressed: () => _setPresenting(false),
              ),
            IconButton(
              tooltip: context.uiText('Slide sau'),
              icon: const Icon(Icons.chevron_right),
              color: foreground,
              onPressed: _isLast ? null : () => _goToSlide(_slideIndex + 1),
            ),
          ],
        ),
      ),
    );
  }

  Widget _messageBody(
    BuildContext context, {
    required IconData icon,
    required String text,
    required Widget action,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            action,
          ],
        ),
      ),
    );
  }
}
