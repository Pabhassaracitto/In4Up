// lib/features/tts/engines/vieneu_tts_engine.dart

// VieNeu-TTS v3 Turbo engine (audio.cpp C API, GGUF, on-device, offline) cho
// TtsService (ticket TTS-VIENEU-001).
//
// PSRC-183/184/186 — một nguồn sự thật cho trạng thái model/worker:
//   * `isAvailable()` chỉ trả lời "có file model + lib native", KHÔNG cache
//     một lần `false` thành `true` như bản cũ.
//   * `getAvailableVoices()` chỉ đọc đĩa, KHÔNG nạp model 170 MB để liệt kê
//     giọng (picker Settings không được phép spawn worker).
//   * `init()` + `selectVoice()` dùng chung bản đồ giọng đã quét, nên giọng
//     mẫu đi kèm GGUF VÀ giọng clone đều được nạp đúng file.

import 'dart:io';
import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import './tts_engine.dart';
import '../tts_text_chunker.dart' show kVieneuTtsChunkChars;
import '../vieneu_speed_stats.dart';
import 'package:in4up_stt/tts/vieneu_model_files.dart';
import 'package:in4up_stt/tts/vieneu_sample_normalizer.dart';
import 'package:in4up_stt/tts/vieneu_voice_import.dart';
import 'package:in4up_stt/tts/vieneu_voice_metadata.dart';
import 'package:in4up_stt/tts/vieneu_tts_core.dart';
import 'package:in4up_stt/tts/vieneu_tts_paths.dart';

/// Câu nguồn khi thiếu `sea_g2p.bin` (key dịch 8 locale). Giữ thành hằng số
/// để test `vieneu_g2p_dictionary_test.dart` khoá được câu này, và để engine/
/// UI dùng CÙNG một câu thay vì mỗi nơi một kiểu (PSRC-216).
const String kVieneuMissingG2pNotice =
    'Thiếu từ điển phát âm sea_g2p.bin — tải trong Cài đặt › Giọng đọc';

/// Ảnh chụp ĐĨA của các thư mục giọng (không nạp model).
///
/// Dùng cho mục "Không thấy giọng vừa import?" trong Cài đặt: hiện đúng gốc
/// thư mục, file model, `sea_g2p.bin` và từng thư mục giọng kèm lý do.
class VieneuVoicesDiagnostics {
  const VieneuVoicesDiagnostics({
    required this.root,
    required this.modelPath,
    required this.hasPhonemeDictionary,
    required this.preset,
    required this.cloned,
    required this.presetsDirExists,
    this.builtin = const [],
  });

  final String root;
  final String? modelPath;
  /// `sea_g2p.bin` có cạnh model không (lười tính — Future để không chặn
  /// việc dựng ảnh chụp).
  final Future<bool> hasPhonemeDictionary;
  final List<VieneuVoiceFolderDiagnosis> preset;
  final List<VieneuVoiceFolderDiagnosis> cloned;
  final List<VieneuVoiceFolderDiagnosis> builtin;
  final bool presetsDirExists;

  int get usableCount =>
      preset.where((d) => d.status == VieneuVoiceFolderStatus.usable).length +
      cloned.where((d) => d.status == VieneuVoiceFolderStatus.usable).length;
}

/// Ảnh chụp "engine có chạy được không, thiếu gì" — KHÔNG nạp model.
///
/// PSRC-216: thay cho chuỗi try/catch rải rác, mọi nơi (UI, TtsService, voice
/// clone) hỏi CÙNG một hàm [VieneuTtsEngine.probe] và nhận đúng một lý do.
class VieneuEngineProbe {
  const VieneuEngineProbe({
    required this.blocker,
    this.modelPath,
    this.variant,
    this.modelProblem,
    this.modelBytes = 0,
    this.nativeIssue,
    this.nativeIssueDetail,
  });

  /// `null` = đủ 3 mảnh, engine nạp được.
  final VieneuEngineBlocker? blocker;
  final String? modelPath;
  final VieneuModelVariant? variant;
  final VieneuModelFileProblem? modelProblem;
  final int modelBytes;

  /// THƯ-32: khi [blocker] là do thư viện native không nạp được, đây là
  /// lớp lỗi đã phân loại (thiếu file / phụ thuộc / kiến trúc / export) —
  /// `null` ở các blocker khác hoặc khi dò chưa chạy.
  final VieneuNativeLibraryIssue? nativeIssue;

  /// Câu chi tiết thuần cho [nativeIssue] (hiển thị kèm nhãn "Lỗi:" —
  /// cùng kênh với lỗi native nguyên văn, không qua khóa i18n).
  final String? nativeIssueDetail;

  bool get ready => blocker == null;

  /// Câu nguồn cho UI (rỗng khi sẵn sàng).
  String get message => blocker == null
      ? ''
      : vieneuEngineBlockerMessage(
          blocker!,
          engineShipsOnPlatform: VieneuTtsCore.engineShipsOnThisPlatform,
        );
}

/// Đường dẫn dữ liệu của một giọng đã quét được từ đĩa.
class _VoiceFiles {
  final String id;
  final String name;
  final String origin;
  final String refCodesPath;
  final String? speakerEmbeddingPath;

  /// Mẫu WAV của giọng (gói giọng upstream có `<Tên>.wav`): chưa có mã thì
  /// engine mã hoá mẫu MỘT LẦN rồi ghi `ref_codes.txt` cạnh mẫu.
  final String? samplePath;

  /// Metadata của catalog (THƯ-45) — `null` với giọng người dùng import/clone
  /// hoặc khi catalog không có giọng này. UI đọc `null` = «chưa có thông tin».
  final VieneuVoiceInfo? metadata;

  const _VoiceFiles({
    required this.id,
    required this.name,
    required this.origin,
    required this.refCodesPath,
    this.speakerEmbeddingPath,
    this.samplePath,
    this.metadata,
  });

