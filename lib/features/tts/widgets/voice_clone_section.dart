// lib/features/tts/widgets/voice_clone_section.dart
//
// TTS-CLONE-001 / PSRC-171 / TTS-001-VOICE-FOLDER — Giao diện tạo giọng
// VieNeu-TTS từ mẫu âm thanh (1 giọng đơn lẻ hoặc quét hàng loạt từ thư mục).
//
// Kiến trúc chuẩn hoá & tạo giọng (TTS-001-VOICE-FOLDER):
//   1. Chuẩn hoá mẫu TRƯỚC khi đưa xuống native (cho cả thu âm trực tiếp lẫn
//      chọn file/thư mục):
//      - Đưa về mono, resample sinc cửa sổ Hann về 48000 Hz (tốc độ codec
//        tham chiếu), PCM 16-bit LE.
//      - Cắt khoảng lặng đầu/cuối mỗi file (-45 dBFS, cửa sổ 20 ms, đệm 100 ms).
//      - Ưu tiên đoạn nói liên tục dài nhất, ghép tối đa 8.0 s (`kVieneuMaxReferenceSeconds`).
//      - Chuẩn hoá biên độ đỉnh (peak normalize) 1 lần trên buffer đã ghép về -3 dBFS.
//      - Phát hiện đa người nói (>= 2 file lệch cao độ F0 / phổ / năng lượng):
//        không tự trộn, yêu cầu chọn đúng 1 người nói.
//   2. Phân tách rõ 2 luồng import (mô hình 1 GIỌNG = 1 THƯ MỤC):
//      - «Chọn nhiều file WAV (1 giọng)»: gom mẫu của cùng 1 người nói cho giọng đang đặt tên.
//      - «Chọn thư mục (nhiều giọng)»: quét từng thư mục con chứa `.wav` thành 1 giọng
//        riêng, hiện bảng xem trước (tên giọng | số mẫu | giây dùng được | cảnh báo)
//        và chạy tuần tự có tiến độ `i/N` (lỗi 1 giọng không dừng cả lô).
//   3. Tối ưu UI:
//      - Xem trước trực tiếp tên thư mục `sanitizeVieneuVoiceId` ngay khi gõ.
//      - Hiện số lượng mẫu, tổng giây dùng được và cảnh báo inline ngay tại danh sách.
//      - Nghe thử từng mẫu WAV trực tiếp trước khi bấm tạo giọng (lazy `AudioPlayer`).
//      - Giữ nguyên mẫu tạm khi tạo giọng thất bại (chỉ dọn sau khi thành công).

import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart' as material;
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/l10n/app_localizations.dart';
import 'package:in4up_stt/tts/vieneu_sample_normalizer.dart';
import 'package:in4up_stt/tts/vieneu_tts_core.dart';
import 'package:in4up_stt/tts/vieneu_tts_paths.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

import '../cache/tts_cache.dart';
import '../../../core/theme/app_colors.dart';
import '../../../services/saf_model_folder_service.dart';
import '../tts_service.dart';

/// Thời lượng tối đa thu âm mỗi lần bấm thu (giây): model chỉ dùng tối đa 8 giây
/// tiếng nói sạch, nên thu 15 giây thô là vừa đủ để cắt khoảng lặng còn 6–10s.
const int _maxSampleSeconds = kVieneuMaxRawRecordSeconds;

// Keep message kinds instead of translated strings so a locale change also
// updates any error or status that is already visible.
enum _RecordingIssue { permissionRequired, permissionDenied, failed }

enum _CloneNotice {
  needName,
  needSample,
  importedSamples,
  rejectedNonWav,
  multiSpeakerNeedChoice,
  noValidSpeech,
  batchCompleted,
  batchPartial,
  emptyFolder,

  /// Đã tạo `ref_codes.txt` từ mẫu — giọng dùng được ngay (PSRC-171).
  success,

  /// Engine chưa nạp được (thiếu model / native / sea_g2p.bin / model spec)
  /// — PSRC-218 + PSRC-171.
  notReady,
  failed,
}

/// Widget clone giọng VieNeu-TTS.
class VoiceCloneSection extends StatefulWidget {
  final Color primaryColor;

  const VoiceCloneSection({super.key, this.primaryColor = AppColors.jade});

  @override
  State<VoiceCloneSection> createState() => _VoiceCloneSectionState();
}

class _VoiceCloneSectionState extends State<VoiceCloneSection> {
  final _ttsCore = VieneuTtsCore.instance;

  // Thư mục lưu các mẫu giọng đã clone (khởi tạo trong _init vì cần path_provider async).
  late String _clonedVoicesDir;

  // Trạng thái thu âm.
  final AudioRecorder _audioRecorder = AudioRecorder();
  bool _isRecording = false;
  String? _currentRecordingPath;
  _RecordingIssue? _recordingIssue;
  int _recordingSeconds = 0;

  // Lazy AudioPlayer để nghe thử từng mẫu: TUYỆT ĐỐI không khởi tạo trong
  // `initState` vì widget test thuần không gắn platform channel just_audio.
  AudioPlayer? _samplePreviewPlayer;
  StreamSubscription<PlayerState>? _previewPlayerSub;
  String? _playingSamplePath;

  // Danh sách giọng đã clone.
  List<_ClonedVoice> _clonedVoices = [];
  bool _loadingVoices = true;

  // Trạng thái tạo giọng.
  final TextEditingController _nameController = TextEditingController();
  String _newVoiceId = '';
  bool _isCloning = false;
  int _batchDone = 0;
  int _batchTotal = 0;
  String _batchCurrentVoice = '';
  _CloneNotice? _cloneNotice;
  String? _cloneNoticeDetail;
  List<String> _cloneNoticeArgs = const <String>[];

  /// Lỗi native NGUYÊN VĂN của lần tạo giọng gần nhất (để log/issue).
  String? _cloneErrorDetail;
  int _sampleCount = 0;

