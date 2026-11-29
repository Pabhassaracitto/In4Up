import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up_stt/in4up_stt.dart';

import '../../translation/translation_service.dart';
import '../services/cabin_audio_import.dart';
import '../services/stts_cabin_service.dart';
import '../widgets/cabin_save_sheet.dart';

enum _ImportFailure { noModel, activeSession, transcription }

class _ImportException implements Exception {
  const _ImportException(this.reason);
  final _ImportFailure reason;
}

/// Imports a user-selected WAV using the configured languages and offline STT.
class CabinAudioImportScreen extends StatefulWidget {
  const CabinAudioImportScreen({super.key});

  @override
  State<CabinAudioImportScreen> createState() => _CabinAudioImportScreenState();
}

class _CabinAudioImportScreenState extends State<CabinAudioImportScreen> {
  String? _path;
  String? _name;
  bool _keepAudio = false;
  bool _working = false;
  bool _cancelling = false;
  int _done = 0;
  int _total = 0;
  double? _recognitionProgress;
  CabinImportCancellation? _cancellation;

  @override
  void dispose() {
    _cancellation?.cancel();
    super.dispose();
  }

  Future<void> _choose() async {
    try {
      final result = await FilePicker.pickFiles(
          type: FileType.custom, allowedExtensions: ['wav']);
      if (!mounted || result == null || result.files.single.path == null) return;
      setState(() {
        _path = result.files.single.path;
        _name = result.files.single.name;
      });
    } catch (error) {
      if (mounted) _error(error);
    }
  }