  _VoiceFiles withRefCodes(String path) => _VoiceFiles(
        id: id,
        name: name,
        origin: origin,
        refCodesPath: path,
        speakerEmbeddingPath: speakerEmbeddingPath,
        samplePath: samplePath,
        metadata: metadata,
      );
}

/// VieNeu-TTS v3 Turbo neural TTS chạy hoàn toàn on-device (CPU, audio.cpp
/// GGUF). Không cần mạng, không cần Python runtime.
class VieneuTtsEngine implements TtsEngine {
  VieneuTtsEngine._();
  static final VieneuTtsEngine instance = VieneuTtsEngine._();

  final VieneuTtsCore _core = VieneuTtsCore.instance;

  VieneuModelVariant _modelVariant = VieneuModelVariant.q8_0;
  String? _modelPath;
  String? _voicesDir;
  String? _clonedVoicesDir;
  String? _selectedVoiceId;
  /// Giọng thực sự đang được worker native dùng (khác với giọng UI chọn).
  String? _workerVoiceId;
  bool _initialized = false;
  /// Vì sao engine CHƯA dùng được (null = không có trở ngại). UI/TtsService
  /// cần câu đúng sự thật thay vì luôn nói "chưa import model .gguf" — từ
  /// 1.29 thiếu `sea_g2p.bin` cũng là một lý do chặn.
  String? _blockingReason;
  Future<void>? _initFuture;
  final Map<String, _VoiceFiles> _voiceIndex = <String, _VoiceFiles>{};

  @override
  String get name => 'VieNeu-TTS (native)';

  @override
  String get id => 'vieneu_tts';

  @override
  // PSRC-VIENEU-SPEED: ~một câu mỗi lượt để tiếng đầu tiên đến sau một câu và
  // TtsService chuẩn bị sẵn đoạn kế trong lúc đoạn này phát (trước đây 3000
  // ⇒ cả đoạn văn một lượt, phải chờ tổng hợp xong toàn bộ).
  int get maxCharsPerRequest => kVieneuTtsChunkChars;

  @override
  List<String> get supportedLanguages => const ['vi-VN'];

  /// Worker đã nạp model xong VÀ còn sống. UI dùng getter này để hiện
  /// trạng thái "engine" tách biệt với trạng thái "đã import model"
  /// (PSRC-183: hai badge không được mâu thuẫn nhau).
  bool get isInitialized => _initialized && _core.isInitialized;

  /// Model ưu tiên (biến thể đang chọn); nếu file biến thể đó chưa có nhưng
  /// biến thể khác đã import thì dùng biến thể có thật — picker không còn
  /// báo "Chưa import model" trong khi model Q8_0 đã sẵn sàng.
  Future<String?> _resolveModelPath() async {
    final preferred = await VieneuTtsCore.modelPathFor(_modelVariant);
    if (preferred != null) return preferred;
    for (final variant in VieneuModelVariant.values) {
      final path = await VieneuTtsCore.modelPathFor(variant);
      if (path != null) {
        _modelVariant = variant;
        return path;
      }
    }
    return null;
  }

  Future<void> _rememberPaths(String modelPath) {
    _modelPath = modelPath;
    _voicesDir = p.join(p.dirname(modelPath), 'voices');
    _clonedVoicesDir = p.join(p.dirname(modelPath), 'cloned_voices');
    return Future<void>.value();
  }

  /// Thư mục gốc chứa `voices/` + `cloned_voices/`. Vẫn trả về được khi
  /// chưa import GGUF ⇒ giọng mẫu import từ thư mục vẫn hiển thị (PSRC-186).
  Future<String> _voicesRoot() async {
    final model = await _resolveModelPath();
    if (model != null) {
      await _rememberPaths(model);
      return p.dirname(model);
    }
    final dir = await getApplicationDocumentsDirectory();
    final root = p.join(dir.path, 'vieneu_tts');
    _modelPath = null;
    _voicesDir = p.join(root, 'voices');
    _clonedVoicesDir = p.join(root, 'cloned_voices');
    return root;
  }

  /// Câu giải thích vì sao engine chưa sẵn sàng (null = không có trở ngại).
  String? get blockingReason => _blockingReason;

  /// Từ điển phát âm SEA-G2P đã có cạnh model chưa?
  ///
  /// Model chỉ nhận **phoneme**, không nhận chữ thô: thiếu `sea_g2p.bin` thì
  /// audio.cpp ném lỗi ngay khi nạp — sau khi đã tốn ~170 MB RAM. Hàm này để
  /// chặn TRƯỚC và để UI nói đúng lý do (lane L6, ADR-0028).
  Future<bool> hasPhonemeDictionary() async {
    final model = await _resolveModelPath();
    final String dir;
    if (model != null) {
      dir = p.dirname(model);
    } else {
      final base = await getApplicationDocumentsDirectory();
      dir = p.join(base.path, 'vieneu_tts');
    }
    return _dictionaryExistsIn(dir);
  }

  /// Từ điển phát âm có nằm cạnh MỘT model cụ thể không (dùng cho [probe]).
  Future<bool> hasPhonemeDictionaryNextTo(String modelPath) =>
      _dictionaryExistsIn(p.dirname(modelPath));

  Future<bool> _dictionaryExistsIn(String dir) async {
    try {
      return await File(vieneuG2pDictionaryPath(dir)).exists();
    } catch (e) {
      debugPrint('⚠️ VieNeu-TTS: không kiểm được từ điển phát âm: $e');
      return false;
    }
  }

