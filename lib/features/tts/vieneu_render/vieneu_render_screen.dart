// lib/features/tts/vieneu_render/vieneu_render_screen.dart
//
// PSRC-VIENEU-RENDER · ADR-0083 — màn "Tạo bản đọc": tạo trước cả văn bản
// thành file nghe + phụ đề theo câu, tự thêm vào tab Nghe, chia sẻ hoặc lưu ra
// thư mục xuất.
//
// PSRC-RENDER-ANY · ADR-0091:
//   * Engine: VieNeu (tiếng Việt, giọng clone) HOẶC Piper (mọi ngôn ngữ có
//     giọng đã cài). Mặc định theo ngôn ngữ của văn bản + lựa chọn lần trước.
//   * Lối vào (không còn "giấu" trong Cài đặt): ngăn «Đọc» của dock tab Đọc,
//     thanh công cụ trên của tab Đọc, chip «Tạo bản đọc» ở tab Nghe (văn bản
//     đang mở hoặc dán văn bản). Cài đặt › VieNeu chỉ còn một liên kết.

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart' as material;
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up_stt/utils/src/ffmpeg_runner.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/files/export_destination_service.dart';
import '../../../core/language/app_language.dart';
import '../engines/piper_tts_engine.dart';
import '../engines/tts_engine.dart';
import '../engines/vieneu_tts_engine.dart';
import '../language_detector.dart';
import '../tts_service.dart';
import '../vieneu_speed_stats.dart';
import '../widgets/vieneu_pack_card.dart';
import 'vieneu_render_keep_alive.dart';
import 'vieneu_render_service.dart';
import 'vieneu_render_timeline.dart';

