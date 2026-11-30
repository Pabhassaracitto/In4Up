// PRON-WORD-001 — nút 🎙 "ghi âm kiểm tra phát âm" gọn kiểu Eudic, dùng chung
// cho pop tra từ (tab Đọc) và thẻ chi tiết từ trong kết quả Shadowing.
//
// Luồng: chạm 🎙 ⇒ ghi (tự dừng sau [WordSpeakCheckController.maxDuration])
// ⇒ chạm ■ để dừng sớm ⇒ STT offline (cùng adapter với Shadowing) ⇒
// `WordSpeakCheck.evaluate` ⇒ tô màu TỪNG KÝ TỰ + âm vị lệch + một mẹo sửa.
//
// `AudioRecorder` CHỈ được tạo khi người dùng bấm — widget test dựng pop tra
// từ (read_line_ipa_test) không có plugin ghi âm, tạo sớm sẽ ném lỗi kênh.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:in4up/core/language/localized_material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../../mascot/lipsync/services/mascot_lip_sync_settings.dart';
import '../../mascot/lipsync/widgets/sara_mic_vad_cue.dart';
import '../services/offline_stt_service.dart';
import '../services/phoneme_analyzer.dart';
import '../services/pronunciation_diff.dart';
import '../services/pronunciation_tips.dart';
import '../services/word_speak_check.dart';
import 'pronunciation_diff_view.dart';
import 'shadowing_analysis_notice.dart';

enum WordSpeakCheckPhase { idle, recording, analyzing, result, error }

class WordSpeakCheckController extends ChangeNotifier {
  WordSpeakCheckController({
    this.maxDuration = const Duration(seconds: 6),
    this.transcriptOnly = false,
    this.language = 'auto',
  });

  final Duration maxDuration;

  /// Do not derive phoneme or numerical scores from recognized words.
  final bool transcriptOnly;
  final String language;
  String? _transcript;
  String? get transcript => _transcript;

  WordSpeakCheckPhase _phase = WordSpeakCheckPhase.idle;
  WordSpeakCheckPhase get phase => _phase;

  WordSpeakCheckResult? _result;
  WordSpeakCheckResult? get result => _result;

  String? _errorCode;
  String? get errorCode => _errorCode;

  String? _target;
  String? _recordingPath;
  bool get hasRecording => _recordingPath != null;

  double _amplitude = 0.0;
  double get amplitude => _amplitude;
  bool get isVoiceDetected => _amplitude >= 0.14;

  AudioRecorder? _recorder;
  StreamSubscription<Amplitude>? _ampSub;
  AudioPlayer? _player;
  Timer? _autoStop;
  int _attempt = 0;
  bool _disposed = false;
  bool _starting = false;

  bool get isRecording => _phase == WordSpeakCheckPhase.recording;
  bool get isBusy =>
      _starting ||
      _phase == WordSpeakCheckPhase.recording ||
      _phase == WordSpeakCheckPhase.analyzing;

  /// Chạm nút 🎙: đang ghi ⇒ dừng & chấm; còn lại ⇒ bắt đầu ghi [word].
  Future<void> toggle(
    String word, {
    Future<void> Function()? beforeRecord,
  }) async {
    if (_phase == WordSpeakCheckPhase.recording) {
      await stop();
      return;
    }
    if (_starting || _phase == WordSpeakCheckPhase.analyzing) return;
    await start(word, beforeRecord: beforeRecord);
  }