  /// Danh sách mẫu WAV đang chờ tạo giọng + phân tích DSP từng mẫu.
  List<File> _tempSamples = const [];
  Map<String, VieneuSampleAnalysis> _sampleAnalyses =
      const <String, VieneuSampleAnalysis>{};
  VieneuMultiSpeakerReport _tempSpeakerReport = const VieneuMultiSpeakerReport(
    clusters: <VieneuSpeakerCluster>[],
    maxDivergence: 0.0,
  );
  int? _selectedTempSpeakerCluster;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    // PSRC-184: bản cũ dùng `Directory.current` trên desktop trong khi
    // TtsService/engine dùng documents ⇒ UI liệt kê giọng ở nơi KHÁC với
    // nơi native ghi embedding. Dùng chung một thư mục documents.
    _clonedVoicesDir =
        p.join(Directory.current.path, 'vieneu_tts', 'cloned_voices');
    // Hỏi quyền micro TRƯỚC khi chờ path_provider: hai lời gọi platform
    // channel liên tiếp làm thông báo quyền xuất hiện muộn hơn khung pump đầu
    // tiên của widget test. Gốc documents được cập nhật ngay sau đó, trước
    // khi đọc danh sách giọng / số mẫu tạm.
    await _requestPermissions();
    if (!mounted) return;
    try {
      final root = (await getApplicationDocumentsDirectory()).path;
      if (!mounted) return;
      _clonedVoicesDir = p.join(root, 'vieneu_tts', 'cloned_voices');
    } catch (_) {
      // path_provider chưa sẵn sàng trong test thuần: giữ gốc fallback.
    }
    await _loadClonedVoices();
    await _refreshSampleCount();
  }

  /// PSRC-184/185 — đếm / dọn mẫu tạm TRỰC TIẾP trên đĩa. Không gọi
  /// `TtsService()` ở đây: singleton đó kéo theo platform channel của
  /// just_audio và làm test widget thuần (voice_clone_localization_test)
  /// văng MissingPluginException ngay trong `initState`.
  String get _tempSamplesDir =>
      p.join(_clonedVoicesDir, vieneuTempSamplesDirName);

  Future<int> _countTempSamples() async {
    final dir = Directory(_tempSamplesDir);
    if (!await dir.exists()) return 0;
    var count = 0;
    await for (final entity in dir.list()) {
      if (entity is File && isVieneuVoiceSampleFile(entity.path)) count++;
    }
    return count;
  }

  Future<void> _clearTempSamples() async {
    await _stopSamplePreview();
    final dir = Directory(_tempSamplesDir);
    if (!await dir.exists()) return;
    await for (final entity in dir.list()) {
      if (entity is File) {
        try {
          await entity.delete();
        } catch (_) {}
      }
    }
  }

  Future<void> _refreshSampleCount() async {
    final files = <File>[];
    try {
      final dir = Directory(_tempSamplesDir);
      if (await dir.exists()) {
        await for (final entity in dir.list()) {
          if (entity is File && isVieneuVoiceSampleFile(entity.path)) {
            files.add(entity);
          }
        }
      }
    } catch (_) {
      // path_provider chưa sẵn sàng trong test: giữ rỗng.
    }
    files.sort((a, b) => p.basename(a.path).compareTo(p.basename(b.path)));

    final analyses = <String, VieneuSampleAnalysis>{};
    for (final file in files) {
      analyses[file.path] = await analyzeVieneuSampleFile(file.path);
    }
    final report = detectVieneuSpeakerClusters(analyses.values.toList());

    if (!mounted) return;
    setState(() {
      _tempSamples = files;
      _sampleCount = files.length;
      _sampleAnalyses = analyses;
      _tempSpeakerReport = report;
      if (!report.hasMultipleSpeakers ||
          (_selectedTempSpeakerCluster != null &&
              _selectedTempSpeakerCluster! >= report.clusters.length)) {
        _selectedTempSpeakerCluster = null;
      }
    });
  }

  /// Nhãn dung lượng + thời lượng tiếng nói hữu dụng cho từng mẫu.
  String _formatSampleMeta(File file) {
    final analysis = _sampleAnalyses[file.path];
    String sizeLabel = '';
    try {
      final bytes = file.lengthSync();
      sizeLabel = bytes >= 1024 * 1024
          ? '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB'
          : '${(bytes / 1024).round()} KB';
    } catch (_) {}
    if (analysis == null || !analysis.isValidWav) return sizeLabel;
    final sec = analysis.trimmedDurationSeconds.toStringAsFixed(1);
    final khz = (analysis.originalSampleRate / 1000.0)
        .toStringAsFixed(analysis.originalSampleRate % 1000 == 0 ? 0 : 1);
    return '$sec s · $khz kHz · $sizeLabel';
  }

  /// Nghe thử / dừng nghe thử một file mẫu WAV trực tiếp.
  Future<void> _togglePlaySample(File file) async {
    if (_playingSamplePath == file.path) {
      await _stopSamplePreview();
      return;
    }
    await _stopSamplePreview();
    try {
      final player = _samplePreviewPlayer ??= _createPreviewPlayer();
      setState(() => _playingSamplePath = file.path);
      await player.setFilePath(file.path);
      await player.play();
    } catch (e) {
      debugPrint('Sample preview error: $e');
      if (mounted) setState(() => _playingSamplePath = null);
    }
  }

  AudioPlayer _createPreviewPlayer() {
    final player = AudioPlayer();
    _previewPlayerSub = player.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed) {
        if (mounted && _playingSamplePath != null) {
          setState(() => _playingSamplePath = null);
        }
      }
    });
    return player;
  }

  Future<void> _stopSamplePreview() async {
    final player = _samplePreviewPlayer;
    if (_playingSamplePath != null && mounted) {
      setState(() => _playingSamplePath = null);
    } else {
      _playingSamplePath = null;
    }
    if (player != null) {
      try {
        await player.stop();
      } catch (_) {}
    }
  }

  /// Xoá MỘT mẫu khỏi vùng tạm (không đụng mẫu khác, không đụng giọng đã tạo).
  Future<void> _deleteTempSample(File file) async {
    if (_playingSamplePath == file.path) {
      await _stopSamplePreview();
    }
    try {
      if (await file.exists()) await file.delete();
    } catch (e) {
      debugPrint('Xoá mẫu tạm lỗi: $e');
    }
    await _refreshSampleCount();
  }

  Future<void> _requestPermissions() async {
    final status = await Permission.microphone.request();
    if (!status.isGranted) {
      if (!mounted) return;
      setState(() => _recordingIssue = _RecordingIssue.permissionRequired);
    }
  }

  Future<void> _loadClonedVoices() async {
    final dir = Directory(_clonedVoicesDir);
    if (!await dir.exists()) {
      if (!mounted) return;
      setState(() {
        _clonedVoices = [];
        _loadingVoices = false;
      });
      return;
    }

    final voices = <_ClonedVoice>[];
    await for (final entity in dir.list()) {
      if (entity is! Directory) continue;
      final voiceId = p.basename(entity.path);
      // `_temp_samples` là vùng chứa mẫu CHƯA tạo giọng — không phải giọng.
      if (voiceId.startsWith('_') || voiceId == vieneuTempSamplesDirName) {
        continue;
      }
      final refCodesFile = File(p.join(entity.path, 'ref_codes.txt'));
      final samplesDir = Directory(p.join(entity.path, 'samples'));
      final sampleCount = await samplesDir.exists()
          ? await samplesDir
              .list()
              .where((e) => e is File && isVieneuVoiceSampleFile(e.path))
              .length
          : 0;
      voices.add(_ClonedVoice(
        id: voiceId,
        refCodesPath: await refCodesFile.exists() ? refCodesFile.path : null,
        sampleCount: sampleCount,
        createdAt: await entity.stat().then((s) => s.modified),
      ));
    }
    voices.sort((a, b) => b.createdAt.compareTo(a.createdAt));

    if (!mounted) return;
    setState(() {
      _clonedVoices = voices;
      _loadingVoices = false;
    });
  }

  // ════════════════════════════════════════════════════════════════════════
  // THU ÂM MẪU
  // ════════════════════════════════════════════════════════════════════════

  Future<void> _startRecording() async {
    if (_isRecording) return;
    if (!await Permission.microphone.isGranted) {
      if (!mounted) return;
      // Lúc MỞ màn đã báo `permissionRequired` ("cần quyền micro").
      // Khi user CHỦ ĐỘNG bấm ghi mà quyền vẫn bị từ chối thì phải nói khác:
      // "quyền chưa được cấp" — nếu lặp lại câu đầu, user bấm mà không thấy
      // phản hồi gì (đúng lỗi voice_clone_localization_test bắt được).
      setState(() => _recordingIssue = _RecordingIssue.permissionDenied);
      return;
    }

    await _stopSamplePreview();
    final dir = await getApplicationDocumentsDirectory();
    final samplesDir = Directory(
      p.join(dir.path, 'vieneu_tts', 'cloned_voices', vieneuTempSamplesDirName),
    );
    if (!await samplesDir.exists()) {
      await samplesDir.create(recursive: true);
    }
    final path = p.join(
      samplesDir.path,
      'sample_${DateTime.now().millisecondsSinceEpoch}.wav',
    );

    // ⚠️ 2026-12-13 — GHI Ở [kVieneuCaptureSampleRate] (48 kHz), ĐÚNG tốc độ
    // codec tham chiếu.
    //
    // Bản 1.40.1 ghi thẳng 16 kHz, mà codec tham chiếu của model chạy ở 48 kHz
    // (`moss_audio_tokenizer_nano_config()`). Native CÓ resample đúng chuẩn
    // (sinc Hann) — nhưng từ 16 kHz lên thì không có gì để phục hồi: toàn bộ dải
    // 8–24 kHz đã mất, tức phụ âm xát/bật và hơi thở biến mất khỏi tham chiếu.
    // Hệ quả đo được: phụ âm xát/bật và hơi thở KHÔNG có trong tham chiếu.
    // ⚠️ Việc đó đóng góp bao nhiêu vào triệu chứng "ngắt quãng" owner nghe là
    // GIẢ THUYẾT có cơ sở, chưa nghe thử để xác nhận — nên bản sửa này làm cả
    // việc giữ dải, sửa mối nối và sửa độ dài DSP, không đặt cược một giả thuyết.
    //
    // Ghi 48 kHz ⇒ KHÔNG resample lần nào. Nếu thiết bị từ chối 48 kHz thì hạ
    // xuống 44,1 kHz (vẫn đủ dải tới 22 kHz) chứ không báo lỗi — chuẩn hoá sẽ tự
    // nâng lên 48 kHz bằng sinc.
    const int primaryRate = kVieneuCaptureSampleRate;
    const int fallbackRate = 44100;
    Future<void> startAt(int rate) => _audioRecorder.start(
          RecordConfig(
            encoder: AudioEncoder.wav,
            sampleRate: rate,
            numChannels: kVieneuTargetChannels,
            bitRate: 256000,
          ),
          path: path,
        );

    try {
      try {
        await startAt(primaryRate);
      } on Object catch (e) {
        // Không phải mọi máy/mọi bản OS đều cho 48 kHz, và một số plugin báo
        // lỗi thay vì tự hạ cấp. Thử 44,1 kHz trước khi bỏ cuộc.
        debugPrint('Voice sample: không ghi được $primaryRate Hz ($e), thử $fallbackRate Hz');
        await startAt(fallbackRate);
      }
      if (!mounted) return;
      setState(() {
        _isRecording = true;
        _currentRecordingPath = path;
        _recordingIssue = null;
        _recordingSeconds = 0;
      });

      _startRecordingTimer();
    } catch (e, stack) {
      // Plugin diagnostics are not localized and can contain Vietnamese.
      // Keep them in logs while presenting an actionable localized message.
      debugPrint('Voice sample recording failed: $e\n$stack');
      if (!mounted) return;
      setState(() => _recordingIssue = _RecordingIssue.failed);
    }
  }

  Timer? _recordingTimer;

  void _startRecordingTimer() {
    _recordingTimer?.cancel();
    _recordingTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !_isRecording) {
        _recordingTimer?.cancel();
        return;
      }
      setState(() => _recordingSeconds++);
      if (_recordingSeconds >= _maxSampleSeconds) {
        _stopRecording();
      }
    });
  }

  Future<void> _stopRecording() async {
    if (!_isRecording) return;
    await _audioRecorder.stop();
    _recordingTimer?.cancel();
    if (!mounted) return;
    setState(() => _isRecording = false);
    await _refreshSampleCount();
  }

  Future<void> _cancelRecording() async {
    await _audioRecorder.stop();
    _recordingTimer?.cancel();
    if (_currentRecordingPath != null) {
      await File(_currentRecordingPath!).delete().catchError((_) {});
    }
    if (!mounted) return;
    setState(() {
      _isRecording = false;
      _currentRecordingPath = null;
      _recordingSeconds = 0;
    });
    await _refreshSampleCount();
  }

  // ════════════════════════════════════════════════════════════════════════
  // CHỌN NHIỀU FILE (1 GIỌNG) & CHỌN THƯ MỤC (NHIỀU GIỌNG — LỖI 2)
  // ════════════════════════════════════════════════════════════════════════

  /// Chọn nhiều file `.wav` cho **1 giọng** đang tạo (cùng 1 người nói).
  /// Từ chối ngay file khác `.wav` ngay tại bước chọn.
  Future<void> _pickMultipleWavFilesForSingleVoice() async {
    if (_isCloning || _isRecording) return;
    try {
      final result = await FilePicker.pickFiles(
        allowMultiple: true,
        type: FileType.custom,
        allowedExtensions: const ['wav'],
        dialogTitle: context.uiText('Chọn file mẫu giọng WAV'),
      );
      if (result == null || result.files.isEmpty) return;

      final allPicked = result.files.map((f) => f.path).whereType<String>().toList();
      final wavOnly = allPicked.where(isVieneuVoiceSampleFile).toList();
      final rejectedCount = allPicked.length - wavOnly.length;

      if (wavOnly.isEmpty) {
        if (!mounted) return;
        setState(() {
          _cloneNotice = _CloneNotice.rejectedNonWav;
          _cloneNoticeArgs = <String>['${allPicked.length}'];
        });
        return;
      }

      final count = await TtsService().importVieneuSampleFiles(wavOnly);
      await _refreshSampleCount();
      if (!mounted) return;
      setState(() {
        if (rejectedCount > 0) {
          _cloneNotice = _CloneNotice.rejectedNonWav;
          _cloneNoticeArgs = <String>['$rejectedCount'];
        } else {
          _cloneNotice = _CloneNotice.importedSamples;
          _cloneNoticeDetail = '$count';
        }
      });
    } catch (e) {
      debugPrint('Pick WAV files error: $e');
      if (!mounted) return;
      setState(() {
        _cloneNotice = _CloneNotice.failed;
        _cloneErrorDetail = e.toString();
      });
    }
  }

  /// Chọn thư mục gốc theo mô hình **1 GIỌNG = 1 THƯ MỤC**:
  ///   - Android: dùng `SafModelFolderService.pickAndStage(extensions: ['wav'])`
  ///     để giữ nguyên cấu trúc thư mục con và tên thư mục gốc từ SAF URI.
  ///   - Desktop/iOS: dùng `FilePicker.getDirectoryPath`.
  ///   - Quét bằng `scanVieneuVoiceSampleFolder` → hiện bảng xem trước để người
  ///     dùng xác nhận 1 chạm rồi tạo giọng tuần tự có tiến độ `i/N`.
  Future<void> _importVoicesFromFolderBatch() async {
    if (_isCloning || _isRecording) return;
    SafModelFolderPick? staged;
    try {
      String? scanRootPath;
      String? rootName;
      if (Platform.isAndroid) {
        staged = await SafModelFolderService.pickAndStage(
          extensions: const ['wav'],
        );
        if (!mounted || staged.outcome == SafModelFolderOutcome.cancelled) {
          return;
        }
        if (staged.isStaged) {
          scanRootPath = staged.stagingDir!.path;
          rootName = staged.folderName;
        }
      }
      if (scanRootPath == null) {
        scanRootPath = await FilePicker.getDirectoryPath(
          dialogTitle: context.uiText('Chọn thư mục chứa mẫu giọng'),
        );
        if (scanRootPath != null) {
          rootName = p.basename(scanRootPath);
        }
      }
      if (!mounted || scanRootPath == null) return;

      final candidates = await scanVieneuVoiceSampleFolder(
        Directory(scanRootPath),
        rootFolderName: rootName,
      );
      if (!mounted) return;

      if (candidates.isEmpty) {
        setState(() {
          _cloneNotice = _CloneNotice.emptyFolder;
          _cloneNoticeDetail = null;
        });
        return;
      }

      final confirmed = await _showFolderBatchPreviewSheet(candidates);
      if (!mounted || confirmed == null || confirmed.isEmpty) return;

      await _runBatchVoiceCreation(confirmed);
    } catch (e) {
      debugPrint('Folder batch import error: $e');
      if (!mounted) return;
      setState(() {
        _cloneNotice = _CloneNotice.failed;
        _cloneErrorDetail = e.toString();
      });
    } finally {
      await SafModelFolderService.deleteStaging(staged?.stagingDir);
    }
  }

  Future<List<VieneuFolderVoiceCandidate>?> _showFolderBatchPreviewSheet(
    List<VieneuFolderVoiceCandidate> initialCandidates,
  ) {
    final items = List<VieneuFolderVoiceCandidate>.from(initialCandidates);
    return showAppGlassModalSheet<List<VieneuFolderVoiceCandidate>>(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final creatable =
                items.where((c) => c.canCreate).toList(growable: false);
            return SafeArea(
              top: false,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(ctx).height * 0.82,
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ctx.uiText('Xem trước danh sách giọng từ thư mục'),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        ctx.uiText(
                          'Mỗi thư mục con có WAV tạo thành 1 giọng riêng (tối đa 8 giây tiếng nói sạch mỗi giọng).',
                        ),
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 10),
                      // Header bảng xem trước: Tên giọng | Số mẫu | Giây dùng được | Cảnh báo
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: Text(
                                ctx.uiText('Tên giọng'),
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 2,
                              child: Text(
                                ctx.uiText('Số mẫu'),
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 2,
                              child: Text(
                                ctx.uiText('Giây dùng được'),
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 4,
                              child: Text(
                                ctx.uiText('Cảnh báo'),
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: items.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 6),
                          itemBuilder: (ctx, index) {
                            final item = items[index];
                            return _buildBatchPreviewRow(
                              ctx,
                              item: item,
                              onSelectCluster: (clusterIdx) {
                                setSheetState(() {
                                  items[index] =
                                      item.copyWithCluster(clusterIdx);
                                });
                              },
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          TextButton(
                            onPressed: () => Navigator.of(ctx).pop(),
                            style: TextButton.styleFrom(
                              minimumSize: const Size(44, 44),
                            ),
                            child: Text(AppLocalizations.of(ctx).commonCancel),
                          ),
                          const Spacer(),
                          FilledButton.icon(
                            key: const Key('voice-folder-confirm-batch'),
                            onPressed: creatable.isEmpty
                                ? null
                                : () => Navigator.of(ctx).pop(creatable),
                            style: FilledButton.styleFrom(
                              backgroundColor: widget.primaryColor,
                              foregroundColor: AppColors.bgBase,
                              minimumSize: const Size(44, 44),
                            ),
                            icon: const Icon(Icons.auto_awesome, size: 16),
                            label: Text(
                              ctx
                                  .uiText('Tạo {value0} giọng ngay')
                                  .replaceAll('{value0}', '${creatable.length}'),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildBatchPreviewRow(
    BuildContext ctx, {
    required VieneuFolderVoiceCandidate item,
    required ValueChanged<int> onSelectCluster,
  }) {
    final warningTexts = <String>[];
    for (final w in item.warnings) {
      switch (w) {
        case VieneuFolderVoiceWarning.noUsableAudio:
          warningTexts.add(ctx.uiText('Không có tiếng nói hợp lệ'));
        case VieneuFolderVoiceWarning.multipleSpeakers:
          warningTexts.add(
            ctx
                .uiText(
                  'Thư mục "{value0}" có nhiều giọng khác nhau — chọn 1 người nói',
                )
                .replaceAll('{value0}', item.rawFolderName),
          );
        case VieneuFolderVoiceWarning.tooShort:
          warningTexts.add(ctx.uiText('Mẫu ngắn (< 2s)'));
        case VieneuFolderVoiceWarning.willResampleTo16k:
          warningTexts.add(ctx.uiText('Sẽ chuyển về 48 kHz'));
        case VieneuFolderVoiceWarning.ignoredNonWavFiles:
          warningTexts.add(ctx.uiText('Bỏ qua file khác .wav'));
        case VieneuFolderVoiceWarning.sanitizedName:
          warningTexts.add(
            ctx
                .uiText('ID thư mục sẽ lưu: {value0}')
                .replaceAll('{value0}', item.voiceId),
          );
      }
    }
    final statusText = warningTexts.isEmpty
        ? ctx.uiText('Sẵn sàng')
        : warningTexts.join(' · ');
    final hasBlocker = !item.canCreate;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: hasBlocker
              ? AppColors.warning.withValues(alpha: 0.45)
              : AppColors.borderSubtle,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                flex: 3,
                child: material.Text(
                  item.voiceId,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: material.Text(
                  '${item.sampleCount}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: material.Text(
                  '${item.usableSeconds.toStringAsFixed(1)}s',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              Expanded(
                flex: 4,
                child: material.Text(
                  statusText,
                  style: TextStyle(
                    fontSize: 11,
                    color: hasBlocker
                        ? AppColors.warning
                        : (warningTexts.isEmpty
                            ? AppColors.success
                            : AppColors.textMuted),
                  ),
                ),
              ),
            ],
          ),
          if (item.hasMultipleSpeakers) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final cluster in item.speakerReport.clusters)
                  ChoiceChip(
                    label: material.Text(
                      ctx
                          .uiText('Người nói {value0} ({value1} mẫu · {value2}s)')
                          .replaceAll('{value0}', '${cluster.clusterIndex + 1}')
                          .replaceAll('{value1}', '${cluster.samplePaths.length}')
                          .replaceAll(
                            '{value2}',
                            cluster.usableSeconds.toStringAsFixed(1),
                          ),
                      style: const TextStyle(fontSize: 11),
                    ),
                    selected: item.selectedClusterIndex == cluster.clusterIndex,
                    onSelected: (_) => onSelectCluster(cluster.clusterIndex),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// Chạy tạo giọng hàng loạt **TUẦN TỰ** với tiến độ `2/5`; lỗi ở 1 giọng
  /// KHÔNG làm dừng các giọng còn lại.
  Future<void> _runBatchVoiceCreation(
    List<VieneuFolderVoiceCandidate> batch,
  ) async {
    setState(() {
      _isCloning = true;
      _batchDone = 0;
      _batchTotal = batch.length;
      _batchCurrentVoice = batch.first.voiceId;
      _cloneNotice = null;
      _cloneNoticeDetail = null;
      _cloneErrorDetail = null;
    });

    try {
      await TtsService().ensureVieneuWorkerReady();
    } on VieneuEngineNotReadyException catch (e) {
      if (!mounted) return;
      setState(() {
        _isCloning = false;
        _batchTotal = 0;
        _cloneNotice = _CloneNotice.notReady;
        _cloneNoticeDetail = e.message;
        _cloneErrorDetail = e.detail;
      });
      return;
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isCloning = false;
        _batchTotal = 0;
        _cloneNotice = _CloneNotice.failed;
        _cloneErrorDetail = e.toString();
      });
      return;
    }

    var createdCount = 0;
    var failedCount = 0;
    String? lastCreatedId;
    String? lastRefCodesPath;
    String? firstFailureDetail;

    for (var i = 0; i < batch.length; i++) {
      final candidate = batch[i];
      if (!mounted) break;
      setState(() {
        _batchDone = i + 1;
        _batchCurrentVoice = candidate.voiceId;
      });

      try {
        final voiceSamplesDir = Directory(
          p.join(_clonedVoicesDir, candidate.voiceId, 'samples'),
        );
        await prepareAndWriteVieneuVoiceSamples(
          samplePaths: candidate.wavPaths,
          targetSamplesDir: voiceSamplesDir,
          allowedSamplePaths: candidate.allowedSamplePaths,
        );
        final refCodesPath = await _ttsCore.cloneVoice(
          voiceId: candidate.voiceId,
          samplesDir: voiceSamplesDir.path,
        );
        // Tạo lại THEO LÔ cũng phải vô hiệu hoá cache của chính giọng đó: cùng
        // voiceId ⇒ cùng khoá cache, nên bản ghi cũ vẫn được phát lại nếu bỏ
        // bước này. Dùng bộ sinh như đường tạo đơn lẻ.
        try {
          await TtsCache().bumpVoiceGeneration(candidate.voiceId);
        } catch (e) {
          debugPrint('Batch clone: không vô hiệu hoá được cache của '
              '"${candidate.voiceId}": $e');
        }
        createdCount++;
        lastCreatedId = candidate.voiceId;
        lastRefCodesPath = refCodesPath;
      } catch (e, stack) {
        failedCount++;
        firstFailureDetail ??= '${candidate.voiceId}: $e';
        debugPrint(
          'Batch voice creation failed for "${candidate.voiceId}": $e\n$stack',
        );
      }
    }

    if (lastCreatedId != null && lastRefCodesPath != null) {
      try {
        await TtsService().setSelectedVieneuVoiceId(lastCreatedId);
        TtsService().configure(voiceId: lastCreatedId);
      } catch (_) {}
      try {
        await _ttsCore.selectVoice(
          lastCreatedId,
          p.join(p.dirname(_clonedVoicesDir), 'voices'),
          clonedVoicesDir: _clonedVoicesDir,
          refCodesFile: lastRefCodesPath,
        );
      } catch (_) {}
    }

    TtsService().notifyVoicesChanged();
    await _loadClonedVoices();
    if (!mounted) return;

    setState(() {
      _isCloning = false;
      _batchTotal = 0;
      _batchCurrentVoice = '';
      if (failedCount == 0 && createdCount > 0) {
        _cloneNotice = _CloneNotice.batchCompleted;
        _cloneNoticeArgs = <String>['$createdCount'];
        _cloneErrorDetail = null;
      } else if (createdCount > 0) {
        _cloneNotice = _CloneNotice.batchPartial;
        _cloneNoticeArgs = <String>[
          '$createdCount',
          '${batch.length}',
          '$failedCount',
        ];
        _cloneErrorDetail = firstFailureDetail;
      } else {
        _cloneNotice = _CloneNotice.failed;
        _cloneErrorDetail = firstFailureDetail;
      }
    });
  }

  /// Chuẩn hoá tất cả mẫu WAV từ vùng tạm vào `<voiceId>/samples/` TRƯỚC khi
  /// gọi native clone: chuyển về 48 kHz mono PCM16, cắt lặng -45 dBFS, ưu tiên
  /// tiếng nói liên tục <= 8.0 s, chuẩn hoá đỉnh -3 dBFS, và chặn trộn nhiều người nói.
  Future<PreparedVieneuVoiceSamples> _prepareSamplesForVoice(
    String voiceId,
  ) async {
    final docDir = await getApplicationDocumentsDirectory();
    final tempDir = Directory(
      p.join(
        docDir.path,
        'vieneu_tts',
        'cloned_voices',
        vieneuTempSamplesDirName,
      ),
    );
    final voiceSamplesDir = Directory(
      p.join(docDir.path, 'vieneu_tts', 'cloned_voices', voiceId, 'samples'),
    );

    final candidatePaths = <String>[];
    if (await tempDir.exists()) {
      await for (final entity in tempDir.list()) {
        if (entity is File && isVieneuVoiceSampleFile(entity.path)) {
          candidatePaths.add(entity.path);
        }
      }
    }
    final current = _currentRecordingPath;
    if (current != null &&
        isVieneuVoiceSampleFile(current) &&
        !candidatePaths.contains(current) &&
        await File(current).exists()) {
      candidatePaths.add(current);
    }
    candidatePaths.sort((a, b) => p.basename(a).compareTo(p.basename(b)));

    if (candidatePaths.isEmpty) {
      throw const VieneuSamplePrepException(VieneuSamplePrepProblem.noValidWav);
    }

    Set<String>? allowedPaths;
    if (_tempSpeakerReport.hasMultipleSpeakers &&
        _selectedTempSpeakerCluster != null &&
        _selectedTempSpeakerCluster! >= 0 &&
        _selectedTempSpeakerCluster! < _tempSpeakerReport.clusters.length) {
      allowedPaths = _tempSpeakerReport
          .clusters[_selectedTempSpeakerCluster!]
          .samplePaths
          .toSet();
    }

    return prepareAndWriteVieneuVoiceSamples(
      samplePaths: candidatePaths,
      targetSamplesDir: voiceSamplesDir,
      allowedSamplePaths: allowedPaths,
    );
  }

  // ═════════════════════════════════════════════════════════════════════════
  // TẠO GIỌNG ĐƠN LẺ
  // ═════════════════════════════════════════════════════════════════════════

  Future<void> _createClonedVoice() async {
    // PSRC-184: tên giọng là TÊN THƯ MỤC — phải chuẩn hoá trước khi đưa
    // xuống native (`../`, `/`, ký tự điều khiển tạo sai đường dẫn).
    final voiceId = sanitizeVieneuVoiceId(_newVoiceId);
    if (voiceId.isEmpty) {
      setState(() {
        _cloneNotice = _CloneNotice.needName;
        _cloneNoticeDetail = null;
      });
      return;
    }
    if (_isCloning) return;

    // Đếm đúng số file WAV (bản cũ đếm mọi entity, kể cả thư mục rác).
    int sampleCount = 0;
    try {
      sampleCount = await _countTempSamples();
    } catch (_) {}
    if (!mounted) return;
    if (sampleCount == 0) {
      setState(() {
        _cloneNotice = _CloneNotice.needSample;
        _cloneNoticeDetail = null;
      });
      return;
    }

    if (_tempSpeakerReport.hasMultipleSpeakers &&
        _selectedTempSpeakerCluster == null) {
      setState(() {
        _cloneNotice = _CloneNotice.multiSpeakerNeedChoice;
        _cloneNoticeArgs = <String>[voiceId];
      });
      return;
    }

    setState(() {
      _isCloning = true;
      _batchTotal = 0;
      _cloneNotice = null;
      _cloneNoticeDetail = null;
      _cloneErrorDetail = null;
    });

    try {
      await _stopSamplePreview();
      await _prepareSamplesForVoice(voiceId);
      final samplesDir = p.join(_clonedVoicesDir, voiceId, 'samples');

      await TtsService().ensureVieneuWorkerReady();
      final refCodesPath = await _ttsCore.cloneVoice(
        voiceId: voiceId,
        samplesDir: samplesDir,
      );

      // ⚠️ 2026-12-13 — VÔ HIỆU HOÁ CACHE AUDIO CỦA GIỌNG NÀY.
      //
      // Khoá cache là `md5(engine_lang_voice_variant_speed_pitch_text)` — KHÔNG
      // chứa nội dung mẫu hay lúc tạo. Người dùng tạo lại giọng cùng tên thì
      // voiceId không đổi ⇒ mọi bản ghi do tham chiếu HỎNG cũ vẫn được phát lại,
      // và lỗi "ngắt quãng" tái hiện y như chưa sửa.
      //
      // Dùng `bumpVoiceGeneration` (không chỉ xoá tệp): nó tăng bộ sinh của
      // giọng, nên một lượt tổng hợp đang chạy ghi cache SAU lệnh này cũng mang
      // bộ sinh cũ và sẽ bị `TtsCache.get` loại bỏ. Muốn "xoá mà không để lại
      // đường sống".
      try {
        await TtsCache().bumpVoiceGeneration(voiceId);
      } catch (e) {
        debugPrint('Voice clone: không vô hiệu hoá được cache cũ của giọng: $e');
      }

      // Chỉ dọn vùng tạm SAU KHI đã có ref codes; thất bại ở trên giữ nguyên
      // mẫu để người dùng bấm lại mà không phải thu âm lại.
      await _clearTempSamples();
      try {
        await TtsService().setSelectedVieneuVoiceId(voiceId);
        TtsService().configure(voiceId: voiceId);
      } catch (e) {
        debugPrint('Voice clone: không lưu được lựa chọn giọng: $e');
      }
      try {
        await _ttsCore.selectVoice(
          voiceId,
          p.join(p.dirname(_clonedVoicesDir), 'voices'),
          clonedVoicesDir: _clonedVoicesDir,
          refCodesFile: refCodesPath,
        );
      } catch (e) {
        debugPrint('Voice clone: engine chưa áp giọng mới ngay: $e');
      }
      TtsService().notifyVoicesChanged();
      await _refreshSampleCount();
      if (!mounted) return;
      _nameController.clear();
      setState(() {
        _isCloning = false;
        _cloneNotice = _CloneNotice.success;
        _cloneNoticeDetail = voiceId;
        _cloneErrorDetail = null;
        _newVoiceId = '';
        _currentRecordingPath = null;
      });
      await _loadClonedVoices();
    } on VieneuSamplePrepException catch (e) {
      if (!mounted) return;
      setState(() {
        _isCloning = false;
        if (e.problem == VieneuSamplePrepProblem.multipleSpeakersDetected) {
          if (e.speakerReport != null) {
            _tempSpeakerReport = e.speakerReport!;
          }
          _cloneNotice = _CloneNotice.multiSpeakerNeedChoice;
          _cloneNoticeArgs = <String>[voiceId];
        } else {
          _cloneNotice = _CloneNotice.noValidSpeech;
        }
      });
    } on VieneuEngineNotReadyException catch (e) {
      debugPrint('Voice creation not ready: ${e.message} ${e.detail ?? ''}');
      if (!mounted) return;
      setState(() {
        _isCloning = false;
        _cloneNotice = _CloneNotice.notReady;
        _cloneNoticeDetail = e.message;
        _cloneErrorDetail = e.detail;
      });
    } catch (e, stack) {
      // Native errors may be Vietnamese even when the app locale is not.
      debugPrint('Voice creation failed: $e\n$stack');
      if (!mounted) return;
      setState(() {
        _isCloning = false;
        _cloneNotice = _CloneNotice.failed;
        _cloneNoticeDetail = null;
        _cloneErrorDetail = e.toString();
      });
    }
  }

  // ═════════════════════════════════════════════════════════════════════════
  // XÓA GIỌNG
  // ═════════════════════════════════════════════════════════════════════════

  Future<void> _deleteClonedVoice(_ClonedVoice voice) async {
    final dir = Directory(p.join(_clonedVoicesDir, voice.id));
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
    await _loadClonedVoices();
    TtsService().notifyVoicesChanged();
  }

  // ═════════════════════════════════════════════════════════════════════════
  // BUILD
  // ═════════════════════════════════════════════════════════════════════════

  String? _resolveCloneStatus(BuildContext context, AppLocalizations l10n) {
    return switch (_cloneNotice) {
      null => null,
      _CloneNotice.needName => l10n.ttsCloneVoiceNeedName,
      _CloneNotice.needSample => l10n.ttsCloneVoiceNeedSample,
      _CloneNotice.importedSamples => context
          .uiText('Đã import {value0} mẫu WAV')
          .replaceAll('{value0}', _cloneNoticeDetail ?? '0'),
      _CloneNotice.rejectedNonWav => context
          .uiText(
            'Chỉ hỗ trợ file .wav — đã từ chối {value0} file khác định dạng.',
          )
          .replaceAll(
            '{value0}',
            _cloneNoticeArgs.isNotEmpty ? _cloneNoticeArgs.first : '1',
          ),
      _CloneNotice.multiSpeakerNeedChoice => context
          .uiText(
            'Thư mục "{value0}" có nhiều giọng khác nhau — chọn 1 người nói',
          )
          .replaceAll(
            '{value0}',
            _cloneNoticeArgs.isNotEmpty ? _cloneNoticeArgs.first : _newVoiceId,
          ),
      _CloneNotice.noValidSpeech => context.uiText(
          'Mẫu không có tiếng nói rõ (toàn im lặng) — hãy xoá hoặc thu lại.',
        ),
      _CloneNotice.batchCompleted => context
          .uiText('Đã tạo {value0} giọng từ thư mục thành công!')
          .replaceAll(
            '{value0}',
            _cloneNoticeArgs.isNotEmpty ? _cloneNoticeArgs.first : '0',
          ),
      _CloneNotice.batchPartial => context
          .uiText('Đã tạo {value0}/{value1} giọng từ thư mục ({value2} lỗi).')
          .replaceAll(
            '{value0}',
            _cloneNoticeArgs.isNotEmpty ? _cloneNoticeArgs[0] : '0',
          )
          .replaceAll(
            '{value1}',
            _cloneNoticeArgs.length > 1 ? _cloneNoticeArgs[1] : '0',
          )
          .replaceAll(
            '{value2}',
            _cloneNoticeArgs.length > 2 ? _cloneNoticeArgs[2] : '0',
          ),
      _CloneNotice.emptyFolder => context.uiText(
          'Không tìm thấy file .wav nào trong thư mục đã chọn.',
        ),
      _CloneNotice.success => l10n.ttsCloneVoiceSuccess(_cloneNoticeDetail ?? ''),
      _CloneNotice.notReady => context
          .uiText('Không thể tạo giọng: {value0}')
          .replaceAll('{value0}', context.uiText(_cloneNoticeDetail ?? '')),
      _CloneNotice.failed => _cloneErrorDetail == null
          ? l10n.ttsCloneVoiceCreateError
          : context
              .uiText('Không thể tạo giọng: {value0}')
              .replaceAll('{value0}', _cloneErrorDetail!),
    };
  }

  Widget _buildVoiceNameHelper(BuildContext context) {
    final trimmed = _newVoiceId.trim();
    if (trimmed.isEmpty) {
      return Text(
        context.uiText(
          'Quy tắc tên giọng: tối đa 64 ký tự; các ký tự / \\ : * ? " < > | tự động đổi thành "_".',
        ),
        style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
      );
    }
    final sanitized = sanitizeVieneuVoiceId(_newVoiceId);
    if (sanitized.isEmpty) {
      return Text(
        context.uiText(
          'Tên giọng chỉ chứa dấu chấm hoặc ký tự không hợp lệ — hãy nhập chữ hoặc số.',
        ),
        style: const TextStyle(fontSize: 11, color: AppColors.danger),
      );
    }
    if (sanitized != trimmed) {
      return material.Text(
        context
            .uiText('Tên chứa ký tự đặc biệt — sẽ lưu thành "{value0}".')
            .replaceAll('{value0}', sanitized),
        style: const TextStyle(fontSize: 11, color: AppColors.warning),
      );
    }
    return material.Text(
      context
          .uiText('ID thư mục sẽ lưu: {value0}')
          .replaceAll('{value0}', sanitized),
      style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
    );
  }

  List<Widget> _buildInlineSampleWarnings(BuildContext context) {
    final widgets = <Widget>[];
    if (_sampleCount == 0) {
      widgets.add(
        Text(
          context.uiText(
            'Chưa có mẫu nào — thu âm 1 đoạn 6–10 giây hoặc chọn file .wav.',
          ),
          style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
        ),
      );
      return widgets;
    }

    final analyses = _sampleAnalyses.values.toList(growable: false);
    final usable = analyses.where((a) => a.usable).toList(growable: false);
    final totalActive = usable.fold<double>(
      0.0,
      (s, a) => s + a.activeSpeechSeconds,
    );
    final cappedUsable = totalActive > kVieneuMaxReferenceSeconds
        ? kVieneuMaxReferenceSeconds
        : totalActive;

    widgets.add(
      material.Text(
        context
            .uiText('Tổng tiếng nói dùng được: {value0}s / 8.0s tối đa')
            .replaceAll('{value0}', cappedUsable.toStringAsFixed(1)),
        style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
      ),
    );

    if (usable.isEmpty && analyses.isNotEmpty) {
      final anyCorrupt = analyses.any((a) => !a.isValidWav);
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(
            context.uiText(
              anyCorrupt
                  ? 'File WAV hỏng hoặc định dạng nén chưa hỗ trợ.'
                  : 'Mẫu không có tiếng nói rõ (toàn im lặng) — hãy xoá hoặc thu lại.',
            ),
            style: const TextStyle(fontSize: 11, color: AppColors.danger),
          ),
        ),
      );
    } else if (totalActive < kVieneuMinRecommendedSeconds) {
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(
            context.uiText(
              'Mẫu quá ngắn (< 2 giây tiếng nói) — giọng tạo ra có thể không giống, nên thu 6–10 giây.',
            ),
            style: const TextStyle(fontSize: 11, color: AppColors.warning),
          ),
        ),
      );
    }

    final resampledRates = usable
        .where((a) => a.needsResample)
        .map((a) => a.originalSampleRate)
        .toSet()
        .toList()
      ..sort();
    if (resampledRates.isNotEmpty) {
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: material.Text(
            context
                .uiText(
                  'Tần số gốc {value0} Hz — sẽ được chuyển về 48 kHz tự động khi tạo giọng.',
                )
                .replaceAll('{value0}', resampledRates.join(', ')),
            style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
          ),
        ),
      );
    }

    if (_tempSpeakerReport.hasMultipleSpeakers) {
      final labelName = sanitizeVieneuVoiceId(_newVoiceId).isEmpty
          ? vieneuTempSamplesDirName
          : sanitizeVieneuVoiceId(_newVoiceId);
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.warning.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: AppColors.warning.withValues(alpha: 0.4),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                material.Text(
                  context
                      .uiText(
                        'Thư mục "{value0}" có nhiều giọng khác nhau — chọn 1 người nói',
                      )
                      .replaceAll('{value0}', labelName),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.warning,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final cluster in _tempSpeakerReport.clusters)
                      ChoiceChip(
                        label: material.Text(
                          context
                              .uiText(
                                'Người nói {value0} ({value1} mẫu · {value2}s)',
                              )
                              .replaceAll(
                                '{value0}',
                                '${cluster.clusterIndex + 1}',
                              )
                              .replaceAll(
                                '{value1}',
                                '${cluster.samplePaths.length}',
                              )
                              .replaceAll(
                                '{value2}',
                                cluster.usableSeconds.toStringAsFixed(1),
                              ),
                          style: const TextStyle(fontSize: 11),
                        ),
                        selected:
                            _selectedTempSpeakerCluster == cluster.clusterIndex,
                        onSelected: (_) {
                          setState(() {
                            _selectedTempSpeakerCluster = cluster.clusterIndex;
                            if (_cloneNotice ==
                                _CloneNotice.multiSpeakerNeedChoice) {
                              _cloneNotice = null;
                            }
                          });
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    return widgets;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final recordingError = switch (_recordingIssue) {
      null => null,
      _RecordingIssue.permissionRequired => l10n.ttsCloneVoicePermissionRequired,
      _RecordingIssue.permissionDenied => l10n.ttsCloneVoicePermissionDenied,
      _RecordingIssue.failed => l10n.ttsCloneVoiceRecordingError,
    };
    final cloneStatus = _resolveCloneStatus(context, l10n);
    final cloneIsError = _cloneNotice != _CloneNotice.success &&
        _cloneNotice != _CloneNotice.importedSamples &&
        _cloneNotice != _CloneNotice.batchCompleted;
    final sampleStatus = _isRecording
        ? l10n.ttsCloneVoiceRecording
        : (_sampleCount > 0 || _currentRecordingPath != null)
            ? l10n.ttsCloneVoiceSampleReady
            : l10n.ttsCloneVoiceNoSample;
    final keptSamplesAfterFailure = (_cloneNotice == _CloneNotice.notReady ||
            _cloneNotice == _CloneNotice.failed) &&
        _sampleCount > 0;

    // Boc cuon: TTS-001 them danh sach mau nghe thu + canh bao inline, lam noi dung
    // cao hon man hinh hep (320x640). Truoc day la Column tran => nut "Create voice
    // from samples" bi day xuong y=748, NGOAI khung 640 => khong bam duoc. Test
    // voice_clone_localization_test bat dung loi nay ("would not hit test").
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── HEADER ──
          Row(
            children: [
              Icon(Icons.record_voice_over, size: 18, color: widget.primaryColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.ttsCloneVoiceTitle,
                  style: TextStyle(
                    fontSize: 16,
                    color: widget.primaryColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // ── MÔ TẢ & MẪU LÝ TƯỞNG ──
          Text(
            l10n.ttsCloneVoiceDesc,
            style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
          ),
          const SizedBox(height: 4),
          Text(
            context.uiText(
              'Mẫu lý tưởng: 1 file WAV · 48 kHz · mono · 6–10 giây nói liên tục (model dùng tối đa 8 giây sạch).',
            ),
            style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 10),

          // ── NHẬP TÊN GIỌNG + XEM TRƯỚC SANITIZE TRỰC TIẾP ──
          TextField(
            controller: _nameController,
            decoration: InputDecoration(
              labelText: l10n.ttsCloneVoiceNewName,
              hintText: l10n.ttsCloneVoiceNewHint,
              isDense: true,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              filled: true,
              fillColor: Colors.white.withValues(alpha: 0.05),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide.none,
              ),
            ),
            style: const TextStyle(color: AppColors.textPrimary, fontSize: 12),
            onChanged: (v) => setState(() => _newVoiceId = v),
          ),
          const SizedBox(height: 4),
          _buildVoiceNameHelper(context),
          const SizedBox(height: 10),

          // ── THU ÂM MẪU ──
          Text(
            '${l10n.ttsCloneVoiceSamples} ($sampleStatus)',
            style: const TextStyle(
              fontSize: 11.5,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              if (!_isRecording)
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isCloning ? null : _startRecording,
                    icon: const Icon(Icons.mic, size: 16),
                    label: Text(
                      l10n.ttsCloneVoiceRecord,
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: widget.primaryColor,
                      side: BorderSide(color: widget.primaryColor),
                      minimumSize: const Size(44, 44),
                    ),
                  ),
                )
              else
                Expanded(
                  child: Column(
                    children: [
                      LinearProgressIndicator(
                        value: _recordingSeconds / _maxSampleSeconds,
                        color: widget.primaryColor,
                      ),
                      const SizedBox(height: 4),
                      material.Text(
                        '${_recordingSeconds}s / ${_maxSampleSeconds}s',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              if (_isRecording) ...[
                const SizedBox(width: 8),
                Column(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.stop, color: AppColors.danger),
                      onPressed: _stopRecording,
                      tooltip: l10n.ttsCloneVoiceStopRecording,
                    ),
                    Text(
                      l10n.ttsCloneVoiceStop,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.danger,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
          if (recordingError != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                recordingError,
                style: const TextStyle(fontSize: 11, color: AppColors.danger),
              ),
            ),
          const SizedBox(height: 6),

          // ── SỐ MẪU + CẢNH BÁO INLINE + DANH SÁCH NGHE THỬ TỪNG MẪU ──
          Text(
            l10n.ttsCloneVoiceSamplesCount(_sampleCount),
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 2),
          ..._buildInlineSampleWarnings(context),
          if (_tempSamples.isNotEmpty) ...[
            const SizedBox(height: 6),
            Container(
              key: const Key('voice-clone-sample-list'),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.borderSubtle),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final file in _tempSamples)
                    Row(
                      children: [
                        IconButton(
                          key: Key(
                            'voice-clone-sample-play-${p.basename(file.path)}',
                          ),
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints(
                            minWidth: 40,
                            minHeight: 40,
                          ),
                          tooltip: context.uiText(
                            _playingSamplePath == file.path
                                ? 'Dừng nghe thử'
                                : 'Nghe thử mẫu',
                          ),
                          icon: Icon(
                            _playingSamplePath == file.path
                                ? Icons.stop_circle_outlined
                                : Icons.play_circle_outline,
                            size: 18,
                            color: widget.primaryColor,
                          ),
                          onPressed: () => _togglePlaySample(file),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              material.Text(
                                p.basename(file.path),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              material.Text(
                                _formatSampleMeta(file),
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          key: Key(
                            'voice-clone-sample-delete-${p.basename(file.path)}',
                          ),
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints(
                            minWidth: 40,
                            minHeight: 40,
                          ),
                          tooltip: context.uiText('Xoá mẫu này'),
                          icon: const Icon(
                            Icons.close,
                            size: 15,
                            color: AppColors.textMuted,
                          ),
                          onPressed: () => _deleteTempSample(file),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 8),

          // ── HAI NÚT TÁCH BIỆT: CHỌN NHIỀU FILE (1 GIỌNG) vs CHỌN THƯ MỤC (NHIỀU GIỌNG) ──
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              OutlinedButton.icon(
                key: const Key('voice-clone-pick-files-btn'),
                onPressed:
                    _isCloning ? null : _pickMultipleWavFilesForSingleVoice,
                icon: const Icon(Icons.audio_file_outlined, size: 16),
                label: Text(
                  context.uiText('Chọn nhiều file WAV (1 giọng)'),
                  style: const TextStyle(fontSize: 11),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.textPrimary,
                  side: const BorderSide(color: AppColors.borderStrong),
                  minimumSize: const Size(44, 40),
                ),
              ),
              OutlinedButton.icon(
                key: const Key('voice-clone-pick-folder-btn'),
                onPressed: _isCloning ? null : _importVoicesFromFolderBatch,
                icon: const Icon(Icons.folder_open, size: 16),
                label: Text(
                  context.uiText('Chọn thư mục (nhiều giọng)'),
                  style: const TextStyle(fontSize: 11),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.textPrimary,
                  side: const BorderSide(color: AppColors.borderStrong),
                  minimumSize: const Size(44, 40),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            context.uiText(
              'Chọn nhiều file tạo 1 giọng của cùng người nói. Chọn thư mục quét từng thư mục con thành 1 giọng riêng.',
            ),
            style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
          ),
          const SizedBox(height: 8),

          // ── NÚT TẠO GIỌNG + TIẾN ĐỘ LÔ ──
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _isCloning ? null : _createClonedVoice,
                  icon: _isCloning
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.auto_awesome, size: 16),
                  label: material.Text(
                    _isCloning
                        ? (_batchTotal > 0
                            ? context
                                .uiText(
                                  'Đang tạo giọng {value0}/{value1}: {value2}…',
                                )
                                .replaceAll('{value0}', '$_batchDone')
                                .replaceAll('{value1}', '$_batchTotal')
                                .replaceAll('{value2}', _batchCurrentVoice)
                            : l10n.ttsCloneVoiceCreating)
                        : l10n.ttsCloneVoiceCreate,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: widget.primaryColor,
                    side: BorderSide(color: widget.primaryColor),
                    minimumSize: const Size(44, 44),
                  ),
                ),
              ),
              if (_currentRecordingPath != null && _isRecording) ...[
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: _cancelRecording,
                  icon: const Icon(Icons.cancel, size: 16),
                  label: Text(
                    l10n.commonCancel,
                    style: const TextStyle(fontSize: 11),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.danger,
                    side: const BorderSide(color: AppColors.danger),
                    minimumSize: const Size(44, 44),
                  ),
                ),
              ],
            ],
          ),
          if (_isCloning && _batchTotal > 0)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: LinearProgressIndicator(
                value: _batchDone / _batchTotal,
                color: widget.primaryColor,
              ),
            ),
          if (cloneStatus != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: (cloneIsError ? AppColors.danger : AppColors.success)
                      .withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: (cloneIsError ? AppColors.danger : AppColors.success)
                        .withValues(alpha: 0.4),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          cloneIsError ? Icons.error : Icons.check_circle,
                          size: 14,
                          color:
                              cloneIsError ? AppColors.danger : AppColors.success,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          // The success notice contains a user-provided voice name.
                          child: material.Text(
                            cloneStatus,
                            style: TextStyle(
                              fontSize: 11,
                              color: cloneIsError
                                  ? AppColors.danger
                                  : AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (keptSamplesAfterFailure)
                      Padding(
                        padding: const EdgeInsets.only(top: 4, left: 20),
                        child: Text(
                          context.uiText(
                            'Mẫu thu âm vẫn được giữ nguyên — bạn có thể kiểm tra và bấm Tạo giọng lại.',
                          ),
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 12),

          // ── DANH SÁCH GIỌNG ĐÃ CLONE (MỖI GIỌNG 1 DÒNG RIÊNG) ──
          Text(
            l10n.ttsCloneVoiceVoices,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          if (_loadingVoices)
            const SizedBox(
              height: 60,
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else if (_clonedVoices.isEmpty)
            Text(
              l10n.ttsCloneVoiceNoVoices,
              style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
            )
          else
            Column(
              children: [
                for (final voice in _clonedVoices)
                  _ClonedVoiceTile(
                    key: ValueKey('cloned-voice-row-${voice.id}'),
                    voice: voice,
                    primaryColor: widget.primaryColor,
                    onDelete: _deleteClonedVoice,
                  ),
              ],
            ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _recordingTimer?.cancel();
    _previewPlayerSub?.cancel();
    _samplePreviewPlayer?.dispose();
    _nameController.dispose();
    _audioRecorder.dispose();
    super.dispose();
  }
}

/// Thông tin một giọng đã clone.
class _ClonedVoice {
  final String id;

  /// `cloned_voices/<id>/ref_codes.txt` — dữ liệu giọng do native mã hoá
  /// (PSRC-171; trước 1.29 là `speaker.emb.txt` placeholder).
  final String? refCodesPath;
  final int sampleCount;
  final DateTime createdAt;

  _ClonedVoice({
    required this.id,
    required this.refCodesPath,
    required this.sampleCount,
    required this.createdAt,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _ClonedVoice &&
          id == other.id &&
          refCodesPath == other.refCodesPath &&
          sampleCount == other.sampleCount;

  @override
  int get hashCode => Object.hash(id, refCodesPath, sampleCount);
}

/// Một dòng trong danh sách giọng đã clone (có thể mở rộng để xem các mẫu
/// thành phần trong `cloned_voices/<id>/samples/`).
class _ClonedVoiceTile extends StatefulWidget {
  final _ClonedVoice voice;
  final Color primaryColor;
  final Future<void> Function(_ClonedVoice) onDelete;

  const _ClonedVoiceTile({
    super.key,
    required this.voice,
    required this.primaryColor,
    required this.onDelete,
  });

  @override
  State<_ClonedVoiceTile> createState() => _ClonedVoiceTileState();
}

class _ClonedVoiceTileState extends State<_ClonedVoiceTile> {
  bool _expanded = false;
  List<File>? _sampleFiles;

  Future<void> _toggleExpand() async {
    final next = !_expanded;
    setState(() => _expanded = next);
    if (next && _sampleFiles == null) {
      try {
        final docDir = await getApplicationDocumentsDirectory();
        final samplesDir = Directory(
          p.join(
            docDir.path,
            'vieneu_tts',
            'cloned_voices',
            widget.voice.id,
            'samples',
          ),
        );
        if (await samplesDir.exists()) {
          final files = await samplesDir
              .list(followLinks: false)
              .where((e) => e is File && isVieneuVoiceSampleFile(e.path))
              .cast<File>()
              .toList();
          files.sort((a, b) => p.basename(a.path).compareTo(p.basename(b.path)));
          if (mounted) setState(() => _sampleFiles = files);
        } else {
          if (mounted) setState(() => _sampleFiles = const []);
        }
      } catch (_) {
        if (mounted) setState(() => _sampleFiles = const []);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final voice = widget.voice;
    final embeddingStatus = voice.refCodesPath != null
        ? l10n.ttsCloneVoiceHasEmbedding
        : l10n.ttsCloneVoiceNoEmbedding;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        children: [
          ListTile(
            dense: true,
            onTap: voice.sampleCount > 0 ? _toggleExpand : null,
            // Voice IDs are user content, not presentation strings.
            title: material.Text(
              voice.id,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textPrimary,
              ),
            ),
            subtitle: Text(
              '${l10n.ttsCloneVoiceSamplesCount(voice.sampleCount)} · $embeddingStatus',
              style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (voice.sampleCount > 0)
                  IconButton(
                    icon: Icon(
                      _expanded ? Icons.expand_less : Icons.expand_more,
                      color: AppColors.textSecondary,
                      size: 18,
                    ),
                    tooltip: context.uiText('Chi tiết'),
                    onPressed: _toggleExpand,
                  ),
                IconButton(
                  icon: const Icon(
                    Icons.delete,
                    color: AppColors.danger,
                    size: 18,
                  ),
                  onPressed: () => widget.onDelete(voice),
                  tooltip: l10n.ttsCloneVoiceDelete,
                ),
              ],
            ),
          ),
          if (_expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: _sampleFiles == null
                  ? const SizedBox(
                      height: 20,
                      child: Center(
                        child: CircularProgressIndicator(strokeWidth: 1.5),
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final f in _sampleFiles!)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: material.Text(
                              '• ${p.basename(f.path)} (${(f.lengthSync() / 1024).toStringAsFixed(0)} KB)',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
        ],
      ),
    );
  }
}