  /// Vì sao engine CHƯA chạy được, hoặc `ready` khi đủ 3 mảnh.
  ///
  /// PSRC-216: một chỗ duy nhất trả lời câu "thiếu gì?" cho UI ("Khởi tạo
  /// engine"), cho `TtsService` (import ⇒ engine sẵn sàng chưa — PSRC-215) và
  /// cho voice clone (PSRC-218). Không nạp model, không spawn worker.
  ///
  /// Thứ tự kiểm khớp [firstVieneuEngineBlocker] và [_initOnce]:
  /// model → file model dùng được → thư viện native → `sea_g2p.bin`.
  Future<VieneuEngineProbe> probe({VieneuModelVariant? modelVariant}) async {
    final requested = modelVariant ?? _modelVariant;
    var variant = requested;
    var model = await VieneuTtsCore.modelPathFor(requested);
    if (model == null) {
      for (final candidate in VieneuModelVariant.values) {
        final path = await VieneuTtsCore.modelPathFor(candidate);
        if (path != null) {
          model = path;
          variant = candidate;
          break;
        }
      }
    }
    if (model == null) {
      return const VieneuEngineProbe(blocker: VieneuEngineBlocker.noModel);
    }

    final report = await inspectVieneuModelOnDisk(model);
    final nativeBundled = await VieneuTtsCore.isNativeLibraryAvailable();
    final dictionary = await hasPhonemeDictionaryNextTo(model);
    final blocker = firstVieneuEngineBlocker(
      hasModel: true,
      nativeLibrary: nativeBundled,
      phonemeDictionary: dictionary,
      modelProblem: report.problem,
    );
    return VieneuEngineProbe(
      blocker: blocker,
      modelPath: model,
      variant: variant,
      modelProblem: report.problem,
      modelBytes: report.bytes,
      // THƯ-32: đính kèm lớp lỗi nạp thư viện đã phân loại (nếu dò thất
      // bại) — UI/log nói được thiếu file hay thiếu phụ thuộc hay sai kiến
      // trúc thay vì mỗi thứ một câu chung.
      nativeIssue:
          nativeBundled ? null : VieneuTtsCore.nativeLibraryIssue,
      nativeIssueDetail: nativeBundled
          ? null
          : VieneuTtsCore.nativeLibraryIssueDetail,
    );
  }

  /// Lỗi native NGUYÊN VĂN của lần init gần nhất (null nếu không có). UI hiện
  /// câu này thay vì câu chung "kiểm tra file gguf và thư viện native" —
  /// PSRC-216 yêu cầu "báo rõ file thiếu".
  String? get lastInitError => _lastInitError;
  String? _lastInitError;

  /// Có thể dùng ngay bây giờ? (lib native + ít nhất một file .gguf)
  ///
  /// Không yêu cầu worker đã init: model import xong là "available"; việc nạp
  /// 170 MB diễn ra lazy khi synthesize / bấm "Khởi tạo engine".
  @override
  Future<bool> isAvailable() async {
    final model = await _resolveModelPath();
    if (model == null) {
      _modelPath = null;
      _voicesDir = null;
      _clonedVoicesDir = null;
      _initialized = false;
      _blockingReason = 'Chưa import model VieNeu-TTS (.gguf)';
      return false;
    }
    await _rememberPaths(model);
    // Bản cũ cache `_modelResolved = true` ngay cả khi lib native thiếu,
    // rồi lần gọi SAU trả true ⇒ trạng thái engine/model không nhất quán.
    return VieneuTtsCore.isNativeLibraryAvailable();
  }

  Future<Map<String, String>> _readManifest(Directory voicesDir) async {
    final manifest = File(p.join(voicesDir.path, 'manifest.json'));
    if (!await manifest.exists()) return <String, String>{};
    try {
      return parseVieneuVoiceNames(await manifest.readAsString());
    } catch (_) {
      return <String, String>{};
    }
  }

  Future<String>? _presetAsset;
  final Map<String, Future<void>> _presetInstalls = {};

  /// Catalog metadata của gói giọng đóng sẵn (THƯ-45). Nạp MỘT lần cho cả
  /// quá trình sống của engine: asset ~180 KB, `jsonDecode` toàn bộ mỗi lần mở
  /// danh sách giọng là phí vô ích (mở Cài đặt nhiều lần trong một phiên).
  Future<VieneuVoiceCatalog>? _voiceCatalogFuture;

  /// Catalog giọng Turbo kèm giới tính / miền / phong cách / featured / alias.
  ///
  /// Đây là **nguồn duy nhất có thẩm quyền** về metadata giọng đóng sẵn: quy
  /// tắc ID lưu trữ (`minh_quan_pro`, `preset_<tên>`) cũng nằm trong
  /// [VieneuVoiceCatalog] nên chỗ cài preset và chỗ quét đĩa không thể lệch
  /// nhau. Asset hỏng ⇒ catalog rỗng, danh sách giọng trên máy vẫn hiện.
  Future<VieneuVoiceCatalog> _voiceCatalog() {
    return _voiceCatalogFuture ??= () async {
      try {
        final text = await (_presetAsset ??= rootBundle
            .loadString(VieneuVoiceProfile.turboV3.assetPath!));
        final catalog = VieneuVoiceCatalog.tryParse(
          text,
          profile: VieneuVoiceProfile.turboV3,
        );
        if (catalog == null) {
          debugPrint('⚠️ VieNeu: catalog giọng hỏng — hiện giọng không kèm '
              'thông tin giới tính/miền/phong cách');
          return VieneuVoiceCatalog.empty(VieneuVoiceProfile.turboV3);
        }
        return catalog;
      } catch (e) {
        debugPrint('⚠️ VieNeu: không đọc được catalog giọng: $e');
        return VieneuVoiceCatalog.empty(VieneuVoiceProfile.turboV3);
      }
    }();
  }

  Future<void> _installPresets(String root) async {
    final existing = _presetInstalls[root];
    if (existing != null) return existing;
    final future = _installPresetsOnce(root);
    _presetInstalls[root] = future;
    try {
      await future;
    } catch (_) {
      _presetInstalls.remove(root);
      rethrow;
    }
  }