  void _error(Object error) {
    final message = switch (error) {
      _ImportException(reason: _ImportFailure.noModel) =>
        'Chưa có model Whisper offline phù hợp với ngôn ngữ nguồn.',
      _ImportException(reason: _ImportFailure.activeSession) =>
        'Dừng phiên Cabin trước khi nhập ghi âm.',
      FormatException() => 'Tệp WAV không hợp lệ hoặc vượt giới hạn được hỗ trợ.',
      FileSystemException() => 'Không thể đọc hoặc lưu tệp. Kiểm tra quyền và dung lượng trống.',
      _ => 'Không thể xử lý tệp WAV. Kiểm tra định dạng và model Whisper offline.',
    };
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(context.uiText(message)),
    ));
  }

  Future<List<CabinImportSegment>> _transcribe(String path, String language) async {
    final cancellation = _cancellation;
    if (cancellation == null) throw StateError('Import is not active');
    // A per-job facade has an independent cancellation flag and progress, but
    // shares the process-wide Whisper mutex with other file sessions.
    final stt = SttServiceFacade.fileSession();
    StreamSubscription<SttProgress>? progress;
    cancellation.setListener(stt.cancelTranscription);
    try {
      cancellation.check();
      await stt.initialize();
      cancellation.check();
      final cabin = SttsCabinService();
      if (cabin.isListening || cabin.isPaused || cabin.isStartingSystemAudio) {
        throw const _ImportException(_ImportFailure.activeSession);
      }
      final level = stt.bestWhisperLevel(language: language);
      if (level == null) throw const _ImportException(_ImportFailure.noModel);
      progress = stt.progressStream.listen((status) {
        if (mounted && _working && status.status == SttFacadeStatus.processingWhisper) {
          setState(() => _recognitionProgress = status.progress);
        }
      });
      cancellation.check();
      final result = await stt.transcribeFile(path, config: SttConfig(
        preferredEngine: SttEngineType.whisper,
        language: language,
        whisperModel: level,
        autoFallback: false,
        cacheResults: false,
        generateLrc: false,
      ));
      cancellation.check();
      if (!result.success) throw const _ImportException(_ImportFailure.transcription);
      return [
        for (final segment in result.result.segments)
          CabinImportSegment(start: segment.startDuration,
              end: segment.endDuration, text: segment.text),
      ];
    } finally {
      cancellation.setListener(null);
      await progress?.cancel();
      // Dispose only after the file transcription has actually returned.
      stt.dispose();
    }
  }

  Future<void> _start() async {
    final path = _path;
    final cabin = SttsCabinService();
    if (path == null || _working) return;
    if (cabin.isListening || cabin.isPaused || cabin.isStartingSystemAudio) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.uiText(
          'Dừng phiên Cabin trước khi nhập ghi âm.'))));
      return;
    }
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.uiText('Nhập ghi âm WAV')),
        content: Text(dialogContext.uiText(
            'Nhận dạng dùng Whisper offline. Văn bản nhận dạng có thể được gửi tới dịch vụ dịch trực tuyến theo cài đặt của bạn. Tiếp tục?')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(dialogContext.uiText('Huỷ'))),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(dialogContext.uiText('Tiếp tục'))),
        ],
      ),
    );
    if (accepted != true || !mounted || _working) return;
    if (cabin.isListening || cabin.isPaused || cabin.isStartingSystemAudio) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.uiText(
          'Dừng phiên Cabin trước khi nhập ghi âm.'))));
      return;
    }
    final cancellation = CabinImportCancellation();
    final sourceLang = cabin.sourceLanguage;
    final targetLang = cabin.targetLanguage;
    _cancellation = cancellation;
    setState(() { _working = true; _cancelling = false; _done = 0; _total = 0; _recognitionProgress = null; });
    final service = CabinAudioImport(
      transcribe: _transcribe,
      translate: (text, source, target) async {
        final result = await TranslationService().translateText(text,
            sourceLang: source, targetLang: target, recordActivity: false);
        return result.isSuccess ? result.translatedText : null;
      },
    );
    try {
      final result = await service.run(path: path, sourceLang: sourceLang,
          targetLang: targetLang, keepAudio: _keepAudio, cancellation: cancellation,
          onProgress: (done, total) {
        if (mounted) setState(() { _done = done; _total = total; });
      });
      if (!mounted) return;
      setState(() => _working = false);
      if (result.untranslatedCount > 0) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.uiText(
            'Một số dòng chưa dịch. Bạn có thể xem và sửa sau.'))));
      }
      await handleFinishedCabinSession(context, result.session);
      if (mounted) Navigator.of(context).pop();
    } on CabinImportCancelled {
      if (mounted) setState(() => _working = false);
    } catch (error) {
      if (mounted) { setState(() => _working = false); _error(error); }
    } finally {
      _cancellation = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cabin = SttsCabinService();
    return PopScope(
      canPop: !_working,
      child: Scaffold(
        appBar: AppBar(title: Text(context.uiText('Nhập ghi âm WAV'))),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Text(context.uiText('Hỗ trợ WAV PCM 16-bit, 16 kHz mono, tối đa 1 giờ và 512 MiB. Cần model Whisper offline.')),
          Text(context.uiText('Trình chọn tệp và nhận dạng có thể tạo bản sao tạm; tệp gốc không bị xoá.')),
          const SizedBox(height: 12),
          Text('${cabin.sourceLanguage.toUpperCase()} → ${cabin.targetLanguage.toUpperCase()}'),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _working || kIsWeb ? null : _choose,
            icon: const Icon(Icons.folder_open),
            label: Text(context.uiText('Chọn tệp')),
          ),
          if (_name != null) Text(_name!),
          SwitchListTile(
            value: _keepAudio,
            onChanged: _working ? null : (value) => setState(() => _keepAudio = value),
            title: Text(context.uiText('Giữ ghi âm')),
          ),
          Text(context.uiText('Tắt để chỉ lưu văn bản; không thể nghe lại bản ghi gốc.')),
          const SizedBox(height: 12),
          if (_working) ...[
            LinearProgressIndicator(value: _total > 0 ? _done / _total : _recognitionProgress),
            if (_total > 0) Text('$_done / $_total'),
            if (_cancelling) Text(context.uiText('Đang dừng; chờ tác vụ hiện tại kết thúc.')),
            TextButton(onPressed: _cancelling ? null : () {
              _cancellation?.cancel();
              setState(() => _cancelling = true);
            }, child: Text(context.uiText('Huỷ'))),
          ] else
            FilledButton(onPressed: _path == null ? null : _start,
                child: Text(context.uiText('Tiếp tục'))),
        ]),
      ),
    );
  }
}
