import 'dart:async';

import 'package:in4up/core/language/localized_material.dart';

import '../services/cabin_shadowing_controller.dart';

/// A single fixed source line per scratch take. Leaving this route destroys the
/// take; there is no implicit save, assessment, waveform or pronunciation score.
class CabinShadowingScreen extends StatefulWidget {
  const CabinShadowingScreen({super.key, required this.controller,
      required this.sourceText, this.audioPath, this.start, this.end});
  final CabinShadowingController controller;
  final String sourceText;
  final String? audioPath;
  final Duration? start;
  final Duration? end;

  @override
  State<CabinShadowingScreen> createState() => _CabinShadowingScreenState();
}

class _CabinShadowingScreenState extends State<CabinShadowingScreen>
    with WidgetsBindingObserver {
  bool _leaving = false;
  bool _canPop = false;
  CabinShadowingController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) unawaited(_controller.stop());
  }

  Future<void> _leave() async {
    if (_leaving) return;
    _leaving = true;
    await _controller.close();
    if (!mounted) return;
    setState(() => _canPop = true);
    // Let PopScope publish canPop before issuing the programmatic pop.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_controller.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _canPop,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) unawaited(_leave());
    },
    child: Scaffold(
      appBar: AppBar(title: Text(context.uiText('Luyện nói và nghe lại'))),
      body: SafeArea(child: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          final state = _controller.state;
          final recording = state == CabinShadowingState.recording;
          final busy = state == CabinShadowingState.preparing ||
              state == CabinShadowingState.stopping || state == CabinShadowingState.closed;
          return ListView(padding: const EdgeInsets.all(16), children: [
            SelectableText(widget.sourceText,
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            Text(context.uiText('Ghi tối đa 30 giây. Bản thu tạm sẽ bị xóa khi đóng; không chấm điểm.')),
            const SizedBox(height: 16),
            if (recording) const LinearProgressIndicator(),
            if (busy) const Center(child: CircularProgressIndicator()),
            if (_controller.failure != null) ...[
              Text(context.uiText(_controller.failure == CabinShadowingFailure.permission
                  ? 'Cần quyền micro để ghi âm. Hãy kiểm tra quyền và thử lại.'
                  : 'Không thể hoàn tất. Hãy dừng phiên Cabin, kiểm tra micro và thử lại.')),
              const SizedBox(height: 12),
            ],
            if (widget.audioPath != null && widget.start != null && widget.end != null) ...[
              Text(context.uiText('Ranh giới đoạn mẫu chỉ là ước lượng.')),
              OutlinedButton.icon(
                onPressed: busy || recording ? null : () => _controller.playSample(
                    widget.audioPath!, start: widget.start!, end: widget.end!),
                icon: const Icon(Icons.play_arrow),
                label: Text(context.uiText('Nghe lại')),
              ),
            ],
            FilledButton.icon(
              onPressed: busy || !_controller.canRecord ? null : recording
                  ? () => _controller.stop() : () => _controller.startRecording(),
              icon: Icon(recording ? Icons.stop : Icons.mic),
              label: Text(context.uiText(recording ? 'Dừng' : 'Ghi âm')),
            ),
            OutlinedButton.icon(
              onPressed: busy || recording || !_controller.hasTake
                  ? null : () => _controller.playTake(),
              icon: const Icon(Icons.hearing),
              label: Text(context.uiText('Nghe bản thu của tôi')),
            ),
            if (state == CabinShadowingState.playingSample ||
                state == CabinShadowingState.playingTake)
              TextButton.icon(
                onPressed: () => _controller.stop(),
                icon: const Icon(Icons.stop),
                label: Text(context.uiText('Dừng nghe')),
              ),
          ]);
        },
      )),
    ),
  );
}