  Future<void> _installPresetsOnce(String root) async {
    final text = await (_presetAsset ??= rootBundle
        .loadString(VieneuVoiceProfile.turboV3.assetPath!));
    final catalog = await _voiceCatalog();
    // Catalog hỏng ⇒ vẫn phải biết ĐÂU là giọng mặc định, nếu không giọng mặc
    // định sẽ bị cài dưới ID mới (`preset_Hải Đăng`) và lựa chọn đã lưu của
    // người dùng (`minh_quan_pro`) biến mất.
    String? defaultName = catalog.defaultVoiceName;
    if (defaultName == null) {
      try {
        final decoded = jsonDecode(text);
        if (decoded is Map) {
          final raw = decoded['default_voice'];
          if (raw is String && raw.trim().isNotEmpty) {
            defaultName = raw.trim();
          }
        }
      } catch (_) {
        // Asset hỏng hoàn toàn: giữ quy tắc cũ với ID đã sanitize.
      }
    }
    final names = <String, String>{};
    final target = Directory(p.join(root, '_builtin_voices'));
    for (final preset in parseVieneuPresets(text)) {
      // ID lưu trữ lấy từ catalog ⇒ cùng một quy tắc với chỗ quét đĩa và với
      // lựa chọn đã lưu của người dùng cũ. Catalog hỏng thì giữ đúng quy tắc
      // cũ (không đổi ID = không mất giọng đã chọn).
      final info = catalog.byName(preset.name);
      final id = info?.storageId ??
          (preset.name == defaultName
              ? VieneuTtsCore.defaultVoiceId
              : 'preset_${preset.id}');
      names[id] = preset.name;
      await writeVieneuImportVoice(preset, Directory(p.join(target.path, id)));
    }
    await File(p.join(target.path, 'manifest.json'))
        .writeAsString(jsonEncode({'voices': names}), flush: true);
  }

  Future<void> _scanVoiceDirectory(
    Directory parent,
    Map<String, _VoiceFiles> index,
    Map<String, String> names, {
    required String origin,
    VieneuVoiceCatalog? catalog,
  }) async {
    if (!await parent.exists()) return;
    await for (final entity in parent.list()) {
      if (entity is! Directory) continue;
      final voiceId = p.basename(entity.path);
      if (await File(p.join(entity.path, '.vieneu_split')).exists()) continue;
      if (voiceId.startsWith('_') ||
          voiceId == vieneuTempSamplesDirName ||
          index.containsKey(voiceId)) {
        continue;
      }
      // Một nguồn sự thật cho "thư mục này có dữ liệu giọng không": nhận theo
      // tên chuẩn (ref_codes.txt/.bin, speaker.emb.txt) RỒI theo nội dung.
      // Mirror cộng đồng đặt tên file khác gói gốc (codes.txt, embedding.txt…)
      // ⇒ trước đây import báo thành công nhưng giọng KHÔNG hiện trong danh
      // sách; nay nhận ra bằng nội dung và truyền thẳng đường dẫn xuống native
      // (audio.cpp không quan tâm tên file).
      //
      // PSRC-249 — dùng `isVoice` (kể cả giọng CHỈ có mẫu WAV), KHÔNG dùng
      // `usable`. Trước 1.29 giọng wav-only bị import (vì
      // `folderHasVieneuVoiceData` dùng `isVoice`) nhưng KHÔNG bao giờ liệt
      // kê ở đây ⇒ người dùng import xong vẫn không thấy giọng trong danh
      // sách chọn, và `_materializeSample` không bao giờ chạy vì giọng không
      // có trong `_voiceIndex`. Giọng wav-only được mã hoá thành
      // `ref_codes.txt` ngay lần `selectVoice` đầu tiên (xem
      // `_materializeSample`), nên phải hiện ra để người dùng chọn được.
      final resolved = await resolveVieneuVoiceFiles(entity);
      if (!resolved.isVoice) continue;
      final displayName = vieneuVoiceDisplayName(voiceId, names: names);
      if (resolved.resolvedByContent) {
        debugPrint('ℹ️ VieNeu: giọng "$voiceId" nhận theo nội dung '
            '(ref=${resolved.refCodesPath == null ? '-' : p.basename(resolved.refCodesPath!)}, '
            'emb=${resolved.speakerEmbeddingPath == null ? '-' : p.basename(resolved.speakerEmbeddingPath!)})');
      }
      index[voiceId] = _VoiceFiles(
        id: voiceId,
        name: displayName,
        origin: origin,
        refCodesPath: resolved.refCodesPath ?? '',
        speakerEmbeddingPath: resolved.speakerEmbeddingPath,
        samplePath: resolved.samplePath,
        // THƯ-45: chỉ giọng ĐÓNG SẴN mới nhận metadata của gói giọng, và chỉ
        // khi tên hiển thị không mâu thuẫn với tên canonical. Giọng người dùng
        // import/clone trùng tên/trùng thư mục presets KHÔNG được gán giới
        // tính/miền/phong cách của presets — dữ liệu người dùng là của người
        // dùng, tự phân loại sai còn tệ hơn «chưa có thông tin».
        metadata: vieneuCatalogMetadataFor(
          catalog: catalog,
          voiceId: voiceId,
          origin: origin,
          storedName: displayName,
        ),
      );
    }
  }