  Future<void> start(
    String word, {
    Future<void> Function()? beforeRecord,
  }) async {
    if (_disposed || isBusy) return;
    _starting = true;
    final attempt = ++_attempt;
    bool current() => !_disposed && attempt == _attempt;
    _target = word;
    _result = null;
    _transcript = null;
    _errorCode = null;
    try {
      await _player?.stop();
      // Nhường tiếng: TTS đang đọc mà ghi âm thì micro thu luôn giọng máy.
      if (beforeRecord != null) {
        await beforeRecord();
        await Future<void>.delayed(const Duration(milliseconds: 150));
      }
      if (!current()) return;
      final recorder = _recorder ??= AudioRecorder();
      if (!await recorder.hasPermission()) {
        if (!current()) return;
        _fail('permission_denied');
        return;
      }
      final dir = await getTemporaryDirectory();
      if (!current()) return;
      final path =
          '${dir.path}/word_check_${DateTime.now().microsecondsSinceEpoch}.wav';
      await recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.wav,
          sampleRate: 16000,
          numChannels: 1,
        ),
        path: path,
      );
      if (!current()) {
        await recorder.stop();
        return;
      }
      _recordingPath = path;
      _amplitude = 0.0;
      _ampSub?.cancel();
      _ampSub = recorder
          .onAmplitudeChanged(const Duration(milliseconds: 60))
          .listen((amp) {
        if (!current() || _phase != WordSpeakCheckPhase.recording) return;
        final norm = amp.current > -60
            ? ((amp.current + 60.0) / 60.0).clamp(0.0, 1.0)
            : 0.0;
        if ((norm - _amplitude).abs() >= 0.03) {
          _amplitude = norm;
          notifyListeners();
        }
      }, onError: (_) {});
      _setPhase(WordSpeakCheckPhase.recording);
      _autoStop?.cancel();
      _autoStop = Timer(maxDuration, () {
        if (_phase == WordSpeakCheckPhase.recording) unawaited(stop());
      });
    } catch (e) {
      debugPrint('WordSpeakCheck start error: $e');
      if (current()) _fail('recording_failed');
    } finally {
      _starting = false;
    }
  }

  Future<void> stop() async {
    if (_phase != WordSpeakCheckPhase.recording) return;
    _autoStop?.cancel();
    _ampSub?.cancel();
    _ampSub = null;
    _amplitude = 0.0;
    final attempt = _attempt;
    bool current() => !_disposed && attempt == _attempt;
    _setPhase(WordSpeakCheckPhase.analyzing);
    try {
      final path = await _recorder?.stop() ?? _recordingPath;
      if (!current()) return;
      if (path == null) {
        _fail('recording_failed');
        return;
      }
      _recordingPath = path;
      final transcription = await OfflineSTTService.transcribe(path, language: language);
      if (!current()) return;
      if (!transcription.hasText) {
        _fail(transcription.errorCode ?? 'recognition_error');
        return;
      }
      _transcript = transcription.text;
      if (!transcriptOnly) {
        await PhonemeAnalyzer.initialize();
        if (!current()) return;
        _result = WordSpeakCheck.evaluate(_target ?? '', transcription.text!);
      }
      HapticFeedback.selectionClick();
      _setPhase(WordSpeakCheckPhase.result);
    } catch (e) {
      debugPrint('WordSpeakCheck analyse error: $e');
      if (current()) _fail('analysis_failed');
    }
  }

  /// Nghe lại giọng của chính mình — so với mẫu là bước quan trọng nhất
  /// của luyện phát âm (tự nghe ra lỗi).
  Future<void> playRecording() async {
    final path = _recordingPath;
    if (path == null || isBusy) return;
    try {
      final player = _player ??= AudioPlayer();
      await player.setFilePath(path);
      await player.play();
    } catch (e) {
      debugPrint('WordSpeakCheck playback error: $e');
    }
  }

  void reset() {
    _attempt++;
    _autoStop?.cancel();
    _ampSub?.cancel();
    _ampSub = null;
    _amplitude = 0.0;
    if (_phase == WordSpeakCheckPhase.recording) {
      unawaited(_recorder?.stop());
    }
    _result = null;
    _transcript = null;
    _errorCode = null;
    _recordingPath = null;
    _setPhase(WordSpeakCheckPhase.idle);
  }

  void _fail(String code) {
    _errorCode = code;
    _setPhase(WordSpeakCheckPhase.error);
  }

  void _setPhase(WordSpeakCheckPhase phase) {
    if (_disposed) return;
    _phase = phase;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _attempt++;
    _autoStop?.cancel();
    _ampSub?.cancel();
    _ampSub = null;
    final recorder = _recorder;
    if (recorder != null) {
      if (_phase == WordSpeakCheckPhase.recording) {
        unawaited(recorder.stop().catchError((_) => null));
      }
      unawaited(recorder.dispose().catchError((_) {}));
    }
    unawaited(_player?.dispose());
    super.dispose();
  }
}

/// Nút tròn 🎙 / ■ — vùng chạm 40×40, mặt nút 28px (cùng cỡ các nút pop).
class WordSpeakCheckButton extends StatelessWidget {
  const WordSpeakCheckButton({
    super.key,
    required this.controller,
    required this.word,
    this.beforeRecord,
    this.accent = const Color(0xFFE91E63),
  });

  final WordSpeakCheckController controller;
  final String word;
  final Future<void> Function()? beforeRecord;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final recording = controller.isRecording;
        final analyzing = controller.phase == WordSpeakCheckPhase.analyzing;
        final color = recording ? Colors.redAccent : accent;
        return Tooltip(
          message: recording
              ? context.uiText('Dừng ghi âm')
              : context.uiText('Ghi âm kiểm tra phát âm'),
          child: InkWell(
            onTap: analyzing
                ? null
                : () {
                    HapticFeedback.lightImpact();
                    controller.toggle(word, beforeRecord: beforeRecord);
                  },
            borderRadius: BorderRadius.circular(999),
            child: SizedBox(
              width: 40,
              height: 40,
              child: Center(
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: recording ? 0.32 : 0.18),
                    shape: BoxShape.circle,
                    border: recording
                        ? Border.all(color: Colors.redAccent, width: 1.5)
                        : null,
                  ),
                  child: analyzing
                      ? Padding(
                          padding: const EdgeInsets.all(7),
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: accent,
                          ),
                        )
                      : Icon(
                          recording ? Icons.stop_rounded : Icons.mic_rounded,
                          size: 16,
                          color: color,
                        ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Dải kết quả gọn đặt NGAY DƯỚI tiêu đề từ — rỗng khi chưa dùng.
class WordSpeakCheckResultView extends StatelessWidget {
  const WordSpeakCheckResultView({
    super.key,
    required this.controller,
    this.onSpeakTargetWord,
  });

  final WordSpeakCheckController controller;
  final ValueChanged<String>? onSpeakTargetWord;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        return AnimatedSize(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topLeft,
          child: _body(context),
        );
      },
    );
  }