/// Mở màn "Tạo bản đọc" cho [text]. [title] gợi ý tên file. [text] rỗng ⇒
/// màn cho dán văn bản (lối vào từ tab Nghe khi chưa mở văn bản nào).
Future<void> openVieneuRenderScreen(
  BuildContext context, {
  String text = '',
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

/// Dung lượng file nghe cho người dùng đối chiếu định dạng đã chọn
/// (THƯ-43 §3: báo chất lượng/kích thước khi có). Đơn vị phổ thông.
String _formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

/// Khoá SharedPreferences: engine dùng lần trước ('vieneu' | 'piper').
const String kRenderEnginePrefKey = 'read_render_engine_v1';

/// Engine mặc định cho một văn bản (thuần, để test).
///
/// * Lần trước người dùng chọn engine nào và engine đó vẫn dùng được cho
///   ngôn ngữ này ⇒ giữ.
/// * Văn bản tiếng Việt + VieNeu sẵn sàng ⇒ VieNeu (giọng đẹp nhất cho tiếng
///   Việt — đúng vai "phòng thu").
/// * Còn lại ⇒ Piper nếu có giọng; không có gì ⇒ VieNeu với tiếng Việt, Piper
///   với ngôn ngữ khác (màn sẽ báo cần tải giọng/model).
@visibleForTesting
RenderEngine defaultRenderEngine({
  required String textLanguage,
  required bool vieneuReady,
  required bool piperHasLanguage,
  RenderEngine? previous,
}) {
  final isVietnamese = textLanguage.toLowerCase().startsWith('vi');
  bool usable(RenderEngine e) => e == RenderEngine.vieneu
      ? isVietnamese && vieneuReady
      : piperHasLanguage;
  if (previous != null && usable(previous)) return previous;
  if (isVietnamese && vieneuReady) return RenderEngine.vieneu;
  if (piperHasLanguage) return RenderEngine.piper;
  return isVietnamese ? RenderEngine.vieneu : RenderEngine.piper;
}

/// Ngôn ngữ (ttsLocale) của các giọng Piper, giữ thứ tự xuất hiện, bỏ trùng.
@visibleForTesting
List<String> piperRenderLanguages(List<TtsVoice> voices) {
  final seen = <String>{};
  final out = <String>[];
  for (final voice in voices) {
    final lang = voice.language.trim();
    if (lang.isEmpty || !seen.add(lang)) continue;
    out.add(lang);
  }
  return out;
}

/// Ngôn ngữ Piper khớp nhất với [textLanguage]: trùng locale, rồi trùng mã 2
/// ký tự (trừ `zh` — giản/phồn thể khác chữ), rồi ngôn ngữ đầu tiên.
@visibleForTesting
String? matchPiperRenderLanguage(String textLanguage, List<String> languages) {
  if (languages.isEmpty) return null;
  final want = textLanguage.toLowerCase();
  for (final lang in languages) {
    if (lang.toLowerCase() == want) return lang;
  }
  final short = want.split('-').first;
  if (short != 'zh') {
    for (final lang in languages) {
      if (lang.toLowerCase().split('-').first == short) return lang;
    }
  }
  return null;
}

class VieneuRenderScreen extends StatefulWidget {
  const VieneuRenderScreen({super.key, this.text = '', this.initialTitle});

  final String text;
  final String? initialTitle;

  @override
  State<VieneuRenderScreen> createState() => _VieneuRenderScreenState();
}

class _VieneuRenderScreenState extends State<VieneuRenderScreen> {
  late final TextEditingController _title;
  late final TextEditingController _source;
  final VieneuRenderKeepAlive _keepAlive = VieneuRenderKeepAlive();
  VieneuRenderFormat _format = VieneuRenderFormat.mp3;
  FfmpegCancelToken? _cancel;
  VieneuRenderProgress? _progress;
  VieneuRenderOutput? _output;
  String? _error;
  String? _errorDetail;
  String? _notice;
  bool _addedToListen = false;

  // Engine / giọng (PSRC-RENDER-ANY).
  bool _enginesLoaded = false;
  RenderEngine _engine = RenderEngine.vieneu;
  bool _vieneuReady = false;

  /// Tên giọng VieNeu SẼ dùng (vd. «Hải Đăng») — cùng luật chọn giọng với
  /// lúc tạo (`resolveVoice`), để người dùng không thấy một tên ở Cài đặt mà
  /// nghe ra giọng khác, và không bao giờ thấy id `minh_quan_pro`.
  String? _vieneuVoiceName;
  List<TtsVoice> _piperVoices = const [];
  String? _piperLanguage;
  String? _piperVoice;

  bool get _running => _cancel != null;

  /// Văn bản có từ nơi mở (tab Đọc) — không cho sửa; rỗng ⇒ ô dán văn bản.
  bool get _hasGivenText => widget.text.trim().isNotEmpty;

  String get _text => _hasGivenText ? widget.text.trim() : _source.text.trim();

  RenderVoiceChoice get _choice => _engine == RenderEngine.piper
      ? RenderVoiceChoice.piper(
          language: _piperLanguage ?? 'en-US',
          voiceId: _piperVoice,
        )
      : const RenderVoiceChoice.vieneu();

  /// Cùng cách chia đoạn với lúc tạo (theo dòng + làm sạch) ⇒ số đoạn hiển
  /// thị khớp tiến độ thật.
  List<String> get _chunks => renderChunksFor(
        _text,
        _choice.chunkChars,
        clean: TtsService().cleanSpeechText,
      );

  // TTS-RENDER-REUSE-001 — số đoạn ĐÃ có sẵn (job dở dang / cache tab Đọc).
  RenderReuse? _reuse;
  String? _reuseFor;
  String? _reuseRequested;
  Timer? _reuseTimer;

  String get _reuseKey =>
      '${_engine.name}|${_piperLanguage ?? ''}|${_piperVoice ?? ''}|'
      '${TtsService().cleanSpeechText}|${_text.length}|${_text.hashCode}';

  /// Gọi trong `build`: văn bản/giọng đổi ⇒ kiểm lại (trễ 400 ms để không
  /// quét đĩa theo từng phím gõ). Không `setState` trong build.
  void _scheduleReuseCheck() {
    if (!_enginesLoaded || _running || _text.isEmpty) return;
    final key = _reuseKey;
    if (key == _reuseRequested) return;
    _reuseRequested = key;
    _reuseTimer?.cancel();
    final text = _text;
    final choice = _choice;
    _reuseTimer = Timer(const Duration(milliseconds: 400), () async {
      final reuse = await VieneuRenderService.instance
          .inspectReuse(text: text, voice: choice);
      if (!mounted || _reuseRequested != key) return;
      setState(() {
        _reuse = reuse;
        _reuseFor = key;
      });
    });
  }

  /// Kết quả kiểm còn đúng với văn bản/giọng ĐANG chọn?
  RenderReuse? get _currentReuse => _reuseFor == _reuseKey ? _reuse : null;

  List<String> get _piperLanguages => piperRenderLanguages(_piperVoices);

  List<TtsVoice> get _voicesForLanguage => _piperVoices
      .where((v) => v.language == _piperLanguage)
      .toList(growable: false);

  @override
  void initState() {
    super.initState();
    final initial = widget.initialTitle?.trim();
    _title = TextEditingController(
      text: (initial != null && initial.isNotEmpty)
          ? initial
          : (_hasGivenText ? suggestRenderTitle(widget.text) : ''),
    );
    _source = TextEditingController();
    _source.addListener(_onSourceChanged);
    _loadEngines();
  }

  void _onSourceChanged() {
    if (mounted) setState(() {});
  }

  String _detectLanguage() {
    final text = _text;
    if (text.isEmpty) return 'vi-VN';
    return LanguageDetector.detect(
        text.length > 2000 ? text.substring(0, 2000) : text);
  }

  Future<void> _loadEngines() async {
    var vieneuReady = false;
    var piperVoices = const <TtsVoice>[];
    RenderEngine? previous;
    String? vieneuVoiceName;
    try {
      vieneuReady = await VieneuTtsEngine.instance.isAvailable();
      if (vieneuReady) {
        final persisted = await TtsService().getSelectedVieneuVoiceId();
        vieneuVoiceName =
            (await VieneuTtsEngine.instance.resolveVoice(persisted)).name;
      }
    } catch (_) {}
    try {
      if (await PiperTtsEngine.instance.isAvailable()) {
        piperVoices = await PiperTtsEngine.instance.getAvailableVoices('');
      }
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(kRenderEnginePrefKey);
      for (final e in RenderEngine.values) {
        if (e.name == raw) previous = e;
      }
    } catch (_) {}
    if (!mounted) return;
    final textLanguage = _detectLanguage();
    final languages = piperRenderLanguages(piperVoices);
    final matched = matchPiperRenderLanguage(textLanguage, languages);
    setState(() {
      _enginesLoaded = true;
      _vieneuReady = vieneuReady;
      _vieneuVoiceName = vieneuVoiceName;
      _piperVoices = piperVoices;
      _piperLanguage = matched ?? (languages.isEmpty ? null : languages.first);
      _piperVoice = null;
      _engine = defaultRenderEngine(
        textLanguage: textLanguage,
        vieneuReady: vieneuReady,
        piperHasLanguage: matched != null,
        previous: previous,
      );
    });
  }

  Future<void> _selectEngine(RenderEngine engine) async {
    setState(() => _engine = engine);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(kRenderEnginePrefKey, engine.name);
    } catch (_) {}
  }

  @override
  void dispose() {
    // Rời màn khi đang chạy ⇒ huỷ (các đoạn đã tạo được giữ để làm tiếp).
    _cancel?.cancel();
    _reuseTimer?.cancel();
    _keepAlive.stop();
    _title.dispose();
    _source.removeListener(_onSourceChanged);
    _source.dispose();
    super.dispose();
  }

  String _progressText(BuildContext context, VieneuRenderProgress progress) {
    switch (progress.phase) {
      case VieneuRenderPhase.preparing:
        return context.uiText('Đang khởi động engine đọc…');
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
    final text = _text;
    final title =
        _title.text.trim().isEmpty ? suggestRenderTitle(text) : _title.text.trim();
    await _keepAlive.start(
      title: context.uiText('Tạo bản đọc'),
      text: title,
      cancelLabel: context.uiText('Huỷ'),
      onCancel: () => token.cancel(),
    );
    try {
      final output = await VieneuRenderService.instance.render(
        text: text,
        title: title,
        format: _format,
        voice: _choice,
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
        debugPrint('⚠️ Render → Nghe: $e');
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
      if (mounted) {
        setState(() {
          _cancel = null;
          // Sau khi tạo (xong hoặc huỷ) số đoạn có sẵn đã đổi ⇒ kiểm lại.
          _reuseRequested = null;
        });
      }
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

  Widget _engineSection(BuildContext context) {
    const label = TextStyle(fontSize: 12, color: AppColors.textSecondary);
    const hint = TextStyle(fontSize: 11, color: AppColors.textMuted);
    final languages = _piperLanguages;
    final voices = _voicesForLanguage;
    String languageLabel(String code) =>
        AppLanguageCatalog.maybeFromCode(code)?.pickerLabel ?? code;
    return _section(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.uiText('Giọng tạo bản đọc'), style: label),
          const SizedBox(height: 8),
          SegmentedButton<RenderEngine>(
            key: const Key('render-engine-picker'),
            segments: [
              ButtonSegment(
                value: RenderEngine.vieneu,
                icon: const Icon(Icons.record_voice_over_rounded, size: 16),
                label: Text(context.uiText('VieNeu · Tiếng Việt')),
              ),
              ButtonSegment(
                value: RenderEngine.piper,
                icon: const Icon(Icons.translate_rounded, size: 16),
                label: Text(context.uiText('Piper · Đa ngôn ngữ')),
              ),
            ],
            selected: <RenderEngine>{_engine},
            onSelectionChanged:
                _running ? null : (value) => _selectEngine(value.first),
          ),
          const SizedBox(height: 8),
          if (!_enginesLoaded)
            const LinearProgressIndicator(minHeight: 2)
          else if (_engine == RenderEngine.vieneu) ...[
            Text(
              !_vieneuReady
                  ? context.uiText('VieNeu chưa sẵn sàng trên máy này — cài gói tiếng Việt bên dưới, hoặc chọn Piper.')
                  : _vieneuVoiceName == null
                      ? context.uiText('Giọng VieNeu đang chọn trong Cài đặt. Đẹp và tự nhiên nhất cho tiếng Việt, nhưng tạo chậm trên CPU.')
                      : context
                          .uiText('Giọng: {value0} (đổi trong Cài đặt › VieNeu). Đẹp và tự nhiên nhất cho tiếng Việt, nhưng tạo chậm trên CPU.')
                          .replaceAll('{value0}', _vieneuVoiceName!),
              style: _vieneuReady ? hint : hint.copyWith(color: AppColors.warning),
            ),
            if (!_vieneuReady)
              VieneuPackCard(onInstalled: () async {
                await VieneuTtsEngine.instance.invalidate();
                if (mounted) await _loadEngines();
              }),
            if (_detectLanguage().toLowerCase().split('-').first != 'vi')
              Text(
                context.uiText('Văn bản có vẻ không phải tiếng Việt — VieNeu chỉ đọc tiếng Việt.'),
                style: hint.copyWith(color: AppColors.warning),
              ),
          ] else if (languages.isEmpty)
            Text(
              context.uiText('Chưa có giọng Piper nào — tải giọng trong Cài đặt › Giọng đọc.'),
              style: hint.copyWith(color: AppColors.warning),
            )
          else ...[
            DropdownButtonFormField<String>(
              key: const Key('render-piper-language'),
              initialValue: _piperLanguage,
              isExpanded: true,
              dropdownColor: AppColors.surfaceElevated,
              decoration: InputDecoration(
                labelText: context.uiText('Ngôn ngữ'),
                border: const OutlineInputBorder(),
              ),
              items: [
                for (final code in languages)
                  DropdownMenuItem(
                    value: code,
                    child: material.Text(languageLabel(code),
                        style: const TextStyle(color: AppColors.textPrimary)),
                  ),
              ],
              onChanged: _running
                  ? null
                  : (value) => setState(() {
                        _piperLanguage = value;
                        _piperVoice = null;
                      }),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String?>(
              key: ValueKey<String>('render-piper-voice-$_piperLanguage'),
              initialValue: _piperVoice,
              isExpanded: true,
              dropdownColor: AppColors.surfaceElevated,
              decoration: InputDecoration(
                labelText: context.uiText('Giọng'),
                border: const OutlineInputBorder(),
              ),
              items: [
                DropdownMenuItem<String?>(
                  value: null,
                  child: Text(context.uiText('Giọng mặc định của ngôn ngữ này'),
                      style: const TextStyle(color: AppColors.textPrimary)),
                ),
                for (final voice in voices)
                  DropdownMenuItem<String?>(
                    value: voice.id,
                    child: material.Text(voice.name,
                        style: const TextStyle(color: AppColors.textPrimary)),
                  ),
              ],
              onChanged:
                  _running ? null : (value) => setState(() => _piperVoice = value),
            ),
            const SizedBox(height: 6),
            Text(
              context.uiText('Piper tạo nhanh, chạy offline; mỗi bản đọc dùng một giọng cho cả bài.'),
              style: hint,
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = _text;
    final chunks = _chunks;
    _scheduleReuseCheck();
    final reuse = _currentReuse;
    // Ước lượng theo PHẦN CÒN PHẢI TẠO — đoạn đã có sẵn chỉ cần ghép.
    final estimate = _engine == RenderEngine.vieneu
        ? VieneuSpeedStats.instance
            .estimateSynthesis(reuse?.remainingChars ?? text.length)
        : null;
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
            if (!_hasGivenText) ...[
              _section(
                child: TextField(
                  key: const Key('render-source-text'),
                  controller: _source,
                  enabled: !_running,
                  minLines: 4,
                  maxLines: 10,
                  style: const TextStyle(color: AppColors.textPrimary, fontSize: 14),
                  decoration: InputDecoration(
                    labelText: context.uiText('Văn bản cần tạo bản đọc'),
                    hintText: context.uiText('Dán hoặc gõ văn bản — hoặc mở một văn bản ở tab Đọc rồi bấm Tạo bản đọc.'),
                    border: const OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            _engineSection(context),
            const SizedBox(height: 12),
            _section(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context
                        .uiText('{value0} ký tự · {value1} đoạn')
                        .replaceAll('{value0}', '${text.length}')
                        .replaceAll('{value1}', '${chunks.length}'),
                    style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                  ),
                  if (reuse != null && reuse.ready > 0) ...[
                    const SizedBox(height: 4),
                    Text(
                      reuse.ready >= reuse.total
                          ? context.uiText('Đã có sẵn toàn bộ đoạn — chỉ cần ghép thành file, vài giây là xong.')
                          : context
                              .uiText('Đã có sẵn {value0}/{value1} đoạn — chỉ cần tạo phần còn lại.')
                              .replaceAll('{value0}', '${reuse.ready}')
                              .replaceAll('{value1}', '${reuse.total}'),
                      key: const Key('render-reuse-summary'),
                      style: const TextStyle(fontSize: 12, color: AppColors.jade),
                    ),
                  ],
                  const SizedBox(height: 4),
                  if (_engine == RenderEngine.vieneu &&
                      !(reuse != null && reuse.ready >= reuse.total))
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
                    key: const Key('vieneu-render-format-picker'),
                    segments: const [
                      ButtonSegment(value: VieneuRenderFormat.mp3, label: Text('MP3')),
                      ButtonSegment(value: VieneuRenderFormat.m4a, label: Text('M4A')),
                      ButtonSegment(value: VieneuRenderFormat.wav, label: Text('WAV')),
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
                          ? context.uiText('Đang khởi động engine đọc…')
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
                              .replaceAll('{value1}', '${output.chunkCount}') +
                          (output.audioBytes > 0
                              ? ' · ${_formatBytes(output.audioBytes)}'
                              : ''),
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                    if (output.fallbackNotice != null)
                      Text(
                        context.uiText(output.fallbackNotice!),
                        style: const TextStyle(fontSize: 11, color: AppColors.warning),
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
                      onPressed: chunks.isEmpty || !_enginesLoaded ? null : _start,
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