  /// Giọng preset (voices/) + giọng đã clone (cloned_voices/).
  ///
  /// KHÔNG gọi `_core.init()` ở đây: Settings chỉ cần đọc đĩa, không nạp
  /// model 170 MB (nguyên nhân văng app / timeout khi mở cài đặt — PSRC-187).
  /// Placeholder `ref_codes.txt` chỉ chứa comment bị bỏ qua (PSRC-186/187).
  @override
  Future<List<TtsVoice>> getAvailableVoices(String language) async {
    if (!language.startsWith('vi')) return <TtsVoice>[];
    final root = await _voicesRoot();
    final voicesDir = Directory(p.join(root, 'voices'));
    final clonedDir = Directory(p.join(root, 'cloned_voices'));
    final index = <String, _VoiceFiles>{};
    await _installPresets(root);
    await splitLegacyVieneuVoices(voicesDir);
    // THƯ-45: metadata (giới tính/miền/phong cách) của giọng đóng sẵn. Chỉ đọc
    // asset, KHÔNG nạp model, không gọi native.
    final catalog = await _voiceCatalog();
    final builtinDir = Directory(p.join(root, '_builtin_voices'));
    await _scanVoiceDirectory(
      builtinDir, index, await _readManifest(builtinDir),
      origin: 'preset', catalog: catalog,
    );

    await _scanVoiceDirectory(
      voicesDir,
      index,
      await _readManifest(voicesDir),
      origin: 'preset',
      catalog: catalog,
    );
    await _scanVoiceDirectory(
      clonedDir,
      index,
      const <String, String>{},
      origin: 'cloned',
      // Giọng clone của người dùng KHÔNG có metadata catalog (xem
      // `_scanVoiceDirectory`: chỉ `origin == 'preset'` mới nhận).
      catalog: catalog,
    );

    _voiceIndex
      ..clear()
      ..addAll(index);
    final sorted = index.values.toList()
      ..sort((a, b) {
        final aDefault = a.id == VieneuTtsCore.defaultVoiceId ? 0 : 1;
        final bDefault = b.id == VieneuTtsCore.defaultVoiceId ? 0 : 1;
        final rank = aDefault.compareTo(bDefault);
        return rank != 0 ? rank : a.id.compareTo(b.id);
      });
    return sorted.map(_toTtsVoice).toList();
  }

  /// Chuyển một giọng đã quét thành [TtsVoice] kèm metadata có nguồn.
  ///
  /// `null`/`unknown` ở đây là THÔNG TIN THẬT («nguồn không khai»), không phải
  /// chỗ trống để UI lấp bằng suy đoán.
  TtsVoice _toTtsVoice(_VoiceFiles files) {
    final meta = files.metadata;
    return TtsVoice(
      id: files.id,
      name: files.name,
      language: 'vi-VN',
      gender: meta?.gender.id ?? 'unknown',
      engine: id,
      isNeural: true,
      origin: files.origin,
      region: _knownRegion(meta?.region),
      style: _knownStyle(meta?.style),
      voiceProfile: meta?.profile.id,
      featured: meta?.featured,
    );
  }

  static String? _knownRegion(VieneuVoiceRegion? region) => switch (region) {
        null || VieneuVoiceRegion.unknown => null,
        final value => value.id,
      };

  static String? _knownStyle(VieneuVoiceStyle? style) => switch (style) {
        null || VieneuVoiceStyle.unknown => null,
        final value => value.id,
      };

  /// Resolve against files on disk without loading the native worker.
  Future<String> resolveVoiceId(String? preferred) async =>
      (await resolveVoice(preferred)).id;

  /// Giọng SẼ được dùng (cùng luật với [resolveVoiceId]) kèm TÊN hiển thị —
  /// để UI ghi «Hải Đăng» chứ không phải id lưu trữ `minh_quan_pro`. Chỉ đọc
  /// đĩa, không nạp model.
  Future<TtsVoice> resolveVoice(String? preferred) async {
    final voices = await getAvailableVoices('vi-VN');
    final id = resolveVieneuVoiceId(
      voices.map((voice) => voice.id),
      preferred: preferred,
      defaultId: VieneuTtsCore.defaultVoiceId,
    );
    for (final voice in voices) {
      if (voice.id == id) return voice;
    }
    // Giọng đã lưu không còn trong danh sách quét được (thiếu thư mục): vẫn
    // trả về đúng TÊN hiển thị và metadata của catalog nếu catalog có giọng
    // này — không hiện id lưu trữ ra UI.
    final catalog = await _voiceCatalog();
    final meta = catalog.byStorageId(id);
    return TtsVoice(
      id: id,
      name: meta?.name ?? vieneuVoiceDisplayName(id),
      language: 'vi-VN',
      gender: meta?.gender.id ?? 'unknown',
      engine: this.id,
      isNeural: true,
      origin: 'preset',
      region: _knownRegion(meta?.region),
      style: _knownStyle(meta?.style),
      voiceProfile: meta?.profile.id,
      featured: meta?.featured,
    );
  }

  /// Ảnh chụp đĩa để trả lời "tôi đã import giọng mà sao không thấy".
  ///
  /// Chỉ đọc đĩa (không nạp model): gốc thư mục, file model, `sea_g2p.bin`, và
  /// từng thư mục giọng kèm lý do dùng được/không. UI hiện nguyên văn — nhờ
  /// vậy người dùng không phải đoán, còn agent thì có dữ liệu thật thay vì
  /// phải hỏi lại.
  Future<VieneuVoicesDiagnostics> diagnoseVoices() async {
    final root = await _voicesRoot();
    final presetDir = Directory(p.join(root, 'voices'));
    final clonedDir = Directory(p.join(root, 'cloned_voices'));
    return VieneuVoicesDiagnostics(
      root: root,
      builtin: await diagnoseVieneuVoiceFolders(Directory(p.join(root, '_builtin_voices'))),
      modelPath: _modelPath,
      hasPhonemeDictionary: _dictionaryExistsIn(root),
      preset: await diagnoseVieneuVoiceFolders(presetDir),
      cloned: await diagnoseVieneuVoiceFolders(clonedDir),
      presetsDirExists: await presetDir.exists(),
    );
  }

