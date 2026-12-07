import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/language/app_language.dart';
import '../../../features/tts/language_detector.dart';
import '../../../models/text_item.dart';
import '../models/playback_anchor.dart';
import '../models/playback_event.dart';
import '../models/playback_recipe.dart';
import '../models/playback_run_token.dart';
import '../models/playback_snapshot.dart';
import 'tts_service.dart';

typedef EngineError = ({String message, Object? cause});

class PlaybackEngine {
  final TtsService tts;
  bool _cancel = false;

  PlaybackEngine(this.tts);

  Future<void> play({
    required PlaybackRunToken token,
    required List<TextItem> lines,
    required PlaybackRecipe recipe,
    required String sourceLanguageCode,
    required String targetLanguageCode,
    required void Function(PlaybackEvent) onEvent,
    required VoidCallback onDone,
    required void Function(EngineError) onError,
    PlaybackAnchor? resumeFrom,
  }) async {
    _cancel = false;

    final sourceLanguage = AppLanguageCatalog.fromCode(sourceLanguageCode);
    final targetLanguage = AppLanguageCatalog.fromCode(targetLanguageCode);

    try {
      await tts.setSpeechRate(recipe.speed);

      final total = lines.length;
      final passes = recipe.totalPasses;
      var startLine = resumeFrom?.lineIndex ?? 0;
      var pass = 0;

      while (!_cancel && (passes == 0 || pass < passes)) {
        final fromLine = pass == 0 ? startLine : 0;

        for (var index = fromLine; index < total; index++) {
          final fromRepeat = pass == 0 && index == startLine
              ? resumeFrom?.lineRepeatIndex ?? 0
              : 0;
          final lineSourceLanguage = _lineLanguage(
            lines[index],
            sourceLanguage,
          );

          for (var lineRepeat = fromRepeat;
              lineRepeat < recipe.lineRepeats;
              lineRepeat++) {
            if (_cancel) return;

            onEvent(PlaybackEvent(
              type: PlaybackEventType.lineStart,
              snapshot: _snapshot(
                index,
                total,
                pass,
                recipe,
                lineRepeat,
                true,
                lineSourceLanguage,
                targetLanguage,
              ),
            ));

            // Original/source phase. Always set the concrete locale before
            // speaking so a voice from the previous phase can never leak.
            if (recipe.mode != PlaybackMode.viOnly && recipe.enRepeats > 0) {
              await tts.setLanguage(lineSourceLanguage.ttsLocale);
              for (var repeat = 0; repeat < recipe.enRepeats; repeat++) {
                if (_cancel) return;
                onEvent(PlaybackEvent(
                  type: PlaybackEventType.phase,
                  snapshot: _snapshot(
                    index,
                    total,
                    pass,
                    recipe,
                    lineRepeat,
                    true,
                    lineSourceLanguage,
                    targetLanguage,
                  ),
                ));
                if (repeat == 0) {
                  _announceUpcoming(lines, index, true, recipe, sourceLanguage,
                      targetLanguage);
                }
                await tts.speak(lines[index].content);
              }
            }

            final translation =
                _currentTranslation(lines[index], targetLanguage) ?? '';
            final hasCurrentTarget = translation.isNotEmpty;

            final switchesLanguage = recipe.mode != PlaybackMode.enOnly &&
                recipe.mode != PlaybackMode.viOnly &&
                recipe.enRepeats > 0 &&
                recipe.viRepeats > 0;
            if (!_cancel && switchesLanguage && hasCurrentTarget) {
              onEvent(PlaybackEvent(
                type: PlaybackEventType.languageSwitch,
                snapshot: _snapshot(
                  index,
                  total,
                  pass,
                  recipe,
                  lineRepeat,
                  false,
                  lineSourceLanguage,
                  targetLanguage,
                ),
              ));
              await Future<void>.delayed(
                Duration(milliseconds: recipe.silenceGap.ms),
              );
            }

            // Translation/target phase, again with an explicit locale switch.
            if (!_cancel &&
                recipe.mode != PlaybackMode.enOnly &&
                recipe.viRepeats > 0 &&
                hasCurrentTarget) {
              await tts.setLanguage(targetLanguage.ttsLocale);
              for (var repeat = 0; repeat < recipe.viRepeats; repeat++) {
                if (_cancel) return;
                onEvent(PlaybackEvent(
                  type: PlaybackEventType.phase,
                  snapshot: _snapshot(
                    index,
                    total,
                    pass,
                    recipe,
                    lineRepeat,
                    false,
                    lineSourceLanguage,
                    targetLanguage,
                  ),
                ));
                if (repeat == 0) {
                  _announceUpcoming(lines, index, false, recipe,
                      sourceLanguage, targetLanguage);
                }
                await tts.speak(translation);
              }
            }
          }
          if (_cancel) return;
        }
        pass++;
        startLine = 0;
      }

      onDone();
    } catch (error, stackTrace) {
      debugPrint('[PlaybackEngine] error: $error\n$stackTrace');
      onError((
        message:
            'Không thể phát ${sourceLanguage.nativeName} → ${targetLanguage.nativeName}',
        cause: error,
      ));
    }
  }