  Widget _body(BuildContext context) {
    switch (controller.phase) {
      case WordSpeakCheckPhase.idle:
        return const SizedBox(width: double.infinity);
      case WordSpeakCheckPhase.recording:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            _statusLine(
              context,
              icon: Icons.fiber_manual_record,
              color: Colors.redAccent,
              text: context.uiText('Đang ghi — nói từ này rồi chạm ■ để chấm'),
            ),
            ListenableBuilder(
              listenable: MascotLipSyncSettings.instance,
              builder: (context, _) {
                if (!MascotLipSyncSettings.instance
                    .shouldShow(MascotLipSyncSurface.practice)) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: SaraMicVadCue(
                    amplitude: controller.amplitude,
                    voiceDetected: controller.isVoiceDetected,
                  ),
                );
              },
            ),
          ],
        );
      case WordSpeakCheckPhase.analyzing:
        return _statusLine(
          context,
          icon: Icons.hourglass_top_rounded,
          color: Colors.white60,
          text: context.uiText('Đang chấm phát âm…'),
        );
      case WordSpeakCheckPhase.error:
        return Padding(
          padding: const EdgeInsets.only(top: 8),
          child: ShadowingAnalysisNotice(
            code: controller.errorCode ?? 'analysis_failed',
          ),
        );
      case WordSpeakCheckPhase.result:
        final result = controller.result;
        if (result == null) return const SizedBox(width: double.infinity);
        return Padding(
          padding: const EdgeInsets.only(top: 8),
          child: WordSpeakCheckResultCard(
            result: result,
            onPlayRecording:
                controller.hasRecording ? controller.playRecording : null,
            onSpeakTargetWord: onSpeakTargetWord,
          ),
        );
    }
  }

  Widget _statusLine(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String text,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: color, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

/// Thẻ kết quả một từ: % + chữ tô màu từng ký tự + âm vị lệch + một mẹo.
class WordSpeakCheckResultCard extends StatelessWidget {
  const WordSpeakCheckResultCard({
    super.key,
    required this.result,
    this.onPlayRecording,
    this.onSpeakTargetWord,
  });

  final WordSpeakCheckResult result;
  final VoidCallback? onPlayRecording;
  final ValueChanged<String>? onSpeakTargetWord;

  @override
  Widget build(BuildContext context) {
    final color = scoreColorFor(result.score);
    final phonemes = result.phonemeDiff;
    final tips = phonemes != null
        ? PronunciationTips.forWord(phonemes, limit: 1)
        : result.charDiff.any((d) => d.op == DiffOp.near)
            ? const [PronunciationTips.vietnameseToneTip]
            : result.isCorrect
                ? const <String>[]
                : const [PronunciationTips.genericTip];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${result.scorePercent}%',
                  style: TextStyle(
                    color: color,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: CharDiffText(
                  segments: result.charDiff,
                  fontSize: 18,
                ),
              ),
              if (onPlayRecording != null)
                Tooltip(
                  message: context.uiText('Nghe lại giọng của bạn'),
                  child: InkWell(
                    onTap: onPlayRecording,
                    borderRadius: BorderRadius.circular(999),
                    child: const SizedBox(
                      width: 40,
                      height: 40,
                      child: Icon(
                        Icons.replay_rounded,
                        size: 18,
                        color: Colors.white70,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (result.heard != null && !result.isCorrect) ...[
            const SizedBox(height: 4),
            Text(
              context.uiText('Máy nghe được: ${result.heard}'),
              style: const TextStyle(color: Colors.white60, fontSize: 12),
            ),
          ],
          if (result.heard == null) ...[
            const SizedBox(height: 4),
            Text(
              context.uiText('Máy không nghe ra từ này — hãy nói to, rõ và gần micro hơn.'),
              style: const TextStyle(color: Colors.white60, fontSize: 12),
            ),
          ],
          if (phonemes != null && phonemes.isNotEmpty) ...[
            const SizedBox(height: 8),
            PhonemeDiffStrip(segments: phonemes),
            ListenableBuilder(
              listenable: MascotLipSyncSettings.instance,
              builder: (context, _) {
                if (!MascotLipSyncSettings.instance
                    .shouldShow(MascotLipSyncSurface.practice)) {
                  return const SizedBox.shrink();
                }
                final mismatched =
                    SaraTargetPhonemeReplay.extractMismatchedTargets(phonemes);
                if (mismatched.isEmpty) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: SaraTargetPhonemeReplay(
                    segments: phonemes,
                    targetWord: result.expected,
                    onSpeakTargetWord: onSpeakTargetWord,
                  ),
                );
              },
            ),
          ],
          for (final tip in tips) ...[
            const SizedBox(height: 8),
            PronunciationTipLine(tip: tip),
          ],
        ],
      ),
    );
  }
}