  /// Giọng lấy từ manifest nhưng KHÔNG có thư mục dữ liệu — thường là dấu
  /// hiệu người dùng chỉ copy `voices/manifest.json` mà bỏ quên thư mục con.
  Future<List<String>> manifestOnlyVoiceIds() async {
    final root = await _voicesRoot();
    final voicesDir = Directory(p.join(root, 'voices'));
    final names = await _readManifest(voicesDir);
    if (names.isEmpty) return const <String>[];
    final index = <String, _VoiceFiles>{};
    await _scanVoiceDirectory(voicesDir, index, names, origin: 'preset');
    return names.keys.where((id) => !index.containsKey(id)).toList();
  }

  /// Khởi tạo worker (nạp model vào native isolate). Gọi từ TtsService trước
  /// lần synthesize đầu tiên; thất bại thì engine remains unavailable và
  /// TtsService fallback bình thường.
  Future<void> init({String? voiceId, VieneuModelVariant? modelVariant}) {
    final requestedVariant = modelVariant ?? _modelVariant;
    final requestedVoice =
        voiceId ?? _selectedVoiceId ?? VieneuTtsCore.defaultVoiceId;
    final inFlight = _initFuture;
    if (inFlight != null) {
      return inFlight.catchError((_) {}).then((_) => init(
            voiceId: requestedVoice,
            modelVariant: requestedVariant,
          ));
    }
    final future = _initOnce(
      voiceId: requestedVoice,
      modelVariant: requestedVariant,
    );
    _initFuture = future;
    future.whenComplete(() {
      if (identical(_initFuture, future)) _initFuture = null;
    });
    return future;
  }

  Future<void> _initOnce({
    required String voiceId,
    required VieneuModelVariant modelVariant,
  }) async {
    final changedVariant = modelVariant != _modelVariant;
    _modelVariant = modelVariant;
    if (changedVariant) {
      _modelPath = null;
      _voicesDir = null;
      _clonedVoicesDir = null;
      _initialized = false;
      _workerVoiceId = null;
    }
    _lastInitError = null;
    // PSRC-249 — rớt về biến thể CÓ FILE THẬT khi biến thể được yêu cầu chưa
    // có file (giống `probe()` và `isAvailable()`). Trước 1.29 `_initOnce`
    // chỉ hỏi đúng `modelVariant` trong khi `isAvailable()`/`probe()` rớt về
    // biến thể khác ⇒ prefs ghi bf16 nhưng đĩa chỉ có q8_0 thì
    // `isAvailable()` trả true, `_trySpeakVieneu` tưởng engine sẵn sàng rồi
    // rơi về Piper mà không có lý do nào hiện ra. Đồng bộ `_modelVariant`
    // về biến thể thật để `synthesize()` dùng đúng file.
    var model = await VieneuTtsCore.modelPathFor(modelVariant);
    if (model == null) {
      for (final candidate in VieneuModelVariant.values) {
        if (candidate == modelVariant) continue;
        model = await VieneuTtsCore.modelPathFor(candidate);
        if (model != null) {
          _modelVariant = candidate;
          break;
        }
      }
    }
    if (model == null) {
      _initialized = false;
      _workerVoiceId = null;
      // PSRC-216: MỌI nhánh thoát phải để lại lý do. Trước 1.29 nhánh này
      // `return` im lặng ⇒ UI hiện lý do CŨ (hoặc câu chung vô nghĩa).
      _blockingReason =
          vieneuEngineBlockerMessage(VieneuEngineBlocker.noModel);
      if (_core.isInitialized) await _core.dispose();
      return;
    }
    await _rememberPaths(model);

    // PSRC-187 (audit 1.27.0): bản cài KHÔNG có thư viện native thì dừng ở
    // đây — không quét thư mục giọng và không gọi `_core.init` ở mỗi câu đọc;
    // `TtsService` chuyển sang engine kế tiếp. (`VieneuTtsCore.init` cũng tự
    // chặn trước khi spawn worker; kết quả dò thư viện được nhớ nên phép hỏi
    // này không tốn gì.)
    if (!await VieneuTtsCore.isNativeLibraryAvailable()) {
      _initialized = false;
      _workerVoiceId = null;
      _blockingReason = vieneuEngineBlockerMessage(
        VieneuEngineBlocker.noNativeLibrary,
        engineShipsOnPlatform: VieneuTtsCore.engineShipsOnThisPlatform,
      );
      // THƯ-32: giữ chi tiết đã phân loại (thiếu file / phụ thuộc / kiến
      // trúc) — cùng kênh với lỗi native nguyên văn (`lastInitError`) để
      // TtsService fallback, log và UI «Khởi tạo» nêu đúng nguyên nhân.
      _lastInitError = VieneuTtsCore.nativeLibraryIssueDetail;
      return;
    }

    // PSRC-216: file model có THẬT SỰ dùng được không (đuôi, dung lượng, chữ
    // ký GGUF)? Trước 1.29 bước này không tồn tại ⇒ người dùng import một file
    // hỏng/tải hụt, engine trả về lỗi native khó hiểu ở tận audio.cpp. Kiểm ở
    // đây rẻ (đọc 4 byte) và nói được đúng việc cần làm.
    final modelReport = await inspectVieneuModelOnDisk(model);
    if (!modelReport.ok) {
      _initialized = false;
      _workerVoiceId = null;
      _blockingReason =
          vieneuModelFileProblemMessage(modelReport.problem!);
      debugPrint('⚠️ VieNeu-TTS: model không dùng được '
          '(${modelReport.problem!.name}, ${modelReport.bytes} byte): $model');
      if (_core.isInitialized) await _core.dispose();
      return;
    }

    // Lane L6 / ADR-0028: thiếu `sea_g2p.bin` thì model KHÔNG đọc được câu
    // nào (audio.cpp ném lỗi ở bước nạp, sau khi đã cấp ~170 MB). Chặn trước
    // và ghi lý do để UI/TtsService nói đúng sự thật.
    if (!await hasPhonemeDictionary()) {
      _initialized = false;
      _workerVoiceId = null;
      _blockingReason =
          vieneuEngineBlockerMessage(VieneuEngineBlocker.noPhonemeDictionary);
      debugPrint('⚠️ VieNeu-TTS: thiếu ${vieneuG2pDictFileName} cạnh model');
      if (_core.isInitialized) await _core.dispose();
      return;
    }

    // Bản đồ giọng phải được quét TRƯỚC khi init để worker nhận đúng
    // ref_codes/speaker.emb của giọng mẫu hoặc giọng clone.
    voiceId = await resolveVoiceId(voiceId);
    final files = _voiceIndex[voiceId];

    try {
      await _core.init(
        modelPath: model,
        voiceId: voiceId,
        refCodesFile: (files?.refCodesPath.isNotEmpty ?? false)
            ? files!.refCodesPath
            : null,
        speakerEmbeddingFile: files?.speakerEmbeddingPath,
        clonedVoicesDir: _clonedVoicesDir,
      );
      _initialized = _core.isInitialized;
      if (_initialized) {
        _blockingReason = null;
        _lastInitError = null;
        _selectedVoiceId = voiceId;
        // Worker có thể đã init từ trước với giọng khác ⇒ áp lại giọng đang
        // chọn, tránh "UI chọn giọng A nhưng native đọc giọng B".
        await selectVoice(voiceId);
      } else {
        // Native trả "ok" nhưng worker vẫn chưa sẵn sàng — hiếm, nhưng im
        // lặng ở đây là đúng kiểu "khởi tạo không được mà không nói vì sao".
        _blockingReason =
            vieneuEngineBlockerMessage(VieneuEngineBlocker.engineLoadFailed);
      }
    } catch (e) {
      // PSRC-216: giữ NGUYÊN VĂN lỗi native để UI/log nói đúng việc cần làm
      // thay vì câu chung "kiểm tra file gguf và thư viện native".
      //
      // PSRC-171: lỗi nạp model phải được PHÂN LOẠI. Trước đây nhánh này để
      // `_blockingReason = null` ⇒ UI rơi về câu chung "Không thể tạo giọng.
      // Hãy kiểm tra mô hình TTS và mẫu thu âm", đổ lỗi cả cho mẫu thu âm
      // trong khi nguyên nhân thật là thiếu model spec của engine.
      debugPrint('⚠️ VieNeu-TTS init error: $e');
      _initialized = false;
      _workerVoiceId = null;
      _lastInitError = e.toString();
      if (e is VieneuEngineNotReadyException) {
        _blockingReason = e.message;
      } else {
        final blocker = classifyVieneuNativeLoadError(_lastInitError!);
        _blockingReason = vieneuEngineBlockerMessage(
          blocker,
          engineShipsOnPlatform: VieneuTtsCore.engineShipsOnThisPlatform,
        );
      }
    }
  }