  /// Bản dịch của [line] sang [target] — `null` nếu chưa có hoặc dịch sang
  /// ngôn ngữ khác (đổi ngôn ngữ đích thì bản dịch cũ không được đọc).
  String? _currentTranslation(TextItem line, AppLanguage target) {
    final translation = line.translation?.trim() ?? '';
    if (translation.isEmpty) return null;
    final storedTarget = line.translationLanguageCode == null
        ? 'VI'
        : AppLanguageCatalog.normalizeTranslationCode(
            line.translationLanguageCode,
          );
    return storedTarget == target.translationCode ? translation : null;
  }

  /// Số câu tạo trước — đủ để engine chậm (VieNeu RTF > 1) đuổi kịp, không
  /// tốn pin/cache cho câu người dùng có thể không bao giờ nghe tới.
  static const int kUpcomingUtterances = 3;

  /// TTS-PREFETCH-001 — báo cho TTS biết các câu SẮP đọc sau câu sắp
  /// `speak` (dòng [index], pha nguồn nếu [isSource]) để engine trên máy tạo
  /// trước trong lúc câu hiện tại đang phát. Lặp lại cùng câu thì đã có
  /// cache nên không liệt kê.
  void _announceUpcoming(
    List<TextItem> lines,
    int index,
    bool isSource,
    PlaybackRecipe recipe,
    AppLanguage sourceLanguage,
    AppLanguage targetLanguage,
  ) {
    // `TtsUpcomingPrefetcher` không phải kiểu con của `TtsService` ⇒ thử
    // trên `Object` để Dart nâng kiểu được.
    final Object prefetcher = tts;
    if (prefetcher is! TtsUpcomingPrefetcher) return;
    final speaksSource =
        recipe.mode != PlaybackMode.viOnly && recipe.enRepeats > 0;
    final speaksTarget =
        recipe.mode != PlaybackMode.enOnly && recipe.viRepeats > 0;
    final items = <UpcomingUtterance>[];
    void addTarget(TextItem line) {
      if (!speaksTarget) return;
      final translation = _currentTranslation(line, targetLanguage);
      if (translation != null) {
        items.add(UpcomingUtterance(translation, targetLanguage.ttsLocale));
      }
    }

    if (isSource) addTarget(lines[index]);
    for (var j = index + 1;
        j < lines.length && items.length < kUpcomingUtterances;
        j++) {
      final content = lines[j].content;
      if (speaksSource && content.trim().isNotEmpty) {
        items.add(UpcomingUtterance(
          content,
          _lineLanguage(lines[j], sourceLanguage).ttsLocale,
        ));
      }
      addTarget(lines[j]);
    }
    prefetcher.setUpcoming(items.take(kUpcomingUtterances).toList());
  }

  /// Ngôn ngữ của TỪNG dòng — PSRC-230.
  ///
  /// Bản cũ rơi thẳng về ngôn ngữ của TÀI LIỆU khi dòng không có mã ngôn ngữ
  /// riêng. Với tài liệu trộn Việt–Anh đang đặt `sourceLanguageCode = VI`,
  /// mọi câu tiếng Anh bị đọc bằng giọng Việt. Nay: dòng có mã thì tôn trọng
  /// mã; dòng không có mã thì NHẬN DIỆN từ chính nội dung câu.
  AppLanguage _lineLanguage(TextItem line, AppLanguage documentLanguage) {
    final code = line.sourceLanguageCode?.trim() ?? '';
    if (code.isNotEmpty) {
      return AppLanguageCatalog.fromCode(code, fallback: documentLanguage);
    }
    return LanguageDetector.detectLanguage(
      line.content,
      fallback: documentLanguage,
    );
  }

  Future<void> updateSpeed(double speed) async {
    await tts.setSpeechRate(speed.clamp(0.5, 2.0));
  }

  void stop() {
    _cancel = true;
    tts.stop();
  }

  PlaybackSnapshot _snapshot(
    int line,
    int total,
    int pass,
    PlaybackRecipe recipe,
    int lineRepeat,
    bool isSource,
    AppLanguage source,
    AppLanguage target,
  ) =>
      PlaybackSnapshot(
        line: line,
        totalLines: total,
        pass: pass,
        totalPasses: recipe.totalPasses,
        lineRepeat: lineRepeat,
        totalLineRepeats: recipe.lineRepeats,
        isEN: isSource,
        enRepeats: recipe.enRepeats,
        viRepeats: recipe.viRepeats,
        sourceLanguageCode: source.translationCode,
        targetLanguageCode: target.translationCode,
      );
}