  /// Mã hoá MẪU WAV của một giọng thành `ref_codes.txt` (một lần duy nhất).
  ///
  /// Gói giọng của upstream (và các mirror) đóng gói `<Tên>.pt` + `<Tên>.txt`
  /// + `<Tên>.wav`. Ba file đó **không** phải `ref_codes.txt`, nên trước đây
  /// thư mục bị coi là rỗng và giọng không hiện. Nay: nếu giọng chỉ có mẫu,
  /// engine dùng CHÍNH đường `encode_reference_only` của tính năng tạo giọng
  /// (native đã có) để sinh mã ngay tại `<thư mục giọng>/ref_codes.txt`, rồi
  /// dùng như một giọng bình thường (lần sau không phải mã hoá lại).
  Future<_VoiceFiles?> _materializeSample(_VoiceFiles? files) async {
    if (files == null) return files;
    if (files.refCodesPath.isNotEmpty) return files;
    final sample = files.samplePath;
    if (sample == null) return files;
    if (!_core.isInitialized) return files;
    final voiceDir = p.dirname(sample);
    final tempDir = Directory(p.join(voiceDir, '_encode_sample'));
    try {
      final prepared = await prepareAndWriteVieneuVoiceSamples(
        samplePaths: <String>[sample],
        targetSamplesDir: tempDir,
      );
      final out = await _core.cloneVoice(
        voiceId: files.id,
        samplesDir: tempDir.path,
      );
      // cloneVoice writes codes under cloned_voices/<id>, not beside the
      // imported sample. Keep the normalized 48 kHz mono WAV there so native
      // synthesis and future speaker-encoder conditioning use clean audio.
      final originals = Directory(p.join(p.dirname(out), 'samples'));
      await originals.create(recursive: true);
      final original = File(
        p.join(originals.path, kVieneuNormalizedReferenceFileName),
      );
      await original.writeAsBytes(prepared.wavBytes, flush: true);
      final resolved = _voiceIndex[files.id];
      if (resolved != null) _voiceIndex[files.id] = resolved.withRefCodes(out);
      debugPrint('✅ VieNeu: đã mã hoá mẫu của giọng "${files.id}" → $out');
      return _voiceIndex[files.id] ?? files.withRefCodes(out);
    } catch (e) {
      // Do not silently select the model's voice when sample encoding fails.
      _workerVoiceId = null;
      debugPrint('⚠️ VieNeu: không mã hoá được mẫu của giọng "${files.id}": $e');
      rethrow;
    } finally {
      try {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      } catch (_) {}
    }
  }

  /// Đổi giọng đọc. Truyền đường dẫn file tuyệt đối đã quét được, kể cả
  /// giọng nằm ở `cloned_voices/` (PSRC-184/186).
  Future<void> selectVoice(String voiceId) async {
    _selectedVoiceId = voiceId;
    // Chọn giọng khi worker chưa nạp model là hợp lệ (Settings mở trước khi
    // phát). Lưu lựa chọn; `_initOnce` sẽ áp nó ngay sau khi worker sẵn sàng.
    if (!_core.isInitialized) return;
    final root = await _voicesRoot();
    if (_voiceIndex.isEmpty) await getAvailableVoices('vi-VN');
    var files = await _materializeSample(_voiceIndex[voiceId]);
    if (files != null && files.refCodesPath.isNotEmpty) {
      final normalized = normalizeVieneuCodes(
          await File(files.refCodesPath).readAsString());
      if (normalized == null) {
        if (files.speakerEmbeddingPath == null) {
          throw StateError('Invalid VieNeu reference codes for $voiceId: expected 16 integer codebooks per frame');
        }
        files = files.withRefCodes('');
      } else {
        final original = await File(files.refCodesPath).readAsString();
        if (normalized.trim() != original.trim()) {
          // Keep the normalized file beside samples/ so native can recover
          // speaker identity for older clones without an embedding.
          final path = p.join(p.dirname(files.refCodesPath), '_vieneu_normalized_codes.txt');
          await File(path).writeAsString(normalized, flush: true);
          files = files.withRefCodes(path);
        }
      }
    }
    try {
      await _core.selectVoice(
        voiceId,
        p.join(root, 'voices'),
        clonedVoicesDir: p.join(root, 'cloned_voices'),
        refCodesFile: (files?.refCodesPath.isNotEmpty ?? false)
            ? files!.refCodesPath
            : null,
        speakerEmbeddingFile: files?.speakerEmbeddingPath,
      );
      _selectedVoiceId = voiceId;
      _workerVoiceId = voiceId;
    } catch (e) {
      debugPrint('⚠️ VieNeu-TTS selectVoice error: $e');
      _workerVoiceId = null;
      rethrow;
    }
  }

  @override
  Future<TtsResult> synthesize({
    required String text,
    required String language,
    double speed = 1.0,
    double pitch = 1.0,
    String? voiceId,
  }) async {
    // Chỉ đọc tiếng Việt — guard phòng hộ cho read mode đa ngôn ngữ
    // (Tipiṭaka: Pali = 'hi', Anh = 'en' đọc bằng engine khác).
    if (!language.startsWith('vi')) {
      return TtsResult.failure(
        error: 'VieNeu-TTS chỉ hỗ trợ tiếng Việt ($language)',
        engine: name,
      );
    }

    await init(voiceId: voiceId ?? _selectedVoiceId, modelVariant: _modelVariant);
    if (!_initialized) {
      return TtsResult.failure(
        error: _blockingReason ??
            'VieNeu-TTS chưa sẵn sàng (chưa import model .gguf)',
        engine: name,
      );
    }

    try {
      final desiredVoice =
          _selectedVoiceId ?? VieneuTtsCore.defaultVoiceId;
      if (desiredVoice != _workerVoiceId) {
        await selectVoice(desiredVoice);
      }
      // PSRC-VIENEU-SPEED: đo CHỈ phần tổng hợp (không tính init/đổi giọng)
      // để ra hệ số thời gian thực đúng của máy này.
      final watch = Stopwatch()..start();
      // TTS-SPEED-001: model VieNeu trong audio.cpp KHÔNG dùng
      // `speaking_rate`/`pitch_shift` (src/community_models/vieneu_v3_turbo
      // không đọc hai trường này — đã kiểm ở f7ac446 lẫn main). Tốc độ do
      // player áp. Hai giá trị luôn là "trung tính" của native: tốc độ 1,0
      // và cao độ 0 BÁN CUNG. App lưu cao độ dạng TỈ LỆ (mặc định 1,0); trước
      // đây truyền thẳng xuống thành +1 bán cung — vô hại hôm nay chỉ vì
      // model bỏ qua, nhưng sẽ làm mọi giọng cao lên (và tốc độ bị áp hai
      // lần) ngay khi audio.cpp bắt đầu dùng chúng.
      final result = await _core.synthesize(
        text: text,
        language: language,
        speed: 1.0,
        pitch: 0.0,
        voiceId: desiredVoice,
      );
      watch.stop();
      if (result == null) {
        return TtsResult.failure(
          error: 'VieNeu-TTS không tổng hợp được âm thanh',
          engine: name,
        );
      }
      final audioMs = wavDurationMs(result.wavBytes);
      VieneuSpeedStats.instance.record(
        chars: text.length,
        synthMs: watch.elapsedMilliseconds,
        audioMs: audioMs,
      );
      debugPrint(
        '⏱️ VieNeu-TTS: ${text.length} ký tự → ${audioMs}ms âm thanh trong '
        '${watch.elapsedMilliseconds}ms (RTF '
        '${audioMs > 0 ? (watch.elapsedMilliseconds / audioMs).toStringAsFixed(2) : '?'})',
      );
      return TtsResult.successBytes(
        data: result.wavBytes,
        engine: name,
        responseTime: watch.elapsed,
      );
    } catch (e) {
      debugPrint('⚠️ VieNeu-TTS synthesize error: $e');
      return TtsResult.failure(error: 'VieNeu-TTS lỗi: $e', engine: name);
    }
  }

  /// Sau khi import/đổi model: dọn worker cũ để lần phát tới nạp ĐÚNG file
  /// vừa import (PSRC-183). Không gọi init ở đây — tránh nạp 170 MB ngay
  /// trong lúc người dùng còn đang ở màn cài đặt.
  Future<void> invalidate() async {
    await _core.dispose();
    _initialized = false;
    _blockingReason = null;
    _lastInitError = null;
    _workerVoiceId = null;
    _modelPath = null;
    _voicesDir = null;
    _clonedVoicesDir = null;
    _voiceIndex.clear();
  }

  void dispose() {
    _core.dispose();
    _initialized = false;
    _workerVoiceId = null;
  }
}
