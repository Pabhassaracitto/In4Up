// packages/in4up_stt/lib/sherpa_model_manager.dart
//
// SherpaModelManager — quản lý model Silero VAD, Piper TTS và Zipformer ASR (MODELS-001 / PLAN-023).
//
// TẤT CẢ chỉ chạy khi user bấm — không auto-download.
//
// Folders:
//   <documents>/sherpa_vad_models/silero_vad.onnx
//   <documents>/sherpa_piper_models/
//     espeak-ng-data/
//     <voice>.onnx + <voice>_tokens.txt [+ <voice>.onnx.json]
//   <documents>/sherpa_asr_models/
//     asr-vi-30M-int8/ (tokens.txt, encoder.int8.onnx, decoder.onnx, joiner.int8.onnx)
//     asr-en-20M-streaming-int8/ (tokens.txt, encoder*.onnx, decoder*.onnx, joiner*.onnx)
//     asr-parakeet-tdt-0.6b-v3-int8/ (tokens.txt + encoder/decoder/joiner.int8.onnx)

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:rxdart/rxdart.dart';

import 'asr_model_routing.dart';
import 'import/model_bundle_scanner.dart';
import 'import/tar_bz2_stream_extractor.dart';
import 'stt_engine_sherpa.dart';
import 'tts/piper_import_paths.dart';
import 'tts/piper_voice_catalog.dart';
import 'tts/sherpa_piper_tts_core.dart';
import 'utils/free_space.dart';

// Profile ASR + logic mapping ngôn ngữ ↔ profile nằm ở `asr_model_routing.dart`
// (thuần, test được không cần thiết bị). Re-export để code cũ giữ nguyên.
export 'asr_model_routing.dart'
    show
        AsrLiveRoute,
        AsrModelIssue,
        AsrModelRouter,
        AsrModelSelection,
        SherpaAsrFamily,
        SherpaAsrProfile,
        kAsrLanguagePriority,
        kAsrLanguageDisplayNames,
        kDefaultAsrLanguage,
        kMultilingualAsrProfiles,
        kParakeetProfileId,
        kSherpaAsrProfiles;

enum SherpaModelStatus { notInstalled, downloading, ready, error }

/// Loại encoder Zipformer ONNX (quyết định Online vs Offline recognizer).
enum SherpaAsrEncoderKind {
  /// Encoder streaming — chỉ dùng được với `OnlineRecognizer`.
  streaming,

  /// Encoder offline — chỉ dùng được với `OfflineRecognizer` (+ VAD).
  nonStreaming,

  /// Không đọc được metadata/tên không nói rõ (vd file test, file lạ).
  unknown,
}

class _EncoderKindCacheEntry {
  final SherpaAsrEncoderKind kind;
  final String? signature;

  const _EncoderKindCacheEntry(this.kind, this.signature);
}

/// Cache riêng cho cờ "encoder là transducer NVIDIA NeMo (Parakeet TDT)".
///
/// Tách khỏi cache `kind` vì `kind` có thể là `unknown` (đoán theo profile)
/// trong khi cờ NeMo vẫn đúng ⇒ nếu dùng chung cache thì lần đọc sau sẽ trả
/// `unknown` và mất thông tin NeMo.
class _NeMoEncoderCacheEntry {
  final bool isNeMo;
  final String? signature;

  const _NeMoEncoderCacheEntry(this.isNeMo, this.signature);
}

/// Trạng thái import model Zipformer ASR.
enum SherpaAsrImportStatus {
  /// Đã copy + nhận diện model vào đúng profile.
  imported,

  /// Không nhận diện được profile nào (UI phải hỏi user chọn đúng thẻ model).
  unknownProfile,

  /// Nội dung model không khớp profile user chọn (vd model offline nhưng chọn
  /// thẻ EN streaming) — chặn để không tạo trạng thái SIGABRT.
  profileMismatch,

  /// Thiếu file (encoder/decoder/joiner/tokens).
  incompleteFiles,

  /// Nguồn không tồn tại/rỗng.
  sourceMissing,
  sourceEmpty,

  /// Nguồn CÓ THẬT nhưng app không đọc được (Android SAF trả `content://`,
  /// thẻ nhớ ngoài bị scoped storage chặn). KHÁC với [sourceEmpty]: user
  /// KHÔNG cần bổ sung file, chỉ cần app đọc được nguồn.
  sourceUnreadable,

  /// Bộ model ĐÚNG layout của app nhưng KHÔNG phải layout sherpa-onnx
  /// (vd export NVIDIA NeMo: `decoder_joint-model*.onnx` + `nemo128.onnx` +
  /// `vocab.txt` — decoder gộp joint nên không nạp được). UI phải nói rõ
  /// cần bộ nào, KHÔNG báo "thiếu file" oan.
  unsupportedLayout,

  /// Lỗi khác (giải nén, copy…).
  failed,

  /// File quá lớn để đọc qua đường BYTES (Android SAF) — nếu cứ nạp thì
  /// Android kill tiến trình (Parakeet encoder ~624MB). UI phải hướng user
  /// sang Import thư mục / chọn file có đường dẫn thật.
  fileTooLarge,
}

/// Kết quả import model ASR — cho UI map sang chuỗi đã bản địa hoá.
class SherpaAsrImportResult {
  final SherpaAsrImportStatus status;

  /// Profile đích (đã cài khi [status] == imported).
  final SherpaAsrProfile? profile;

  /// Profile nhận diện từ nội dung file (nếu có).
  final SherpaAsrProfile? detectedProfile;

  /// Loại encoder đọc được từ file.
  final SherpaAsrEncoderKind encoderKind;

  /// Có nhận diện được nội dung model không.
  final bool contentRecognized;

  /// Role Zipformer CÒN THIẾU khi [status] == incompleteFiles — từ scanner
  /// thống nhất (I4U18-MODEL-IMPORT-001), vd `joiner (joiner*.onnx)`.
  /// UI hiện nguyên tên file để user bổ sung đúng (không phải chuỗi chrome).
  final List<String> missingRoles;

  /// Các loại bundle scanner nhìn thấy trong nguồn (để UI gợi ý đúng thẻ
  /// model khi user import nhầm — vd bộ Zipformer vào thẻ Piper).
  final Set<ModelBundleKind> detectedKinds;

  /// Chi tiết kỹ thuật (log/đường dẫn) — không phải chuỗi chrome.
  final String? detail;

  /// PSRC-34 — khi [status] == unsupportedLayout: tên các file của bộ export
  /// NVIDIA NeMo / onnx-asr mà app ĐÃ nhận ra (encoder, decoder gộp joint,
  /// mel graph, vocab.txt, config.json). UI hiện nguyên tên file để người
  /// dùng thấy bộ bị từ chối vì DẠNG ĐÓNG GÓI, không phải vì thiếu file.
  final List<String> layoutFiles;

  /// Số file ĐỌC ĐƯỢC trong nguồn (0 = không đọc được gì — vd SAF
  /// `content://` hoặc thẻ nhớ ngoài bị scoped storage chặn).
  ///
  /// IN4-16: UI dùng số này để biết có nên hướng dẫn user chọn FILE
  /// (đường bytes) thay vì thư mục.
  final int sourceFileCount;

  const SherpaAsrImportResult({
    required this.status,
    this.profile,
    this.detectedProfile,
    this.encoderKind = SherpaAsrEncoderKind.unknown,
    this.contentRecognized = false,
    this.missingRoles = const [],
    this.detectedKinds = const {},
    this.detail,
    this.layoutFiles = const [],
    this.sourceFileCount = 0,
  });

  bool get isSuccess => status == SherpaAsrImportStatus.imported;
}

/// Trạng thái 1 model đơn lẻ (Silero VAD, hoặc 1 profile Zipformer ASR).
class SherpaModelInfo {
  final SherpaModelStatus status;
  final double downloadProgress;
  final String? errorMessage;
  final String? localPath;

  const SherpaModelInfo({
    this.status = SherpaModelStatus.notInstalled,
    this.downloadProgress = 0,
    this.errorMessage,
    this.localPath,
  });

  bool get isReady => status == SherpaModelStatus.ready;
  bool get isDownloading => status == SherpaModelStatus.downloading;

  SherpaModelInfo copyWith({
    SherpaModelStatus? status,
    double? downloadProgress,
    String? errorMessage,
    String? localPath,
    bool clearError = false,
  }) {
    return SherpaModelInfo(
      status: status ?? this.status,
      downloadProgress: downloadProgress ?? this.downloadProgress,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      localPath: localPath ?? this.localPath,
    );
  }
}

/// Trạng thái Piper tổng thể (espeak + danh sách giọng).
class SherpaPiperInfo {
  final bool espeakInstalled;
  final List<PiperTtsVoice> voices;
  final SherpaModelStatus status;
  final double downloadProgress;
  final String? errorMessage;

  const SherpaPiperInfo({
    this.espeakInstalled = false,
    this.voices = const [],
    this.status = SherpaModelStatus.notInstalled,
    this.downloadProgress = 0,
    this.errorMessage,
  });

  bool get isDownloading => status == SherpaModelStatus.downloading;
  bool get isReady => voices.isNotEmpty && espeakInstalled;

  SherpaPiperInfo copyWith({
    bool? espeakInstalled,
    List<PiperTtsVoice>? voices,
    SherpaModelStatus? status,
    double? downloadProgress,
    String? errorMessage,
    bool clearError = false,
  }) {
    return SherpaPiperInfo(
      espeakInstalled: espeakInstalled ?? this.espeakInstalled,
      voices: voices ?? this.voices,
      status: status ?? this.status,
      downloadProgress: downloadProgress ?? this.downloadProgress,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// Định nghĩa profile của model Zipformer ASR.
///
/// Chuyển sang `asr_model_routing.dart` (logic thuần, test được) và re-export
/// ở đây để mọi chỗ dùng cũ (`SherpaAsrProfile` qua `sherpa_model_manager.dart`)
/// không phải sửa import.

/// Trạng thái tổng thể của các profile Zipformer ASR.
class SherpaAsrInfo {
  final Map<String, SherpaModelInfo> profileStates;

  const SherpaAsrInfo({
    this.profileStates = const {},
  });

  SherpaModelInfo stateFor(String profileId) =>
      profileStates[profileId] ?? const SherpaModelInfo();

  bool isReady(String profileId) => stateFor(profileId).isReady;

  /// Id các profile đã cài (model nằm sẵn trên máy).
  List<String> get installedProfileIds => [
        for (final entry in profileStates.entries)
          if (entry.value.isReady) entry.key,
      ];

  /// Ngôn ngữ đã có model ASR (theo thứ tự profile khai báo).
  List<String> get installedLanguages => [
        for (final profile in kSherpaAsrProfiles)
          if (isReady(profile.id)) profile.language,
      ];

  /// Ngôn ngữ đã cài, ưu tiên VI rồi tới thứ tự ưu tiên (vi → en).
  String? get preferredInstalledLanguage {
    for (final profile in kSherpaAsrProfiles) {
      if (isReady(profile.id)) return profile.language;
    }
    return null;
  }

  SherpaAsrInfo copyWith({
    Map<String, SherpaModelInfo>? profileStates,
  }) {
    return SherpaAsrInfo(
      profileStates: profileStates ?? this.profileStates,
    );
  }
}

class SherpaModelManager {
  static SherpaModelManager? _instance;
  factory SherpaModelManager() => _instance ??= SherpaModelManager._internal();
  SherpaModelManager._internal();

  static const String vadFolderName = 'sherpa_vad_models';
  static const String vadFileName = 'silero_vad.onnx';
  static const String asrFolderName = 'sherpa_asr_models';

  /// k2-fsa silero_vad.onnx ~629KB; int8 ~208KB. HTML lỗi GitHub thường <80KB.
  static const int vadMinBytes = 80 * 1024;
  static const int vadMaxBytes = 40 * 1024 * 1024;

  static const String vadDownloadUrl =
      'https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/'
      'silero_vad.onnx';

  static const List<String> vadDownloadUrls = [
    'https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/'
        'silero_vad.onnx',
    'https://huggingface.co/csukuangfj/silero-vad/resolve/main/'
        'silero_vad.onnx?download=true',
  ];

  static const String defaultPiperVoice = 'en_US-libritts_r-medium';

  static String piperBundleUrl(String voice) =>
      'https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/'
      'vits-piper-$voice.tar.bz2';

  /// Shared Piper phoneme tokens (sherpa). Used when HuggingFace only
  /// ships onnx+json (no tokens.txt).
  static const String piperTokensFallbackUrl =
      'https://huggingface.co/csukuangfj/vits-piper-en_US-lessac-medium/'
      'resolve/main/tokens.txt?download=true';

  /// Shared by every Piper voice (k2-fsa). ~1–2MB — not a full voice bundle.
  static const List<String> espeakArchiveUrls = [
    'https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/'
        'espeak-ng-data.tar.bz2',
  ];

  /// Danh sách các profile ASR được hỗ trợ sẵn (Zipformer + Parakeet).
  ///
  /// Nguồn sự thật nằm ở `asr_model_routing.dart` (`kSherpaAsrProfiles`) —
  /// KHÔNG thêm profile khi chưa verify asset.
  static const List<SherpaAsrProfile> predefinedAsrProfiles = kSherpaAsrProfiles;

  static const String safEmptyPrefix = 'SAF_EMPTY:';

  /// Trần kích thước cho đường import BYTES (Android SAF đọc bằng
  /// `withData: true`). Lớn hơn ngưỡng này thì bắt buộc dùng đường PATH
  /// (copy theo luồng) — tránh OOM khi import encoder Parakeet (~624MB).
  static const int kMaxNamedBytesFileBytes = 32 * 1024 * 1024;

  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 45),
      receiveTimeout: const Duration(minutes: 30),
      followRedirects: true,
      maxRedirects: 8,
      headers: const {
        'User-Agent': 'Mozilla/5.0 (compatible; in4upApp/1.0)',
        'Accept': '*/*',
      },
    ),
  );

  final _vadState =
      BehaviorSubject<SherpaModelInfo>.seeded(const SherpaModelInfo());
  final _piperState =
      BehaviorSubject<SherpaPiperInfo>.seeded(const SherpaPiperInfo());
  final _asrState =
      BehaviorSubject<SherpaAsrInfo>.seeded(const SherpaAsrInfo());

  CancelToken? _vadToken;
  CancelToken? _piperToken;
  final Map<String, CancelToken> _asrTokens = {};
  bool _initialized = false;
  String? _documentsDir;
  Future<void>? _initializing;
  DateTime? _lastRescanAt;
  static final Map<String, _EncoderKindCacheEntry> _encoderKindCache = {};

  /// Cache cờ NeMo (đọc metadata_props ở CUỐI file ONNX).
  static final Map<String, _NeMoEncoderCacheEntry> _neMoEncoderCache = {};

  Future<String> _documents() async {
    if (_documentsDir != null) return _documentsDir!;
    Directory base;
    try {
      base = await getApplicationDocumentsDirectory();
    } catch (_) {
      base = await getApplicationSupportDirectory();
    }
    _documentsDir = base.path;
    return base.path;
  }

  Future<String> _vadDir() async {
    final dir = Directory(p.join(await _documents(), vadFolderName));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir.path;
  }

  Future<String> _asrDir() async {
    final dir = Directory(p.join(await _documents(), asrFolderName));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir.path;
  }

  /// Nạp thư mục documents + quét lại model (idempotent, an toàn khi gọi
  /// song song nhiều nơi — Cabin/Engine/Settings cùng gọi lúc mở app).
  ///
  /// Trước CABIN-ASR-002 chỉ `tts_settings_section` gọi `initialize()`; vào
  /// Cabin trực tiếp thì `_documentsDir == null` ⇒ `hasAsrModel()` trả false
  /// dù model ĐÃ import → báo “chưa có model” sai.
  Future<void> initialize() {
    final inFlight = _initializing;
    if (inFlight != null) return inFlight;
    final future = _initializeInternal();
    _initializing = future;
    return future.whenComplete(() {
      _initializing = null;
    });
  }

  Future<void> _initializeInternal() async {
    if (!_initialized) {
      await _documents();
      await _seedAsrFromDevModels();
      _initialized = true;
    }
    await rescan();
  }

  /// PARAKEET-001 — seeding cho build DEV (giống `dev_models/whisper` của
  /// Whisper): copy sẵn model ASR từ `dev_models/sherpa_asr/<tên-thư-mục>/`
  /// vào documents để test Parakeet (~670MB) mà không phải tải lại mỗi lần.
  ///
  /// Chỉ chạy ở debug, chỉ khi profile CHƯA có model, và nhận diện profile
  /// bằng đúng [matchAsrProfile] như đường Import (không đoán bừa).
  Future<void> _seedAsrFromDevModels() async {
    if (!kDebugMode) return;
    final docs = _documentsDir;
    if (docs == null) return;
    try {
      String? root;
      final env = Platform.environment['IN4UP_MODELS_DIR'];
      if (env != null && env.isNotEmpty) {
        final candidate = Directory(p.join(env, 'sherpa_asr'));
        if (candidate.existsSync()) root = candidate.path;
      }
      if (root == null) {
        var dir = Directory.current;
        for (var i = 0; i < 6; i++) {
          for (final name in const ['sherpa_asr', 'sherpa']) {
            final candidate = Directory(p.join(dir.path, 'dev_models', name));
            if (candidate.existsSync()) {
              root = candidate.path;
              break;
            }
          }
          if (root != null) break;
          final parent = dir.parent;
          if (parent.path == dir.path) break;
          dir = parent;
        }
      }
      if (root == null) return;

      for (final entity in Directory(root).listSync()) {
        if (entity is! Directory) continue;
        final name = p.basename(entity.path);
        final paths = _findAsrModelInDirSync(entity.path);
        if (paths == null) continue;
        final profile = matchAsrProfile(
          isStreaming: paths.isStreaming,
          encoderPath: paths.encoder,
          tokensPath: paths.tokens,
          folderName: name,
        );
        if (profile == null) continue;
        final destDir = Directory(p.join(docs, asrFolderName, profile.id));
        if (_findAsrModelInDirSync(destDir.path) != null) continue;
        await _copyDirContents(entity, destDir);
        debugPrint('🌱 seed ASR ${profile.id} ← ${entity.path}');
      }
    } catch (e) {
      debugPrint('⚠️ Seed ASR từ dev_models lỗi: $e');
    }
  }

  Future<void> _copyDirContents(Directory src, Directory dest) async {
    await dest.create(recursive: true);
    for (final entity in src.listSync(recursive: true)) {
      if (entity is! File) continue;
      final rel = p.relative(entity.path, from: src.path);
      final target = File(p.join(dest.path, rel));
      if (await target.exists() &&
          await target.length() == await entity.length()) {
        continue;
      }
      await target.parent.create(recursive: true);
      await entity.copy(target.path);
    }
  }

  /// Bảo đảm state model còn “tươi” trước khi quyết định start live STT
  /// (user vừa import/tải model rồi mở Cabin ngay).
  Future<void> ensureFresh({
    Duration maxAge = const Duration(seconds: 5),
  }) async {
    if (_initializing != null) {
      await _initializing;
      return;
    }
    if (!_initialized || _lastRescanAt == null) {
      await initialize();
      return;
    }
    final age = DateTime.now().difference(_lastRescanAt!);
    if (age > maxAge) await initialize();
  }

  /// Trạng thái cài đặt của 1 profile ASR (theo state đã quét).
  bool isAsrProfileInstalled(String profileId) => asrInfo.isReady(profileId);

  /// Phân giải ngôn ngữ đang chọn → profile + trạng thái (có quét lại trước).
  ///
  /// Dùng cho cả Cabin và UI để chỉ có MỘT nguồn quyết định mapping.
  Future<AsrModelSelection> resolveAsrSelection(
    String language, {
    bool ensureFreshState = true,
  }) async {
    if (ensureFreshState) await ensureFresh();
    return AsrModelRouter.resolve(
      language,
      isInstalled: isAsrProfileInstalled,
    );
  }

  /// Ngôn ngữ mặc định khi user chưa chọn: model đã cài (ưu tiên VI),
  /// chưa có gì thì `vi` (fallback mặc định của app — có giải thích ở UI).
  Future<String> defaultCabinSourceLanguage({bool ensureFreshState = true}) async {
    if (ensureFreshState) await ensureFresh();
    return defaultCabinSourceLanguageSync();
  }

  /// Bản đồng bộ (đọc state đã quét) — dùng khi watch stream bắn sự kiện.
  String defaultCabinSourceLanguageSync() => AsrModelRouter.resolveDefaultLanguage(
        isInstalled: isAsrProfileInstalled,
      );

  Stream<SherpaModelInfo> watchVad() => _vadState.stream;
  SherpaModelInfo get vadInfo => _vadState.value;

  Stream<SherpaPiperInfo> watchPiper() => _piperState.stream;
  SherpaPiperInfo get piperInfo => _piperState.value;

  Stream<SherpaAsrInfo> watchAsr() => _asrState.stream;
  SherpaAsrInfo get asrInfo => _asrState.value;

  static bool isPlausibleVadFile(int size, {List<int>? head}) {
    if (size < vadMinBytes || size > vadMaxBytes) return false;
    if (head != null && head.isNotEmpty) {
      if (head[0] == 0x3C) return false; // '<' HTML
      final ascii = String.fromCharCodes(
        head.take(80).where((b) => b >= 32 && b < 127),
      ).toLowerCase();
      if (ascii.contains('<html') || ascii.contains('<!doctype')) return false;
    }
    return true;
  }

  Future<void> _replaceFile(String fromPath, String toPath) async {
    final src = File(fromPath);
    final dest = File(toPath);
    if (await dest.exists()) {
      try { await dest.delete(); } catch (_) {}
    }
    try {
      await src.rename(toPath);
    } catch (_) {
      await src.copy(toPath);
      try { await src.delete(); } catch (_) {}
    }
  }

  Future<void> rescan() async {
    try {
      // 1. Rescan VAD
      final vadFile = File(p.join(await _vadDir(), vadFileName));
      List<int>? head;
      if (vadFile.existsSync()) {
        final raf = await vadFile.open();
        try {
          head = await raf.read(64);
        } finally {
          await raf.close();
        }
      }
      final vadOk = vadFile.existsSync() &&
          isPlausibleVadFile(vadFile.lengthSync(), head: head);
      _vadState.add(vadOk
          ? SherpaModelInfo(
              status: SherpaModelStatus.ready, localPath: vadFile.path)
          : const SherpaModelInfo(status: SherpaModelStatus.notInstalled));

      // 2. Rescan Piper
      final voices = await SherpaPiperTtsCore.discoverVoices();
      final piperDir = Directory(
          p.join(await _documents(), SherpaPiperTtsCore.modelsFolderName));
      final espeakOk = _espeakPhontabReady(piperDir.path);
      _piperState.add(SherpaPiperInfo(
        espeakInstalled: espeakOk,
        voices: voices,
        status: voices.isEmpty
            ? SherpaModelStatus.notInstalled
            : SherpaModelStatus.ready,
      ));

      // 3. Rescan Zipformer ASR
      final asrStates = <String, SherpaModelInfo>{};
      final docs = await _documents();
      final detected = detectAsrModels(docs);
      for (final profile in predefinedAsrProfiles) {
        final paths = detected[profile.id];
        if (paths != null) {
          asrStates[profile.id] = SherpaModelInfo(
            status: SherpaModelStatus.ready,
            localPath: p.dirname(paths.encoder),
          );
        } else {
          // Giữ trạng thái đang tải nếu đang download
          final current = _asrState.value.stateFor(profile.id);
          if (current.isDownloading) {
            asrStates[profile.id] = current;
          } else {
            asrStates[profile.id] = const SherpaModelInfo(
              status: SherpaModelStatus.notInstalled,
            );
          }
        }
      }
      _asrState.add(SherpaAsrInfo(profileStates: asrStates));
    } catch (e) {
      debugPrint('⚠️ SherpaModelManager.rescan error: $e');
    } finally {
      _lastRescanAt = DateTime.now();
    }
  }

  // ── ZIPFORMER ASR ──────────────────────────────────────────────────────

  /// Loại encoder ONNX (dùng để route Online/Offline — tránh SIGABRT).
  static SherpaAsrEncoderKind detectEncoderKind(String encoderPath) {
    final file = File(encoderPath);
    if (!file.existsSync()) return SherpaAsrEncoderKind.unknown;

    FileStat? stat;
    try {
      stat = file.statSync();
    } catch (_) {}
    final signature = stat == null
        ? null
        : '${stat.size}|${stat.modified.millisecondsSinceEpoch}';
    final cached = _encoderKindCache[encoderPath];
    if (cached != null && cached.signature != null && cached.signature == signature) {
      return cached.kind;
    }

    // 1. Metadata ONNX (nội dung file là bằng chứng mạnh nhất — kể cả khi
    //    file bị đặt trong thư mục/profile có tên "streaming").
    //
    // M4U-IMPORT-003: transducer NVIDIA NeMo (Parakeet TDT) được kiểm TRƯỚC
    // (metadata `EncDecRNNTBPEModel` nằm ở CUỐI file) ⇒ OFFLINE-only. Nếu
    // không, chuỗi "streaming" bất kỳ trong graph sẽ khiến model bị route
    // sang OnlineRecognizer ⇒ SIGABRT native.
    var kind = SherpaAsrEncoderKind.unknown;
    try {
      if (isNeMoTransducerEncoder(encoderPath)) {
        kind = SherpaAsrEncoderKind.nonStreaming;
      } else {
        final length = stat?.size ?? file.lengthSync();
        final readLen = length < 256 * 1024 ? length : 256 * 1024;
        if (readLen > 0) {
          final raf = file.openSync();
          try {
            final bytes = raf.readSync(readLen);
            final text = String.fromCharCodes(
              bytes.where((b) => b >= 32 && b < 127),
            ).toLowerCase();
            // CHỈ nhận bằng chứng MẠNH. `encoder_dims`/`query_head_dims`
            // KHÔNG đủ tin (có thể xuất hiện ở cả model offline — bản int8 của
            // model streaming còn không có chuỗi này, xem SHERPA-STREAM-001),
            // nên khi chỉ có dims thì trả `unknown` để route theo profile
            // (VI = offline+VAD, EN = streaming) thay vì đoán sai.
            if (text.contains('non-streaming')) {
              kind = SherpaAsrEncoderKind.nonStreaming;
            } else if (text.contains('streaming')) {
              kind = SherpaAsrEncoderKind.streaming;
            }
          } finally {
            raf.closeSync();
          }
        }
      }
    } catch (_) {
      kind = SherpaAsrEncoderKind.unknown;
    }

    // 2. Tên file/thư mục (k2-fsa đặt tên model streaming luôn có "streaming",
    //    bản offline luôn có "non-streaming") — chỉ dùng khi ONNX im lặng.
    if (kind == SherpaAsrEncoderKind.unknown) {
      final lower = encoderPath.toLowerCase();
      if (lower.contains('non-streaming')) {
        kind = SherpaAsrEncoderKind.nonStreaming;
      } else if (lower.contains('streaming')) {
        kind = SherpaAsrEncoderKind.streaming;
      }
    }

    _encoderKindCache[encoderPath] = _EncoderKindCacheEntry(kind, signature);
    return kind;
  }

  /// Encoder có phải transducer NVIDIA NeMo (Parakeet TDT) không?
  ///
  /// M4U-IMPORT-003 — bằng chứng MẠNH, đọc metadata_props ở **cuối** file
  /// ONNX: ONNX protobuf serialize theo số field ⇒ `metadata_props` (field
  /// 14) nằm SAU `graph` (field 7) ⇒ nằm ở cuối file (đầu file chỉ có
  /// header + graph node ⇒ dò "streaming" ở 256KB đầu không thấy metadata).
  ///
  /// Script export chính thức của k2-fsa (`scripts/nemo/parakeet-tdt-0.6b-v3/
  /// export_onnx.py`) ghi vào `encoder.int8.onnx`:
  ///   `model_type=EncDecRNNTBPEModel`, `model_author=NeMo`,
  ///   `comment=Only the transducer branch is exported`, `feat_dim=128`.
  ///
  /// ⇒ Nhận diện họ model KHÔNG phụ thuộc tên file/thư mục (đúng yêu cầu
  /// "không dựa vào tên file cố định") và không bị heuristic "streaming" /
  /// "có dấu tiếng Việt" đánh lừa.
  static bool isNeMoTransducerEncoder(String encoderPath) {
    final file = File(encoderPath);
    if (!file.existsSync()) return false;

    FileStat? stat;
    try {
      stat = file.statSync();
    } catch (_) {}
    final signature = stat == null
        ? null
        : '${stat.size}|${stat.modified.millisecondsSinceEpoch}';
    final cached = _neMoEncoderCache[encoderPath];
    if (cached != null &&
        cached.signature != null &&
        cached.signature == signature) {
      return cached.isNeMo;
    }

    final tail = _readOnnxTailText(
      encoderPath,
      stat?.size ?? 0,
    );
    final isNeMo = tail.contains('encdecrnntbpemodel') ||
        tail.contains('nemo_transducer') ||
        // `model_author` + `NeMo` phải ĐỨNG GẦN NHAU (protobuf metadata_props
        // ghi key rồi value) — tránh false-positive khi chuỗi "nemo" vô tình
        // xuất hiện trong graph của model KHÔNG phải NeMo (vd Zipformer k2-fsa
        // ghi `model_author=k2-fsa`).
        RegExp(r'model_author[\s\S]{0,64}nemo').hasMatch(tail);
    if (cached == null || cached.signature != signature) {
      _neMoEncoderCache[encoderPath] = _NeMoEncoderCacheEntry(isNeMo, signature);
    }
    return isNeMo;
  }

  /// Đọc phần CUỐI file ONNX (text ASCII) — nơi chứa `metadata_props`.
  ///
  /// Chỉ đọc tối đa 64KB cuối: metadata_props luôn nằm sát cuối file nên
  /// đọc nhiều hơn là lãng phí I/O trên file 650MB (encoder Parakeet).
  static String _readOnnxTailText(String path, int fileLength) {
    try {
      const maxTailBytes = 64 * 1024;
      final length = fileLength > 0 ? fileLength : File(path).lengthSync();
      final readLen = length < maxTailBytes ? length : maxTailBytes;
      if (readLen <= 0) return '';
      final raf = File(path).openSync();
      try {
        raf.setPositionSync(length - readLen);
        final bytes = raf.readSync(readLen);
        return String.fromCharCodes(
          bytes.where((b) => b >= 32 && b < 127),
        ).toLowerCase();
      } finally {
        raf.closeSync();
      }
    } catch (_) {
      return '';
    }
  }

  /// Kiểm tra model có phải bản STREAMING hay không (2 lớp: metadata ONNX
  /// trước — nội dung file quyết định — rồi mới tới tên file/thư mục).
  ///
  /// Model streaming KHÔNG nạp được bằng `OfflineRecognizer` (SIGABRT
  /// “Got N Expected 39” — SHERPA-STREAM-001). Chỉ khi không đọc được thông
  /// tin nào mới trả `false` (đường cũ) — nhưng mọi đường gọi đều còn guard
  /// thứ 2 (`SherpaSttEngine`) nên không thể lọt streaming vào offline.
  static bool isStreamingEncoderOnnx(String encoderPath) =>
      detectEncoderKind(encoderPath) == SherpaAsrEncoderKind.streaming;

  /// Tên file/thư mục có dấu hiệu model STREAMING (k2-fsa luôn đặt tên như
  /// vậy). Dùng ở bước import để chặn import model streaming vào profile
  /// offline (và ngược lại) khi metadata ONNX không đọc được.
  static bool nameLooksStreamingModel(String text) {
    final lower = text.toLowerCase();
    if (lower.contains('non-streaming')) return false;
    return lower.contains('streaming');
  }

  SherpaModelPaths? _findAsrModelInDirSync(
    String dirPath, {
    SherpaAsrFamily family = SherpaAsrFamily.zipformer,
  }) {
    final dir = Directory(dirPath);
    if (!dir.existsSync()) return null;

    final files = <String>[];
    try {
      for (final entity in dir.listSync(recursive: true, followLinks: true)) {
        if (entity is File) files.add(entity.path);
      }
    } catch (_) {}

    String? encoder;
    String? decoder;
    String? joiner;
    String? tokens;

    for (final f in files) {
      final name = p.basename(f).toLowerCase();
      final file = File(f);
      if (!file.existsSync() || file.lengthSync() < 1000) continue;

      if (name == 'tokens.txt' ||
          name.endsWith('_tokens.txt') ||
          (name.contains('tokens') && name.endsWith('.txt'))) {
        tokens ??= f;
      } else if (name.endsWith('.onnx')) {
        if (name.contains('encoder')) {
          if (name.contains('int8') || encoder == null) {
            encoder = f;
          }
        } else if (name.contains('decoder')) {
          decoder ??= f;
        } else if (name.contains('joiner')) {
          if (name.contains('int8') || joiner == null) {
            joiner = f;
          }
        }
      }
    }

    if (encoder != null && decoder != null && joiner != null && tokens != null) {
      return SherpaModelPaths(
        encoder: encoder,
        decoder: decoder,
        joiner: joiner,
        tokens: tokens,
        isStreaming: isStreamingEncoderOnnx(encoder),
        family: family,
      );
    }
    return null;
  }

  /// Dò TẤT CẢ model ASR có trên máy theo profile.
  ///
  /// Nguồn (theo thứ tự ưu tiên):
  /// 1. thư mục chuẩn `<documents>/sherpa_asr_models/<profileId>/`;
  /// 2. thư mục con khác trong `sherpa_asr_models/` (user giải nén/import
  ///    nguyên tên archive, vd `sherpa-onnx-zipformer-vi-30M-int8-...`)
  ///    — chỉ nhận khi NHẬN DIỆN ĐƯỢC đúng profile (streaming ↔ EN, token
  ///    tiếng Việt ↔ VI), KHÔNG đoán bừa sang profile khác.
  Map<String, SherpaModelPaths> detectAsrModels(String documentsDir) {
    final result = <String, SherpaModelPaths>{};

    // 1. Folder chuẩn theo profile.
    for (final profile in predefinedAsrProfiles) {
      final paths = _findAsrModelInDirSync(
        p.join(documentsDir, asrFolderName, profile.id),
        family: profile.family,
      );
      if (paths != null) {
        result[profile.id] = paths;
      }
    }

    // 2. Folder “lạ” trong sherpa_asr_models/ (import theo tên archive).
    final root = Directory(p.join(documentsDir, asrFolderName));
    if (root.existsSync()) {
      List<Directory> subDirs = const [];
      try {
        subDirs = root
            .listSync(followLinks: true)
            .whereType<Directory>()
            .toList();
      } catch (_) {}

      // Cả trường hợp user copy file model trực tiếp vào sherpa_asr_models/
      // (chỉ khi không có thư mục con — tránh trộn file của nhiều profile).
      if (subDirs.isEmpty) {
        final rootPaths = _findAsrModelInDirSync(root.path);
        if (rootPaths != null) {
          final profile = _matchProfileForPaths(
            rootPaths,
            folderName: p.basename(root.path),
          );
          if (profile != null && !result.containsKey(profile.id)) {
            result[profile.id] = rootPaths.withFamily(profile.family);
          }
        }
      }

      for (final dir in subDirs) {
        final name = p.basename(dir.path);
        if (predefinedAsrProfiles.any((profile) => profile.id == name)) {
          continue; // đã xử lý ở bước 1
        }
        final paths = _findAsrModelInDirSync(dir.path);
        if (paths == null) continue;
        final profile = _matchProfileForPaths(paths, folderName: name);
        if (profile != null && !result.containsKey(profile.id)) {
          result[profile.id] = paths.withFamily(profile.family);
          debugPrint('ℹ️ ASR model ngoài folder chuẩn → profile '
              '${profile.id}: ${dir.path}');
        }
      }
    }

    return result;
  }

  /// Nhận diện profile từ nội dung file + tên thư mục (KHÔNG đoán sang
  /// profile ngôn ngữ khác — không khớp thì trả `null`).
  SherpaAsrProfile? _matchProfileForPaths(
    SherpaModelPaths paths, {
    required String folderName,
  }) {
    return matchAsrProfile(
      isStreaming: paths.isStreaming,
      encoderPath: paths.encoder,
      tokensPath: paths.tokens,
      folderName: folderName,
    );
  }

  /// id của 3 profile ZIPFORMER-LANG-001 — phải khớp theo TÊN BUNDLE, không
  /// theo token ngôn ngữ (xem chú thích trong [matchAsrProfile]).
  static const Set<String> _kZipformerLangProfileIds = <String>{
    'asr-zh-small-int8',
    'asr-ru-int8',
    'asr-ja-en',
  };

  /// Nhận diện profile ASR (Zipformer / Parakeet) cho một bộ file model.
  ///
  /// Trả `null` khi không đủ căn cứ — KHÔNG map bừa sang profile ngôn ngữ
  /// khác (CABIN-ASR-002: model lạ từng bị nhét vào folder EN streaming, rồi
  /// chính tên folder “streaming” làm sai guard Online/Offline).
  ///
  /// PARAKEET-001: Parakeet TDT 0.6B v3 là model OFFLINE đa ngữ. Nhận diện
  /// theo tên archive/thư mục (`parakeet`, `nemo`, `tdt`) hoặc token ngôn ngữ
  /// châu Âu (de/fr/es…). Chỉ xét TÊN FILE/THƯ MỤC LÁ — không xét cả đường
  /// dẫn (`/data/…` khớp token `da` của tiếng Đan Mạch → nhận nhầm).
  static SherpaAsrProfile? matchAsrProfile({
    required bool isStreaming,
    String? encoderPath,
    String? tokensPath,
    String? folderName,
    String? bundleDir,
  }) {
    final nameHaystack = [
      if (encoderPath != null) encoderPath,
      if (folderName != null) folderName,
    ].join(' ');
    final leafHaystack = [
      if (encoderPath != null) p.basename(encoderPath),
      if (folderName != null) _leafName(folderName),
      // M4U-IMPORT-002: tên thư mục con chứa bộ model (đường import thư mục
      // SAF/giải nén) — cũng là bằng chứng loại model (vd thư mục
      // `sherpa-onnx-nemo-parakeet-tdt-0.6b-v3-int8`).
      if (bundleDir != null) _leafName(bundleDir),
    ].join(' ').toLowerCase();
    final looksVi = asrTokensLookVietnamese(tokensPath) ||
        _nameLooksLanguage(nameHaystack, 'vi');
    final looksEn = _nameLooksLanguage(leafHaystack, 'en');

    final parakeet = AsrModelRouter.parakeetProfile;

    // ZIPFORMER-LANG-001 — khớp CHÍNH XÁC tên bundle đã verify, phải đứng
    // TRƯỚC *mọi* heuristic (cả họ NeMo lẫn ngôn ngữ): tên archive
    // `sherpa-onnx-zipformer-ru-int8-2025-04-20` chứa token `ru`, mà nhánh
    // Parakeet nhận diện theo token ngôn ngữ châu Âu ⇒ bundle RU bị nhận nhầm
    // thành Parakeet. Ở đây chỉ khớp nguyên văn stem của 3 profile mới.
    for (final profile in kSherpaAsrProfiles) {
      if (!_kZipformerLangProfileIds.contains(profile.id)) continue;
      final stem =
          profile.archiveName.replaceFirst('.tar.bz2', '').toLowerCase();
      if (stem.isNotEmpty && leafHaystack.contains(stem)) return profile;
    }

    // M4U-IMPORT-003 — NHẬN DIỆN HỌ MODEL TRƯỚC, heuristic ngôn ngữ SAU.
    //
    // Bộ NeMo/Parakeet là transducer OFFLINE đa ngữ (25 ngôn ngữ châu Âu):
    // vocab `tokens.txt` của nó là bảng chữ Unicode rộng (Latin mở rộng +
    // Cyrillic + Greek + ~180 tag ngôn ngữ `<|vi|>`) nên heuristic "tokens có
    // dấu tiếng Việt" KHÔNG phải bằng chứng VI. Trước đây nhánh VI được
    // kiểm TRƯỚC nhánh Parakeet ⇒ import đúng bộ Parakeet bị coi là
    // "Zipformer VI" ⇒ báo lỗi "model không khớp profile đã chọn".
    //
    // Bằng chứng họ model theo thứ tự mạnh → yếu:
    //  1. metadata ONNX ở cuối file (`EncDecRNNTBPEModel` / `model_author=NeMo`)
    //     — không phụ thuộc tên file/thư mục;
    //  2. tên lá bundle có `parakeet`/`nemo`/`tdt`.
    final neMoFamily = encoderPath != null &&
        !nameLooksStreamingModel(nameHaystack) &&
        isNeMoTransducerEncoder(encoderPath);
    if (!isStreaming && parakeet != null &&
        (neMoFamily || _leafHasStrongParakeetMarker(leafHaystack))) {
      return parakeet;
    }

    // ASR-CATALOG: khớp ĐÚNG tên archive đã verify (11 Zipformer mới) — so
    // substring chữ ký chính xác nên tên cũ (vd streaming-zipformer-zh-14M)
    // vẫn rơi xuống nhánh thận trọng bên dưới, không bị nhận nhầm.
    final byArchive =
        _profileByArchiveName(leafHaystack, streaming: isStreaming);
    if (byArchive != null) return byArchive;

    if (isStreaming) {
      // Streaming alone says nothing about language. In particular upstream
      // also publishes streaming ZH/FR. Unknown or contradictory bundles
      // must never be silently installed as the English profile.
      if (asrTokensLookVietnamese(tokensPath) ||
          _nonEnglishStreamingHint(leafHaystack) != null ||
          !looksEn) {
        return null;
      }
      return AsrModelRouter.profileForLanguage('en');
    }

    if (looksVi) {
      // Model VI 30M nhỏ hơn nhiều — nhận diện trước để import đúng thẻ VI.
      return AsrModelRouter.profileForLanguage('vi');
    }
    if (parakeet != null && _leafLooksParakeet(leafHaystack, parakeet)) {
      return parakeet;
    }
    return null;
  }

  // Only leaf names are used: parent directories such as /fr/downloads or
  // /en/cache must not be mistaken for the model language.
  static String? _nonEnglishStreamingHint(String text) {
    const codes = [
      'vi', 'zh', 'fr', 'de', 'es', 'it', 'pt', 'nl', 'pl', 'ru', 'uk',
      'ja', 'ko', 'th', 'hi', 'si', 'my', 'ar', 'bn', 'id', 'tr',
    ];
    for (final code in codes) {
      if (_nameLooksLanguage(text, code)) return code;
    }
    return null;
  }

  /// ASR-CATALOG: khớp tên archive đã verify của profile Zipformer
  /// (`sherpa-onnx-….tar.bz2` bỏ đuôi) trong tên lá bundle/thư mục.
  ///
  /// So substring chữ ký CHÍNH XÁC — không đoán theo token ngôn ngữ để
  /// không nhận nhầm bundle cũ (vd `streaming-zipformer-zh-14M`) vào
  /// profile mới; tên không khớp vẫn rơi xuống nhánh thận trọng.
  static SherpaAsrProfile? _profileByArchiveName(
    String leafHaystack, {
    required bool streaming,
  }) {
    for (final profile in AsrModelRouter.kSherpaAsrProfiles) {
      if (profile.isStreaming != streaming) continue;
      final base = profile.archiveName
          .replaceFirst(RegExp(r'\.tar\.(bz2|gz|zip)$'), '')
          .toLowerCase();
      if (base.isNotEmpty && leafHaystack.contains(base)) return profile;
    }
    return null;
  }

  /// Tên lá của thư mục nguồn (bỏ đường dẫn, chấp nhận cả `\` của Windows).
  static String _leafName(String folder) {
    final normalized = folder.replaceAll('\\', '/');
    final trimmed = normalized.endsWith('/')
        ? normalized.substring(0, normalized.length - 1)
        : normalized;
    final slash = trimmed.lastIndexOf('/');
    return slash < 0 ? trimmed : trimmed.substring(slash + 1);
  }

  /// Tên file/thư mục có dấu hiệu bundle Parakeet (NeMo TDT) — hoặc token
  /// ngôn ngữ châu Âu mà CHỈ Parakeet phục vụ (bỏ `en`/`vi` vì Zipformer đã
  /// có profile riêng).
  static bool _leafLooksParakeet(String leafHaystack, SherpaAsrProfile parakeet) {
    if (leafHaystack.isEmpty) return false;
    if (_leafHasStrongParakeetMarker(leafHaystack)) {
      return true;
    }
    for (final language in parakeet.languages) {
      if (language == 'en' || language == 'vi') continue;
      if (_nameLooksLanguage(leafHaystack, language)) return true;
    }
    return false;
  }

  /// Dấu hiệu MẠNH về họ Parakeet/NeMo trong tên lá (tên thư mục con / tên
  /// file bundle).
  ///
  /// Mạnh hơn `_leafLooksParakeet` (vốn còn xét token ngôn ngữ châu Âu như
  /// `de`/`fr`/`ro`): chỉ nhận khi tên có `parakeet` / `nemo` / `tdt` — đây là
  /// dấu hiệu đặc trưng HỌ MODEL, không phải ngôn ngữ.
  static bool _leafHasStrongParakeetMarker(String leafHaystack) {
    if (leafHaystack.isEmpty) return false;
    return leafHaystack.contains('parakeet') ||
        leafHaystack.contains('nemo') ||
        leafHaystack.contains('tdt');
  }

  /// tokens.txt có ký tự đặc trưng tiếng Việt (BPE VI chứa âm tiết có dấu).
  ///
  /// FIX IMPORT-STT-001 — `sherpa-onnx-zipformer-vi-30M-int8-2026-02-09`
  /// (hynt/Zipformer-30M-RNNT-6000h) có từ vựng VI VIẾT HOA ("RỒI", "CŨNG",
  /// "HỖ TRỢ"…). Regex cũ chỉ khớp ký tự thường ⇒ tokens "không nhìn ra"
  /// tiếng Việt ⇒ import trả unknownProfile ("Không nhận diện được model").
  /// Giờ lower-case nội dung file trước khi so khớp (Dart toLowerCase()
  /// map đúng Unicode: Ồ→ồ, Đ→đ…).
  ///
  /// M4U-IMPORT-003 — bản sửa: "có 1 ký tự có dấu" là bằng chứng QUÁ YẾU.
  /// Vocab của tokenizer ĐA NGÔN NGỮ (Parakeet/Canary của NVIDIA) chứa
  /// bảng chữ Latin mở rộng + Cyrillic + Greek ⇒ có `â ê ô ă đ é ý ù ò ì á è à`
  /// ⇒ bị nhận nhầm là model VI ⇒ import bộ Parakeet đúng bị chặn
  /// ("model không khớp profile"). Nay:
  ///  1. tokens chứa nhiều tag ngôn ngữ `<|vi|>`, `<|zh|>`, `<|hi|>`… ⇒ là
  ///     vocab tokenizer đa ngôn ngữ ⇒ KHÔNG phải bằng chứng tiếng Việt;
  ///  2. chỉ tính ký tự CHỈ TIẾNG VIỆT (Latin Extended Additional
  ///     U+1EA0–U+1EF9: ạ ả ấ ầ ẩ ẫ ậ ắ ằ ẳ ẵ ặ ẹ ẻ ẽ ế ề ể ễ ệ ỉ ị ọ ỏ
  ///     ố ồ ổ ỗ ộ ớ ờ ở ỡ ợ ụ ủ ứ ừ ử ữ ự ỳ ỷ ỹ ỵ) — các chữ có dấu
  ///     dùng chung với ngôn ngữ khác (é ý đ â ê ô ă à á è ì ò ù) KHÔNG đủ
  ///     bằng chứng.
  static bool asrTokensLookVietnamese(String? tokensPath) {
    if (tokensPath == null) return false;
    try {
      final file = File(tokensPath);
      if (!file.existsSync()) return false;
      final length = file.lengthSync();
      final readLen = length > 512 * 1024 ? 512 * 1024 : length;
      if (readLen <= 0) return false;
      final raf = file.openSync();
      try {
        final bytes = raf.readSync(readLen);
        final text = utf8.decode(bytes, allowMalformed: true).toLowerCase();
        // Tokenizer đa ngôn ngữ (NVIDIA dùng chung cho Parakeet/Canary):
        // vocab có hàng trăm tag `<|xx|>` ⇒ không phải BPE tiếng Việt.
        if (_countLanguageTags(text) >= 5) return false;
        final hits = <String>{
          for (final ch in kVietnameseOnlyChars.split(''))
            if (text.contains(ch)) ch,
        };
        return hits.isNotEmpty;
      } finally {
        raf.closeSync();
      }
    } catch (_) {
      return false;
    }
  }

  /// Ký tự CHỈ tiếng Việt dùng (Latin Extended Additional U+1EA0–U+1EF9:
  /// Ạ ạ Ả ả Ấ ấ … Ỵ ỵ) — KHÔNG ngôn ngữ Latin nào khác dùng (Romania có
  /// `ă â î û`, Bồ Đào Nha có `ã õ`, Pháp có `é è`… ⇒ không tính).
  ///
  /// Đây là tín hiệu ĐỦ MẠNH cho "từ vựng tiếng Việt" mà KHÔNG trùng với
  /// bảng chữ Latin mở rộng của vocab tokenizer đa ngôn ngữ.
  static const String kVietnameseOnlyChars =
      'ạảấầẩẫậắằẳẵặẹẻẽếềểễệỉịọỏốồổỗộớờởỡợụủứừửữựỳỷỹỵ';

  /// Đếm số tag ngôn ngữ `<|xx|>` trong vocab (dấu hiệu tokenizer đa ngôn
  /// ngữ của NVIDIA — Parakeet/Canary có ~180 tag).
  static int _countLanguageTags(String lowerText) {
    var count = 0;
    for (final match in RegExp(r'<\|[a-z]{2,3}\|>').allMatches(lowerText)) {
      count++;
      if (count >= 5) return count;
    }
    return count;
  }

  /// Tên file/thư mục có nhắc tới mã ngôn ngữ (vi/en) như một token riêng.
  static bool _nameLooksLanguage(String text, String language) {
    final lower = text.toLowerCase();
    if (language == 'vi' && lower.contains('vietnam')) return true;
    // Raw string ⇒ `$` giữ nguyên trong Dart, regex hiểu `$` = cuối chuỗi
    // (bản cũ '[^a-z]|\\$' vô tình thành alternative "ký tự đô-la literal" —
    // thư mục tên "…-vi" cuối path sẽ không khớp).
    final pattern =
        RegExp('(^|[^a-z])' + RegExp.escape(language) + r'([^a-z]|$)');
    return pattern.hasMatch(lower);
  }

  /// Lấy model paths cho một ngôn ngữ hoặc profile ID.
  ///
  /// KHÔNG còn fallback `orElse: predefinedAsrProfiles.first` (CABIN-ASR-002:
  /// hỏi `zh`/`fr` trước đây bị trả về profile VI) — ngôn ngữ không có profile
  /// ⇒ `null` để UI báo “chưa hỗ trợ offline”.
  SherpaModelPaths? getAsrModelPaths(String languageOrProfileId) {
    final docs = _documentsDir;
    if (docs == null) return null;

    final profile = AsrModelRouter.profileForIdOrLanguage(languageOrProfileId);
    if (profile == null) return null;

    // Thư mục chuẩn trước…
    final canonical = _findAsrModelInDirSync(
      p.join(docs, asrFolderName, profile.id),
      family: profile.family,
    );
    if (canonical != null) return canonical;

    // …rồi tới model đã import với tên thư mục khác nhưng nhận diện được.
    final detected = detectAsrModels(docs);
    final byProfile = detected[profile.id];
    if (byProfile != null) return byProfile;

    // M4U-IMPORT-003 — ngôn ngữ có thể được phục vụ bởi model ĐA NGỮ đã cài
    // (Parakeet 25 ngôn ngữ châu Âu) khi profile CHUYÊN ngôn ngữ đó chưa
    // cài. Trước đây chỉ tra đúng profile chuyên ngôn ngữ ⇒ Cabin live STT
    // (và Quick capture) báo "chưa có model" dù máy ĐÃ cài Parakeet đúng
    // ngôn ngữ. Ưu tiên profile chuyên ngôn ngữ (nếu có), rồi mới tới
    // model đa ngữ — cùng thứ tự với `AsrModelRouter.profilesForLanguage`.
    //
    // `languageOrProfileId` có thể là MÃ NGÔN NGỮ ('en') hoặc PROFILE ID
    // ('asr-parakeet-tdt-0.6b-v3-int8') ⇒ dùng `profile.languages` (đã phân
    // giải ở trên) làm danh sách ngôn ngữ cần tra.
    final languages = profile.languages.isNotEmpty
        ? profile.languages
        : <String>[languageOrProfileId];
    for (final language in languages) {
      for (final candidate in AsrModelRouter.profilesForLanguage(language)) {
        if (candidate.id == profile.id) continue;
        final paths = detected[candidate.id] ??
            _findAsrModelInDirSync(
              p.join(docs, asrFolderName, candidate.id),
              family: candidate.family,
            );
        if (paths != null) return paths;
      }
    }
    return null;
  }

  /// Kiểm tra xem đã có model Zipformer ASR cho ngôn ngữ/profile này chưa.
  bool hasAsrModel(String languageOrProfileId) =>
      getAsrModelPaths(languageOrProfileId) != null;

  /// Tải về bundle Zipformer ASR theo profileId.
  Future<String?> downloadAsrModel(String profileId) async {
    final profile = predefinedAsrProfiles.firstWhere(
      (p) => p.id == profileId,
      orElse: () => throw ArgumentError('Unknown profile: $profileId'),
    );

    final currentInfo = asrInfo.stateFor(profileId);
    if (currentInfo.isDownloading) return null;

    // Kiểm tra dung lượng THẬT trước khi tải model lớn (Parakeet ~487MB
    // archive + ~670MB sau giải nén). Không đo được ⇒ bỏ qua, để lỗi tải báo
    // thật thay vì chặn oan.
    final docsForSpace = _documentsDir;
    final freeMB =
        docsForSpace == null ? null : probeFreeSpaceMB(docsForSpace);
    final needMB = (profile.approxSizeMB * 1.6).ceil();
    if (freeMB != null && freeMB < needMB) {
      final cur = Map<String, SherpaModelInfo>.from(_asrState.value.profileStates);
      cur[profileId] = SherpaModelInfo(
        status: SherpaModelStatus.error,
        errorMessage: 'Cần ~${needMB}MB trống (archive + giải nén), '
            'máy chỉ còn ${freeMB}MB. Hãy xoá bớt model khác rồi thử lại.',
      );
      _asrState.add(_asrState.value.copyWith(profileStates: cur));
      return null;
    }

    final token = CancelToken();
    _asrTokens[profileId] = token;

    final states = Map<String, SherpaModelInfo>.from(_asrState.value.profileStates);
    states[profileId] = const SherpaModelInfo(status: SherpaModelStatus.downloading);
    _asrState.add(_asrState.value.copyWith(profileStates: states));

    try {
      final docs = await _documents();
      final downloadsDir = Directory(p.join(docs, 'downloads'));
      if (!await downloadsDir.exists()) {
        await downloadsDir.create(recursive: true);
      }
      final savePath = p.join(downloadsDir.path, profile.archiveName);
      final tmpPath = '$savePath.tmp';

      debugPrint('📥 Download Zipformer ASR $profileId từ: ${profile.downloadUrl}');
      await _dio.download(
        profile.downloadUrl,
        tmpPath,
        cancelToken: token,
        deleteOnError: true,
        onReceiveProgress: (received, total) {
          if (total > 0) {
            final cur = Map<String, SherpaModelInfo>.from(_asrState.value.profileStates);
            cur[profileId] = SherpaModelInfo(
              status: SherpaModelStatus.downloading,
              downloadProgress: received / total,
            );
            _asrState.add(_asrState.value.copyWith(profileStates: cur));
          }
        },
      );

      final tmp = File(tmpPath);
      if (!await tmp.exists() || tmp.lengthSync() < 1000000) {
        throw Exception(
          'File tải về quá nhỏ (${tmp.existsSync() ? tmp.lengthSync() : 0} bytes)',
        );
      }
      await _replaceFile(tmpPath, savePath);

      final targetDir = p.join(docs, asrFolderName, profile.id);
      final target = Directory(targetDir);
      if (await target.exists()) {
        await target.delete(recursive: true);
      }
      await target.create(recursive: true);

      await _extractTarBz2(savePath, targetDir);

      try { await File(savePath).delete(); } catch (_) {}

      await rescan();
      debugPrint('✅ ASR $profileId đã cài vào $targetDir');
      return targetDir;
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) {
        final cur = Map<String, SherpaModelInfo>.from(_asrState.value.profileStates);
        cur[profileId] = const SherpaModelInfo(status: SherpaModelStatus.notInstalled);
        _asrState.add(_asrState.value.copyWith(profileStates: cur));
        return null;
      }
      final cur = Map<String, SherpaModelInfo>.from(_asrState.value.profileStates);
      cur[profileId] = SherpaModelInfo(
        status: SherpaModelStatus.error,
        errorMessage: 'HTTP ${e.response?.statusCode ?? '-'} ${e.message}',
      );
      _asrState.add(_asrState.value.copyWith(profileStates: cur));
      return null;
    } catch (e) {
      final cur = Map<String, SherpaModelInfo>.from(_asrState.value.profileStates);
      cur[profileId] = SherpaModelInfo(
        status: SherpaModelStatus.error,
        errorMessage: 'Lỗi tải ASR: $e',
      );
      _asrState.add(_asrState.value.copyWith(profileStates: cur));
      return null;
    } finally {
      _asrTokens.remove(profileId);
      await rescan();
    }
  }

  void cancelAsrDownload(String profileId) {
    _asrTokens[profileId]?.cancel('User cancelled');
    _asrTokens.remove(profileId);
    final cur = Map<String, SherpaModelInfo>.from(_asrState.value.profileStates);
    cur[profileId] = const SherpaModelInfo(status: SherpaModelStatus.notInstalled);
    _asrState.add(_asrState.value.copyWith(profileStates: cur));
  }

  Future<void> deleteAsrModel(String profileId) async {
    try {
      final docs = await _documents();
      final dir = Directory(p.join(docs, asrFolderName, profileId));
      if (await dir.exists()) await dir.delete(recursive: true);
      await rescan();
      debugPrint('🗑️ Deleted ASR model: $profileId');
    } catch (e) {
      debugPrint('⚠️ Delete ASR model error: $e');
    }
  }

  /// Kết quả import model Zipformer ASR (dùng cho UI hiển thị message
  /// đã bản địa hoá — không nhét chuỗi tiếng Việt vào package).
  Future<SherpaAsrImportResult> importAsrFolderResult(
    String folderPath, {
    String? targetProfileId,
  }) async {
    final dir = Directory(folderPath);
    if (!await dir.exists()) {
      return const SherpaAsrImportResult(
        status: SherpaAsrImportStatus.sourceMissing,
        detail: 'Thư mục không tồn tại',
      );
    }
    final listing = await _walkPaths(dir.path);
    if (listing.isEmpty) {
      // Phân biệt "thật sự rỗng" với "KHÔNG ĐỌC ĐƯỢC" (Android SAF trả
      // `content://…` — `Directory.list()` ném lỗi ⇒ user có file thật
      // nhưng app báo "thư mục rỗng" ⇒ sai, và không ai biết phải làm gì).
      final readable = await _directoryReadable(dir.path);
      return SherpaAsrImportResult(
        status: readable
            ? SherpaAsrImportStatus.sourceEmpty
            : SherpaAsrImportStatus.sourceUnreadable,
        detail: readable ? 'Thư mục rỗng' : 'Không đọc được thư mục (SAF)',
      );
    }
    return _importAsrListing(
      listing,
      sourceLabel: dir.path,
      targetProfileId: targetProfileId,
    );
  }

  /// Import từ DANH SÁCH file thuộc MỘT thư mục (thư mục SAF đã được stage
  /// về cache với cấu trúc con được giữ nguyên).
  ///
  /// Khác với [importAsrFilesResult]: ở đây user chọn THƯ MỤC nên bộ model
  /// có thể nằm trong thư mục con ⇒ vẫn group theo thư mục cha để chọn đúng
  /// bộ "đủ nhất" khi thư mục có nhiều bundle.
  Future<SherpaAsrImportResult> importAsrFolderListingResult(
    List<String> filePaths, {
    String? sourceLabel,
    String? targetProfileId,
  }) async {
    if (filePaths.isEmpty) {
      return const SherpaAsrImportResult(
        status: SherpaAsrImportStatus.sourceEmpty,
        detail: 'Thư mục không có file model',
      );
    }
    return _importAsrListing(
      filePaths,
      sourceLabel: sourceLabel ?? filePaths.first,
      targetProfileId: targetProfileId,
      groupByDirectory: true,
    );
  }

  /// Import nhiều FILE do user CHỌN TAY (multi-select).
  ///
  /// M4U-IMPORT-002: các file này là MỘT bộ model ⇒ KHÔNG group theo thư
  /// mục cha. Lý do: file_picker trên Android copy file đã chọn vào cache
  /// (`cache/file_picker/<timestamp>/…`) và các file có thể nằm ở thư mục
  /// KHÁC NHAU — nếu group theo thư mục cha thì mỗi file là 1 nhóm riêng,
  /// chỉ 1 role được giữ lại ⇒ báo "thiếu encoder/joiner/tokens" oan dù
  /// user đã chọn đủ file.
  Future<SherpaAsrImportResult> importAsrFilesResult(
    List<String> filePaths, {
    String? targetProfileId,
  }) async {
    if (filePaths.isEmpty) {
      return const SherpaAsrImportResult(
        status: SherpaAsrImportStatus.sourceEmpty,
        detail: 'Chưa chọn file nào',
      );
    }
    return _importAsrListing(
      filePaths,
      sourceLabel: filePaths.first,
      targetProfileId: targetProfileId,
      groupByDirectory: false,
    );
  }

  /// IN4-16 (MODELIMPORT-001) — Import ASR từ BYTES trong bộ nhớ
  /// (Android SAF: picker trả URI `content://` — `dart:io` KHÔNG đọc được
  /// path đó; UI đọc bytes bằng `withData: true` và truyền vào đây).
  /// Logic nhận diện/validate GIỐNG hệt đường file — chỉ khác nguồn copy.
  Future<SherpaAsrImportResult> importAsrNamedBytesResult(
    Map<String, Uint8List> files, {
    String? targetProfileId,
  }) async {
    if (files.isEmpty) {
      return const SherpaAsrImportResult(
        status: SherpaAsrImportStatus.sourceEmpty,
        detail: 'Chưa chọn file nào',
      );
    }
    // PARAKEET-002: chặn TRƯỚC khi giữ/ghi bytes. Model Parakeet có
    // `encoder.int8.onnx` ~624MB — nạp cả file vào RAM (và copy thêm 1 lần)
    // là nguyên nhân app bị kill giữa lúc import.
    for (final entry in files.entries) {
      if (entry.value.length > kMaxNamedBytesFileBytes) {
        return SherpaAsrImportResult(
          status: SherpaAsrImportStatus.fileTooLarge,
          detectedProfile: targetProfileId == null
              ? null
              : AsrModelRouter.profileForIdOrLanguage(targetProfileId),
          sourceFileCount: files.length,
          detail: '${entry.key}: '
              '${(entry.value.length / (1024 * 1024)).toStringAsFixed(0)}MB '
              '> ${kMaxNamedBytesFileBytes ~/ (1024 * 1024)}MB (đường bytes)',
        );
      }
    }
    final listing = [for (final key in files.keys) _toScanPath(key)];
    return _importAsrListing(
      listing,
      sourceLabel: files.keys.join(', '),
      targetProfileId: targetProfileId,
      namedBytes: files,
      // Bytes đến từ multi-select ⇒ MỘT bộ model (không group theo thư mục).
      groupByDirectory: false,
    );
  }

  /// Bản cũ trả chuỗi tiếng Việt (giữ để không phá call-site cũ).
  Future<String> importAsrFolder(String folderPath, {String? targetProfileId}) async {
    final result =
        await importAsrFolderResult(folderPath, targetProfileId: targetProfileId);
    return describeAsrImportResult(result);
  }

  Future<String> importAsrFiles(List<String> filePaths, {String? targetProfileId}) async {
    final result =
        await importAsrFilesResult(filePaths, targetProfileId: targetProfileId);
    return describeAsrImportResult(result);
  }

  /// Mô tả kết quả import bằng tiếng Việt (legacy call-sites).
  static String describeAsrImportResult(SherpaAsrImportResult result) {
    final name = result.profile?.name ?? '';
    switch (result.status) {
      case SherpaAsrImportStatus.imported:
        return '✅ Đã import model ASR: $name';
      case SherpaAsrImportStatus.sourceMissing:
        return 'Thư mục không tồn tại';
      case SherpaAsrImportStatus.sourceEmpty:
        return 'Chưa chọn file/thư mục nào';
      case SherpaAsrImportStatus.sourceUnreadable:
        return 'App không đọc được thư mục đã chọn (SAF/thẻ nhớ ngoài). '
            'Hãy dùng Import thư mục trên Android hoặc chọn nhiều file.';
      case SherpaAsrImportStatus.unsupportedLayout:
        return 'Import thất bại: bộ model này không đúng layout sherpa-onnx '
            '(export NVIDIA NeMo gộp joint). Cần bộ '
            'encoder*.onnx + decoder*.onnx + joiner*.onnx + tokens.txt.';
      case SherpaAsrImportStatus.incompleteFiles:
        if (result.missingRoles.isNotEmpty) {
          return 'Import thất bại — thiếu: ${result.missingRoles.join(', ')}. '
              'Bổ sung file rồi import lại.';
        }
        return 'Import thất bại: cần đủ 4 file (encoder, decoder, joiner .onnx + tokens.txt)';
      case SherpaAsrImportStatus.unknownProfile:
        return 'Import thất bại: không nhận diện được model này là '
            'Tiếng Việt (offline), English (streaming) hay Parakeet (offline '
            'đa ngữ) — hãy bấm Import ở đúng thẻ model.';
      case SherpaAsrImportStatus.profileMismatch:
        return 'Import thất bại: model không khớp profile đã chọn'
            '${result.detectedProfile == null ? '' : ' (nhận diện: ${result.detectedProfile!.name})'}.';
      case SherpaAsrImportStatus.fileTooLarge:
        return 'Import thất bại: file quá lớn để đọc trực tiếp '
            '(giới hạn ${kMaxNamedBytesFileBytes ~/ (1024 * 1024)}MB mỗi file). '
            'Hãy dùng Import thư mục hoặc chọn file có đường dẫn thật.';
      case SherpaAsrImportStatus.failed:
        return 'Import thất bại: ${result.detail ?? 'lỗi không xác định'}';
    }
  }

  /// Import chung cho folder/file — có NHẬN DIỆN + KIỂM TRA khớp profile.
  ///
  /// Quy tắc (CABIN-ASR-002 / SHERPA-STREAM-001):
  /// - Model streaming chỉ vào profile EN streaming; model offline chỉ vào
  ///   profile VI offline. Không bao giờ nhét model lạ vào folder
  ///   `asr-en-20M-streaming-int8` (chính tên folder đó làm sai guard
  ///   Online/Offline → SIGABRT “Expected 39”).
  /// - Không nhận diện được thì trả `unknownProfile` để UI báo user chọn
  ///   đúng profile, KHÔNG đoán bừa.
  Future<SherpaAsrImportResult> _importAsrListing(
    List<String> listing, {
    required String sourceLabel,
    String? targetProfileId,
    Map<String, Uint8List>? namedBytes,
    bool groupByDirectory = true,
  }) async {
    // Quét thống nhất (I4U18-MODEL-IMPORT-001): group theo thư mục cha +
    // alias tên file — thay cho việc lấy encoder/tokens ĐẦU TIÊN trong walk
    // order (nguồn gốc lỗi "chọn đúng folder vẫn báo không nhận dạng").
    //
    // M4U-IMPORT-002: đường multi-select (user chọn N file) KHÔNG group theo
    // thư mục cha — file_picker Android đặt mỗi file vào thư mục cache riêng
    // nên grouping sẽ chỉ giữ 1 role ⇒ báo "thiếu file" oan.
    final report = ModelBundleScanner.scan(
      [
        for (final path in listing)
          ScannedFile(
            _toScanPath(path),
            sizeBytes: _safeLength(path, namedBytes: namedBytes),
          ),
      ],
      groupByDirectory: groupByDirectory,
    );

    // IN4-16: log chi tiết từng file (tên + kích thước + nguồn) để chẩn đoán
    // "không đọc được" vs "thiếu file" vs "sai định dạng".
    debugPrint(
      '📂 ASR import nguồn: ${listing.length} file — '
      '${namedBytes != null ? "đường BYTES (SAF)" : "đường path"}',
    );
    for (final path in listing) {
      final size = _safeLength(path, namedBytes: namedBytes);
      final readable = namedBytes != null
          ? (namedBytes[path] ?? namedBytes[p.basename(path)])?.isNotEmpty ??
              false
          : File(path).existsSync();
      debugPrint(
        '   • ${p.basename(path)} — ${size > 0 ? "$size bytes" : "rỗng/không đọc được"}'
        '${readable ? "" : " (KHÔNG đọc được)"}',
      );
    }
    if (listing.isEmpty) {
      debugPrint(
        '⚠️ ASR import: KHÔNG đọc được file nào từ nguồn '
        '(${sourceLabel.isEmpty ? "(không rõ)" : sourceLabel}) — '
        'thường là SAF content:// hoặc thẻ nhớ ngoài bị scoped storage chặn.',
      );
    }
    final zip = report.zipformer;

    String? tokensPath = zip?.tokens?.path;
    String? encoderPath = zip?.encoder?.path;
    // Fallback "như cũ" cho tên file ngoài alias (hiếm) — giữ tương thích
    // với các hướng dẫn import cũ (MODELS.md).
    for (final path in listing) {
      final name = p.basename(path).toLowerCase();
      if (tokensPath == null &&
          name.contains('tokens') &&
          name.endsWith('.txt')) {
        tokensPath = path;
      } else if (encoderPath == null &&
          name.contains('encoder') &&
          name.endsWith('.onnx')) {
        encoderPath = path;
      }
    }

    final encoderKind = encoderPath == null
        ? SherpaAsrEncoderKind.unknown
        : detectEncoderKind(encoderPath);
    // Bằng chứng streaming = metadata ONNX HOẶC tên file/thư mục nguồn.
    final haystack =
        '$sourceLabel ${encoderPath ?? ''} ${report.zipformerDir}';
    // M4U-IMPORT-003: bộ NeMo/Parakeet là transducer OFFLINE (metadata
    // `EncDecRNNTBPEModel` nằm ở CUỐI file ONNX) ⇒ KHÔNG được coi là
    // streaming chỉ vì heuristic "streaming" trong nội dung/tên. Tên nói rõ
    // "streaming" vẫn thắng (bản NeMo streaming của NVIDIA vẫn mang chữ
    // "streaming" trong tên bundle).
    final namedStreaming = nameLooksStreamingModel(haystack);
    final neMoOffline = !namedStreaming &&
        encoderPath != null &&
        isNeMoTransducerEncoder(encoderPath);
    final streamingEvidence = namedStreaming ||
        (!neMoOffline &&
            encoderKind == SherpaAsrEncoderKind.streaming);
    final detected = matchAsrProfile(
      isStreaming: streamingEvidence,
      encoderPath: encoderPath,
      tokensPath: tokensPath,
      folderName: sourceLabel,
      bundleDir: report.zipformerDir,
    );

    final explicit = targetProfileId == null
        ? null
        : AsrModelRouter.profileForIdOrLanguage(targetProfileId);

    // M4U-IMPORT-002 — bộ export NVIDIA NeMo (Parakeet TDT) có layout
    // `encoder-model*.onnx` + `decoder_joint-model*.onnx` + `nemo128.onnx` +
    // `vocab.txt`: decoder GỘP sẵn joint, mel-filter nằm riêng. sherpa-onnx
    // cần decoder + joiner TÁCH RIÊNG ⇒ bộ này KHÔNG nạp được.
    //
    // KHÔNG báo "thiếu joiner/tokens" oan (file user có ĐỦ, chỉ là layout
    // khác) — báo rõ cần bộ nào + đường tải. Check TRƯỚC mọi nhánh
    // profile (kể cả "không nhận diện được") vì layout này không map được
    // profile nào một cách chắc chắn.
    if (zip?.isNeMoExport ?? false) {
      debugPrint(
        '⚠️ ASR import: bộ export NVIDIA NeMo (decoder_joint/nemo128) — '
        'sherpa-onnx cần encoder+decoder+joiner+tokens tách riêng.',
      );
      return SherpaAsrImportResult(
        status: SherpaAsrImportStatus.unsupportedLayout,
        profile: explicit,
        detectedProfile: detected,
        encoderKind: encoderKind,
        contentRecognized: true,
        detectedKinds: report.kinds,
        sourceFileCount: listing.length,
        missingRoles: const [],
        detail: 'nemo-export:${zip?.decoder?.name ?? ''}',
        // PSRC-34: nói cho người dùng biết app đã nhận ra những file nào.
        layoutFiles: ModelBundleScanner.neMoExportLayoutFiles(listing),
      );
    }

    // Sai lệch chặn cứng: kind ONNX nói ngược lại profile đích.
    SherpaAsrProfile? target = explicit ?? detected;
    if (target == null) {
      return SherpaAsrImportResult(
        status: SherpaAsrImportStatus.unknownProfile,
        detectedProfile: detected,
        encoderKind: encoderKind,
        contentRecognized: false,
        sourceFileCount: listing.length,
      );
    }
    // Explicitly selecting English cannot override a clearly named ZH/FR/…
    // streaming model. With unnamed files keep the existing explicit-import
    // escape hatch, but do not infer a language from the streaming flag.
    // ASR-CATALOG: chấp nhận khi foreign language CHÍNH LÀ ngôn ngữ của
    // target (auto-detect bundle fr → profile fr) — chỉ chặn khi mâu thuẫn
    // (vd bundle fr nhưng target EN).
    final streamingLeafNames = [
      if (encoderPath != null) p.basename(encoderPath),
      if (sourceLabel.isNotEmpty) _leafName(sourceLabel),
      if (report.zipformerDir != null) _leafName(report.zipformerDir!),
    ].join(' ').toLowerCase();
    final foreignLanguage = _nonEnglishStreamingHint(streamingLeafNames);
    if (streamingEvidence &&
        target.isStreaming &&
        foreignLanguage != null &&
        !target.languages.contains(foreignLanguage)) {
      return SherpaAsrImportResult(
        status: SherpaAsrImportStatus.profileMismatch,
        profile: target,
        encoderKind: encoderKind,
        contentRecognized: false,
        sourceFileCount: listing.length,
        detail: 'streaming-language:$foreignLanguage',
      );
    }
    if (streamingEvidence && !target.isStreaming) {
      return SherpaAsrImportResult(
        status: SherpaAsrImportStatus.profileMismatch,
        profile: target,
        detectedProfile: detected,
        encoderKind: encoderKind,
        contentRecognized: detected != null,
        sourceFileCount: listing.length,
      );
    }
    if (encoderKind == SherpaAsrEncoderKind.nonStreaming && target.isStreaming) {
      return SherpaAsrImportResult(
        status: SherpaAsrImportStatus.profileMismatch,
        profile: target,
        detectedProfile: detected,
        encoderKind: encoderKind,
        contentRecognized: detected != null,
        sourceFileCount: listing.length,
      );
    }
    if (detected != null && detected.id != target.id) {
      return SherpaAsrImportResult(
        status: SherpaAsrImportStatus.profileMismatch,
        profile: target,
        detectedProfile: detected,
        encoderKind: encoderKind,
        contentRecognized: true,
      );
    }

    // Nếu user chủ động chọn target profile từ trước (bấm Import đúng thẻ profile)
    // và không có mâu thuẫn cứng (ví dụ: profile non-streaming nhưng encoder rõ ràng streaming),
    // thì tôn trọng profile mà user đã chỉ định, không từ chối vì thiếu keyword tên/tokens.
    if (encoderKind == SherpaAsrEncoderKind.unknown) {
      final nameHaystack = '$sourceLabel ${encoderPath ?? ''}';
      // M4U-IMPORT-003: bộ NeMo/Parakeet có bằng chứng HỌ MODEL riêng
      // (metadata ONNX ở cuối file + tên bundle) ⇒ không cần heuristic
      // "tokens có dấu tiếng Việt" để chứng minh bundle thuộc profile này.
      final familyEvidence = (encoderPath != null &&
              isNeMoTransducerEncoder(encoderPath)) ||
          _leafHasStrongParakeetMarker([
            if (report.zipformerDir != null) _leafName(report.zipformerDir!),
            if (sourceLabel.isNotEmpty) _leafName(sourceLabel),
          ].join(' ').toLowerCase());
      final evidenceForTarget = target.isStreaming
          ? nameLooksStreamingModel(nameHaystack)
          : (asrTokensLookVietnamese(tokensPath) ||
              _nameLooksLanguage(nameHaystack, 'vi') ||
              familyEvidence);
      if (!evidenceForTarget && explicit == null) {
        return SherpaAsrImportResult(
          status: SherpaAsrImportStatus.unknownProfile,
          detectedProfile: detected,
          encoderKind: encoderKind,
          contentRecognized: false,
          sourceFileCount: listing.length,
          detail: 'Không đọc được metadata ONNX và không có bằng chứng '
              'ngôn ngữ/loại model cho profile ${target.id}',
        );
      }
    }

    // M4U-IMPORT-002 — bộ export NVIDIA NeMo (Parakeet TDT) đã được chặn ở
    // trên (ngay sau khi resolve profile) — tới đây là layout chuẩn
    // sherpa-onnx.
    final docs = await _documents();
    final destDir = p.join(docs, asrFolderName, target.id);
    await Directory(destDir).create(recursive: true);

    var copied = 0;
    var archivePath = '';

    if (zip != null) {
      // Copy ĐÚNG bộ scanner chọn (1 thư mục) — không trộn file của nhiều
      // model/phiên bản khác nhau trong cùng folder nguồn.
      for (final f in [
        zip.encoder,
        zip.decoder,
        zip.joiner,
        zip.tokens,
        zip.bpeVocab,
      ]) {
        if (f == null) continue;
        final dest = p.join(destDir, p.basename(f.path));
        if (await _copyListingFile(f.path, dest, namedBytes: namedBytes)) copied++;
      }
    } else {
      // Không group được — giữ vòng lặp cũ (tên rộng) cho file lẻ user chọn.
      for (final path in listing) {
        final name = p.basename(path).toLowerCase();
        if (name.endsWith('.tar.bz2') || name.endsWith('.zip')) {
          archivePath = path;
          continue;
        }
        if (name == 'tokens.txt' ||
            name.endsWith('_tokens.txt') ||
            (name.contains('tokens') && name.endsWith('.txt')) ||
            name == 'bpe.vocab' ||
            name.endsWith('.onnx')) {
          final dest = p.join(destDir, p.basename(path));
          if (await _copyListingFile(path, dest, namedBytes: namedBytes)) copied++;
        }
      }
    }
    if (zip == null && archivePath.isEmpty) {
      for (final a in report.archives) {
        archivePath = a.path;
        break;
      }
    }

    // Giải nén khi KHÔNG có nhóm model đầy đủ từ file lẻ. Trước đây điều kiện
    // là `copied == 0`, nên chọn kèm 1 file lẻ (vd `tokens.txt` cạnh archive)
    // làm archive bị bỏ qua → báo thiếu file oan.
    if (zip == null && archivePath.isNotEmpty) {
      // IN4-16: đường bytes (SAF) — ghi archive ra file tạm rồi giải nén.
      String archiveOnDisk = archivePath;
      File? tmpArchive;
      try {
        if (namedBytes != null) {
          final b = namedBytes[archivePath] ??
              namedBytes[p.basename(archivePath)];
          if (b == null || b.isEmpty) {
            return SherpaAsrImportResult(
              status: SherpaAsrImportStatus.failed,
              profile: target,
              detectedProfile: detected,
              encoderKind: encoderKind,
              contentRecognized: detected != null,
              detectedKinds: report.kinds,
              detail: 'Không đọc được bytes của archive',
            );
          }
          tmpArchive = File(
              p.join(await _documents(), 'downloads', 'asr_named_${p.basename(archivePath)}'));
          await tmpArchive.parent.create(recursive: true);
          await tmpArchive.writeAsBytes(b, flush: true);
          archiveOnDisk = tmpArchive.path;
        }
        if (archiveOnDisk.toLowerCase().endsWith('.tar.bz2')) {
          await _extractTarBz2(archiveOnDisk, destDir);
        } else if (archiveOnDisk.toLowerCase().endsWith('.zip')) {
          await _extractZip(archiveOnDisk, destDir);
        }
      } catch (e) {
        return SherpaAsrImportResult(
          status: SherpaAsrImportStatus.failed,
          profile: target,
          detectedProfile: detected,
          encoderKind: encoderKind,
          contentRecognized: detected != null,
          detectedKinds: report.kinds,
          sourceFileCount: listing.length,
          detail: 'Giải nén archive thất bại: $e',
        );
      } finally {
        try {
          if (tmpArchive != null) await tmpArchive!.delete();
        } catch (_) {}
      }
    }

    await rescan();
    final installed = _findAsrModelInDirSync(destDir);
    if (installed == null) {
      // Báo thiếu CHÍNH XÁC: quét lại thư mục đích — role nào chưa có thì
      // nêu tên role + tên file mẫu (I4U18-MODEL-IMPORT-001).
      //
      // M4U-IMPORT-002: mọi file trong thư mục đích là CÙNG một bộ model
      // (do ta vừa copy) ⇒ KHÔNG group theo thư mục con, nếu không sẽ mất
      // role và báo thiếu oan.
      final destScan = ModelBundleScanner.scan(
        [
          for (final path in await _walkPaths(destDir))
            ScannedFile(_toScanPath(path), sizeBytes: _safeLength(path)),
        ],
        groupByDirectory: false,
      );
      final missing = destScan.zipformer?.missingRoles ??
          zip?.missingRoles ??
          const [
            'encoder (encoder*.onnx)',
            'decoder (decoder*.onnx)',
            'joiner (joiner*.onnx)',
            'tokens (tokens.txt)',
          ];
      debugPrint('⚠️ ASR import thiếu file: ${missing.join(', ')}');
      return SherpaAsrImportResult(
        status: SherpaAsrImportStatus.incompleteFiles,
        profile: target,
        detectedProfile: detected,
        encoderKind: encoderKind,
        contentRecognized: detected != null || zip != null,
        missingRoles: List<String>.from(missing),
        detectedKinds: report.kinds,
        sourceFileCount: listing.length,
        detail: sourceLabel,
      );
    }
    // Model vừa cài: loại encoder thực tế lấy từ file đã copy (nguồn sự thật
    // cho route Online/Offline).
    return SherpaAsrImportResult(
      status: SherpaAsrImportStatus.imported,
      profile: target,
      detectedProfile: detected,
      encoderKind: detectedKindFor(installed),
      contentRecognized: detected != null || explicit != null,
      sourceFileCount: listing.length,
      detail: destDir,
    );
  }

  /// Loại encoder của model đã nằm trên máy.
  static SherpaAsrEncoderKind detectedKindFor(SherpaModelPaths paths) =>
      detectEncoderKind(paths.encoder);

  // ── SILERO VAD ─────────────────────────────────────────────────────────

  Future<bool> downloadVad({int maxRetries = 2}) async {
    if (vadInfo.isReady) return true;
    if (vadInfo.isDownloading) return false;

    final token = CancelToken();
    _vadToken = token;
    _vadState.add(const SherpaModelInfo(status: SherpaModelStatus.downloading));

    try {
      final dir = await _vadDir();
      final savePath = p.join(dir, vadFileName);
      final tmpPath = '$savePath.tmp';
      String lastError = '';

      var ok = false;
      for (final url in vadDownloadUrls) {
        if (ok || token.isCancelled) break;
        var attempt = 0;
        while (attempt < maxRetries && !ok && !token.isCancelled) {
          attempt++;
          try {
            debugPrint('📥 Download $vadFileName từ: $url (lần $attempt)');
            await _dio.download(
              url,
              tmpPath,
              cancelToken: token,
              deleteOnError: true,
              onReceiveProgress: (received, total) {
                if (total > 0) {
                  _vadState.add(_vadState.value
                      .copyWith(downloadProgress: received / total));
                }
              },
            );
            final tmp = File(tmpPath);
            if (!await tmp.exists()) {
              lastError = 'Không ghi được file tạm';
              continue;
            }
            final size = tmp.lengthSync();
            final head = await tmp.openRead(0, 64).first;
            if (!isPlausibleVadFile(size, head: head)) {
              lastError =
                  'File tải về không phải model ($size bytes) — URL trả HTML/lỗi.';
              try { await tmp.delete(); } catch (_) {}
              continue;
            }
            await _replaceFile(tmpPath, savePath);
            ok = true;
          } on DioException catch (e) {
            if (CancelToken.isCancel(e)) break;
            lastError = 'HTTP ${e.response?.statusCode ?? '-'} ${e.message}';
            debugPrint('⚠️ Download VAD thất bại ($url $attempt): $lastError');
            if (attempt < maxRetries) {
              await Future.delayed(Duration(seconds: attempt * 2));
            }
          } catch (e) {
            lastError = '$e';
            debugPrint('⚠️ Download VAD error ($url $attempt): $e');
            if (attempt < maxRetries) {
              await Future.delayed(Duration(seconds: attempt * 2));
            }
          }
        }
      }

      _vadToken = null;
      if (ok) {
        await rescan();
        debugPrint('✅ Download VAD xong: $savePath');
        return true;
      }
      _vadState.add(SherpaModelInfo(
        status: SherpaModelStatus.notInstalled,
        errorMessage:
            'Không tải được $vadFileName. $lastError. Thử lại (Wi-Fi) hoặc Import '
            'file silero_vad.onnx (k2-fsa ~629KB, không phải bắt >1MB).',
      ));
      return false;
    } catch (e) {
      _vadToken = null;
      _vadState.add(SherpaModelInfo(
        status: SherpaModelStatus.error,
        errorMessage: 'Lỗi tải VAD: $e',
      ));
      return false;
    }
  }

  Future<bool> importVadFromPath(String sourcePath) async {
    try {
      final src = File(sourcePath);
      if (!await src.exists()) return false;
      final size = src.lengthSync();
      final head = await src.openRead(0, 64).first;
      if (!isPlausibleVadFile(size, head: head)) {
        debugPrint('❌ File VAD không hợp lệ ($sourcePath, $size bytes)');
        return false;
      }
      final savePath = p.join(await _vadDir(), vadFileName);
      final existing = File(savePath);
      if (await existing.exists()) await existing.delete();
      await src.copy(savePath);
      await rescan();
      debugPrint('✅ Import VAD: $savePath');
      return true;
    } catch (e) {
      debugPrint('❌ Import VAD error: $e');
      return false;
    }
  }

  void cancelVadDownload() {
    _vadToken?.cancel('User cancelled');
    _vadToken = null;
    _vadState.add(const SherpaModelInfo(status: SherpaModelStatus.notInstalled));
  }

  Future<void> deleteVad() async {
    try {
      final f = File(p.join(await _vadDir(), vadFileName));
      if (await f.exists()) await f.delete();
      await rescan();
      debugPrint('🗑️ Deleted VAD model');
    } catch (e) {
      debugPrint('⚠️ Delete VAD error: $e');
    }
  }

  // ── PIPER TTS ──────────────────────────────────────────────────────────

  Future<String> _piperDir() async {
    final dir = Directory(
        p.join(await _documents(), SherpaPiperTtsCore.modelsFolderName));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir.path;
  }

  /// espeak-ng-data đã ĐỦ để khởi tạo chưa.
  ///
  /// PSRC-187: cùng MỘT luật với `SherpaPiperTtsCore.isEspeakReady` — đủ cả
  /// 4 file espeak nạp lúc khởi tạo. Trước đây chỉ kiểm `phontab`: import lẻ
  /// vài file espeak (phontab + *_dict) được coi là "đã có phonemizer", nút
  /// tải phonemizer biến mất, và espeak `exit(1)` ở `phonindex` khi đọc.
  bool _espeakPhontabReady(String piperDir) => SherpaPiperTtsCore
      .missingEspeakFiles(
        p.join(piperDir, SherpaPiperTtsCore.espeakDataFolder),
      )
      .isEmpty;

  Future<bool> get hasEspeak async =>
      _espeakPhontabReady(await _piperDir());

  bool _isOnnxModelName(String name) => PiperImportPaths.isOnnxModelName(name);

  Future<bool> _tryCopyFile(String fromPath, String toPath) async {
    try {
      final dest = File(toPath);
      await dest.parent.create(recursive: true);
      final src = File(fromPath);
      if (src.existsSync()) {
        await src.copy(toPath);
        return true;
      }
      final bytes = await File(fromPath).readAsBytes();
      if (bytes.isEmpty) return false;
      await dest.writeAsBytes(bytes, flush: true);
      return true;
    } catch (e) {
      debugPrint('⚠️ Piper copy $fromPath → $toPath: $e');
      return false;
    }
  }

  /// Chuẩn hoá path cho scanner (posix separators — Dart `File` chấp nhận
  /// '/' trên cả Windows nên dùng lại được cho các thao tác copy).
  static String _toScanPath(String path) => ModelBundleScanner.normSep(path);

  /// Kích thước file an toàn (SAF/quyền có thể chặn stat — trả 0, không throw).
  /// Đường bytes (IN4-16): lấy kích thước từ map bytes thay vì đĩa.
  static int _safeLength(String path, {Map<String, Uint8List>? namedBytes}) {
    if (namedBytes != null) {
      final b = namedBytes[path] ?? namedBytes[p.basename(path)];
      return b == null ? 0 : b.length;
    }
    try {
      return File(path).lengthSync();
    } catch (_) {
      return 0;
    }
  }

  /// Copy 1 file của listing vào destDir — từ đĩa (`_tryCopyFile`) hoặc từ
  /// map bytes (Android SAF — IN4-16: content:// URI không đọc bằng dart:io).
  Future<bool> _copyListingFile(
    String src,
    String dest, {
    Map<String, Uint8List>? namedBytes,
  }) async {
    if (namedBytes != null) {
      final b = namedBytes[src] ?? namedBytes[p.basename(src)];
      if (b == null || b.isEmpty) return false;
      try {
        final f = File(dest);
        await f.parent.create(recursive: true);
        await f.writeAsBytes(b, flush: true);
        return true;
      } catch (e) {
        debugPrint('⚠️ ASR bytes copy $src → $dest: $e');
        return false;
      }
    }
    return _tryCopyFile(src, dest);
  }

  /// Giải nén .zip (archive package) — cửa vào cho model ZIP user nén tay
  /// (k2-fsa chính thức dùng tar.bz2; zip chỉ hỗ trợ import thủ công).
  Future<void> _extractZip(String zipPath, String destDir) async {
    // ZipDecoder vẫn giải nén trong RAM: chặn archive lớn để không lặp lại
    // đúng lỗi OOM của tar.bz2 (Parakeet/Whisper large dùng tar.bz2, zip chỉ
    // là đường import thủ công của user).
    final size = await File(zipPath).length();
    if (size > kBigArchiveBytes) {
      throw const TarBz2ExtractException(
        'File zip quá lớn để giải nén trong bộ nhớ — hãy giải nén trên máy tính '
        'rồi dùng Import thư mục.',
      );
    }
    final raw = await File(zipPath).readAsBytes();
    final archive = ZipDecoder().decodeBytes(raw);
    for (final file in archive) {
      final name = PiperImportPaths.posixRel(file.name);
      if (name.isEmpty || name == '.' || name == './') continue;
      final outPath = p.join(destDir, name);
      if (file.isDirectory || name.endsWith('/')) {
        await Directory(outPath).create(recursive: true);
        continue;
      }
      final out = File(outPath);
      await out.parent.create(recursive: true);
      final content = file.content;
      if (content is List<int>) {
        await out.writeAsBytes(content, flush: true);
      }
    }
  }

  /// Thư mục có ĐỌC ĐƯỢC không (list được).
  ///
  /// M4U-IMPORT-002: phân biệt "thư mục rỗng thật" với "app không đọc được
  /// thư mục" (Android SAF trả `content://…` ⇒ `Directory.list()` ném lỗi).
  /// Trước đây cả hai đều thành "Thư mục rỗng" ⇒ user có file thật vẫn
  /// bị báo sai, không biết phải làm gì.
  static Future<bool> _directoryReadable(String path) async {
    try {
      // `Directory.list()` ném lỗi NGAY khi thư mục không đọc được
      // (SAF `content://`, quyền, URI hỏng) — `Stream.first` dừng sau phần
      // tử đầu tiên nên không quét hết thư mục.
      await Directory(path)
          .list(followLinks: true)
          .first
          .timeout(const Duration(seconds: 15));
      return true; // có phần tử → đọc được
    } on StateError {
      // Stream hết mà KHÔNG lỗi ⇒ thư mục RỖNG (vẫn là "đọc được").
      return true;
    } catch (_) {
      return false; // lỗi quyền/URI/timeout → không đọc được
    }
  }

  Future<List<String>> _walkPaths(String root) async {
    final out = <String>[];
    Future<void> walk(Directory dir, int depth) async {
      if (depth > 12) return;
      try {
        await for (final entity in dir.list(followLinks: true)) {
          try {
            final type = await FileSystemEntity.type(entity.path);
            if (type == FileSystemEntityType.directory) {
              await walk(Directory(entity.path), depth + 1);
            } else {
              out.add(entity.path);
            }
          } catch (_) {
            out.add(entity.path);
          }
        }
      } catch (e) {
        try {
          for (final entity in dir.listSync(recursive: true, followLinks: true)) {
            out.add(entity.path);
          }
        } catch (e2) {
          debugPrint('⚠️ Piper walk ${dir.path}: $e / $e2');
        }
      }
    }

    await walk(Directory(root), 0);
    return out;
  }

  Future<int> _copyEspeakTree(Directory srcRoot) async {
    final files = await _walkPaths(srcRoot.path);
    if (files.isEmpty) return 0;
    final destRoot = Directory(
        p.join(await _piperDir(), SherpaPiperTtsCore.espeakDataFolder));
    if (!await destRoot.exists()) await destRoot.create(recursive: true);
    var n = 0;
    for (final path in files) {
      final rel = p.relative(path, from: srcRoot.path);
      final dest = p.join(destRoot.path, PiperImportPaths.posixRel(rel));
      if (await _tryCopyFile(path, dest)) n++;
    }
    return n;
  }

  Future<bool> _importEspeakNear(List<String> paths) async {
    for (final path in paths) {
      var dir = Directory(p.dirname(path));
      for (var i = 0; i < 5; i++) {
        final direct =
            Directory(p.join(dir.path, PiperImportPaths.espeakFolder));
        if (await _copyEspeakTree(direct) > 0) return true;
        try {
          for (final entity in dir.listSync()) {
            if (PiperImportPaths.looksLikeEspeakRoot(p.basename(entity.path))) {
              if (await _copyEspeakTree(Directory(entity.path)) > 0) {
                return true;
              }
            }
          }
        } catch (_) {
          final listing = await _walkPaths(dir.path);
          var copied = 0;
          for (final filePath in listing) {
            final rel = p.relative(filePath, from: dir.path);
            final tail = PiperImportPaths.espeakTail(rel);
            if (tail == null || tail == PiperImportPaths.espeakFolder) {
              continue;
            }
            final dest = p.join(await _piperDir(), tail);
            if (await _tryCopyFile(filePath, dest)) copied++;
          }
          if (copied > 0) return true;
        }
        final parent = dir.parent;
        if (parent.path == dir.path) break;
        dir = parent;
      }
    }
    return false;
  }

  Future<String> _ensureEspeakAfterImport(String prefix) async {
    await rescan();
    if (piperInfo.espeakInstalled) return prefix;
    final fetched = await downloadEspeakData();
    await rescan();
    if (piperInfo.espeakInstalled) {
      return '$prefix · đã tải espeak-ng-data (phonemizer dùng chung mọi giọng)';
    }
    // I4U18-MODEL-IMPORT-001 — nêu ĐÚNG file còn thiếu thay vì báo chung
    // "thiếu dữ liệu": phonemizer tối thiểu là espeak-ng-data/phontab.
    return '$prefix · ⚠️ thiếu espeak-ng-data/phontab (phonemizer bắt buộc) '
        '— $fetched';
  }

  /// Download k2-fsa `espeak-ng-data.tar.bz2` (shared phonemizer). User-tap only.
  Future<String> downloadEspeakData() async {
    if (await hasEspeak) return 'espeak-ng-data đã có';
    if (piperInfo.isDownloading) {
      return 'Đang tải Piper — đợi xong rồi bấm Tải phonemizer.';
    }

    final token = CancelToken();
    _piperToken = token;
    _piperState.add(_piperState.value.copyWith(
      status: SherpaModelStatus.downloading,
      clearError: true,
    ));

    try {
      final docs = await _documents();
      final downloadsDir = Directory(p.join(docs, 'downloads'));
      if (!await downloadsDir.exists()) {
        await downloadsDir.create(recursive: true);
      }
      final savePath = p.join(downloadsDir.path, 'espeak-ng-data.tar.bz2');
      final tmpPath = '$savePath.tmp';
      String lastError = '';
      var ok = false;

      for (final url in espeakArchiveUrls) {
        if (ok || token.isCancelled) break;
        try {
          debugPrint('📥 Download espeak-ng-data từ: $url');
          await _dio.download(
            url,
            tmpPath,
            cancelToken: token,
            deleteOnError: true,
            onReceiveProgress: (received, total) {
              if (total > 0) {
                _piperState.add(_piperState.value
                    .copyWith(downloadProgress: received / total));
              }
            },
          );
          final tmp = File(tmpPath);
          if (!await tmp.exists() || tmp.lengthSync() < 20 * 1024) {
            lastError =
                'Archive quá nhỏ (${tmp.existsSync() ? tmp.lengthSync() : 0} bytes)';
            try {
              await tmp.delete();
            } catch (_) {}
            continue;
          }
          await _replaceFile(tmpPath, savePath);
          ok = true;
        } on DioException catch (e) {
          if (CancelToken.isCancel(e)) break;
          lastError = 'HTTP ${e.response?.statusCode ?? '-'} ${e.message}';
        } catch (e) {
          lastError = '$e';
        }
      }

      if (!ok) {
        _piperState.add(_piperState.value.copyWith(
          status: SherpaModelStatus.notInstalled,
          errorMessage:
              'Không tải được espeak-ng-data. $lastError. Thử Wi-Fi.',
        ));
        return 'Không tải được espeak-ng-data. $lastError';
      }

      final extractDir = p.join(downloadsDir.path, 'espeak-ng-data-extracted');
      final extract = Directory(extractDir);
      if (await extract.exists()) await extract.delete(recursive: true);
      await extract.create(recursive: true);
      await _extractTarBz2(savePath, extractDir);

      var src = Directory(p.join(extractDir, PiperImportPaths.espeakFolder));
      if (!src.existsSync()) {
        final listing = await _walkPaths(extractDir);
        for (final f in listing) {
          if (p.basename(f).toLowerCase() == 'phontab') {
            src = Directory(p.dirname(f));
            break;
          }
        }
      }
      final copied = await _copyEspeakTree(src);
      try {
        await File(savePath).delete();
      } catch (_) {}
      try {
        await extract.delete(recursive: true);
      } catch (_) {}

      await rescan();
      if (copied > 0 && piperInfo.espeakInstalled) {
        debugPrint('✅ espeak-ng-data: $copied files');
        return '✅ Đã cài espeak-ng-data ($copied file)';
      }
      return 'Giải nén espeak nhưng không thấy phontab';
    } catch (e) {
      _piperState.add(_piperState.value.copyWith(
        status: SherpaModelStatus.error,
        errorMessage: 'Lỗi tải espeak-ng-data: $e',
      ));
      return 'Lỗi tải espeak-ng-data: $e';
    } finally {
      _piperToken = null;
      if (_piperState.value.isDownloading) await rescan();
    }
  }

  /// Copy named blobs (Android SAF often has bytes but no readable path).
  Future<String> importPiperNamedBytes(Map<String, Uint8List> files) async {
    if (files.isEmpty) return 'Chưa chọn file nào';
    final destDir = await _piperDir();
    var onnx = 0;
    Uint8List? archive;
    var archiveName = '';
    for (final entry in files.entries) {
      final name = p.basename(entry.key);
      final bytes = entry.value;
      if (bytes.isEmpty) continue;
      if (PiperImportPaths.isPiperArchiveName(name) && archive == null) {
        archive = bytes;
        archiveName = name;
        continue;
      }
      if (PiperImportPaths.isEspeakLeafName(name)) {
        final dest = File(p.join(destDir, PiperImportPaths.espeakFolder, name));
        await dest.parent.create(recursive: true);
        await dest.writeAsBytes(bytes, flush: true);
        continue;
      }
      if (!_isOnnxModelName(name) &&
          !PiperImportPaths.isTokensName(name) &&
          !PiperImportPaths.isOnnxJsonName(name)) {
        continue;
      }
      final dest = File(p.join(destDir, name));
      await dest.writeAsBytes(bytes, flush: true);
      if (_isOnnxModelName(name)) onnx++;
    }
    if (onnx == 0 && archive != null) {
      final extractDir = p.join(destDir, '_archive_extract');
      await Directory(extractDir).create(recursive: true);
      final tmp = File(p.join(extractDir, archiveName));
      await tmp.writeAsBytes(archive, flush: true);
      if (archiveName.toLowerCase().endsWith('.tar.bz2')) {
        await _extractTarBz2(tmp.path, extractDir);
      }
      return importPiperFolder(extractDir);
    }
    if (onnx == 0) {
      // Scanner thống nhất: nhận diện user chọn nhầm loại model (Zipformer /
      // VAD / Whisper / espeak lẻ) → chỉ đúng thẻ thay vì báo chung chung.
      final hint = _wrongBundleHint(_scanNames(files));
      if (hint != null) return hint;
      return 'Thiếu file .onnx — chọn .onnx + tokens.txt (và .onnx.json nếu có).';
    }
    return _completePiperImport(destDir, '✅ Đã import $onnx file model');
  }

  Future<String> importPiperFiles(List<String> paths) async {
    if (paths.isEmpty) return 'Chưa chọn file nào';
    final destDir = await _piperDir();
    var onnx = 0;
    var archivePath = '';
    for (final path in paths) {
      final name = p.basename(path);
      if (PiperImportPaths.isPiperArchiveName(name) && archivePath.isEmpty) {
        archivePath = path;
        continue;
      }
      if (PiperImportPaths.isEspeakLeafName(name)) {
        await _tryCopyFile(
          path,
          p.join(destDir, PiperImportPaths.espeakFolder, name),
        );
        continue;
      }
      if (!_isOnnxModelName(name) &&
          !PiperImportPaths.isTokensName(name) &&
          !PiperImportPaths.isOnnxJsonName(name)) {
        continue;
      }
      final ok = await _tryCopyFile(path, p.join(destDir, name));
      if (ok && _isOnnxModelName(name)) onnx++;
    }
    if (onnx == 0 && archivePath.isNotEmpty) {
      try {
        final extractDir = p.join(
          p.dirname(archivePath),
          '${p.basename(archivePath)}-extracted',
        );
        await Directory(extractDir).create(recursive: true);
        if (archivePath.toLowerCase().endsWith('.tar.bz2')) {
          await _extractTarBz2(archivePath, extractDir);
        }
        return importPiperFolder(extractDir);
      } catch (e) {
        return 'Có archive nhưng không giải nén được: $e';
      }
    }
    if (onnx == 0) {
      final hint = _wrongBundleHint(ModelBundleScanner.scan([
        for (final path in paths)
          ScannedFile(_toScanPath(path), sizeBytes: _safeLength(path)),
      ]));
      if (hint != null) return hint;
      return 'Thiếu file .onnx — chọn cả bộ (onnx + tokens [+ json]). '
          'espeak-ng-data lấy tự động nếu nằm cạnh file.';
    }
    await _importEspeakNear(paths);
    return _completePiperImport(destDir, '✅ Đã import $onnx file model');
  }

  Future<String> importPiperFolder(String folderPath) async {
    var dir = Directory(folderPath);
    if (!await dir.exists()) return 'Thư mục không tồn tại';

    if (PiperImportPaths.looksLikeEspeakRoot(p.basename(dir.path))) {
      await _copyEspeakTree(dir);
      dir = dir.parent;
    }

    final destDir = await _piperDir();
    var copiedOnnx = 0;
    var copiedTokens = 0;
    var copiedJson = 0;
    var copiedEspeak = 0;
    final seen = <String>[];
    var archivePath = '';

    final listing = await _walkPaths(dir.path);
    for (final path in listing) {
      final name = p.basename(path);
      final rel = p.relative(path, from: dir.path);
      if (seen.length < 24) seen.add(PiperImportPaths.posixRel(rel));

      final espeakTail = PiperImportPaths.espeakTail(rel);
      if (espeakTail != null && espeakTail != PiperImportPaths.espeakFolder) {
        final dest = p.join(destDir, espeakTail);
        if (await _tryCopyFile(path, dest)) copiedEspeak++;
        continue;
      }

      if (_isOnnxModelName(name)) {
        if (await _tryCopyFile(path, p.join(destDir, name))) copiedOnnx++;
      } else if (PiperImportPaths.isTokensName(name)) {
        if (await _tryCopyFile(path, p.join(destDir, name))) copiedTokens++;
      } else if (PiperImportPaths.isOnnxJsonName(name)) {
        if (await _tryCopyFile(path, p.join(destDir, name))) copiedJson++;
      } else if (PiperImportPaths.isPiperArchiveName(name) &&
          archivePath.isEmpty) {
        archivePath = path;
      }
    }

    if (copiedOnnx == 0 && archivePath.isNotEmpty) {
      try {
        final extractDir = p.join(
          p.dirname(archivePath),
          '${p.basename(archivePath)}-extracted',
        );
        await Directory(extractDir).create(recursive: true);
        if (archivePath.toLowerCase().endsWith('.tar.bz2')) {
          await _extractTarBz2(archivePath, extractDir);
        }
        return importPiperFolder(extractDir);
      } catch (e) {
        return 'Có archive nhưng không giải nén được: $e';
      }
    }

    if (copiedOnnx == 0) {
      final parent = dir.parent;
      if (parent.path != dir.path) {
        final parentListing = await _walkPaths(parent.path);
        final parentOnnx = parentListing
            .where((f) => _isOnnxModelName(p.basename(f)))
            .toList();
        if (parentOnnx.isNotEmpty) {
          return importPiperFolder(parent.path);
        }
      }
      if (seen.isEmpty) {
        return '$safEmptyPrefix$folderPath';
      }
      // I4U18-MODEL-IMPORT-001 — trước khi báo "không thấy .onnx": nhận diện
      // thư mục thật sự là loại model NÀO để chỉ user đúng thẻ import
      // (bộ Zipformer/Whisper/VAD vào thẻ Piper từng báo mơ hồ).
      final report = ModelBundleScanner.scan([
        for (final path in listing)
          ScannedFile(_toScanPath(p.relative(path, from: dir.path)),
              sizeBytes: _safeLength(path)),
      ]);
      final hint = _wrongBundleHint(report);
      if (hint != null) return hint;
      if (report.piperVoices.isNotEmpty) {
        return 'Phát hiện ${report.piperVoices.length} file .onnx '
            '(${report.piperVoices.map((v) => v.onnx.name).take(3).join(', ')}) '
            'nhưng không đọc/copy được — kiểm tra quyền truy cập thư mục rồi '
            'thử lại, hoặc dùng Import file.';
      }
      return 'Không tìm thấy file .onnx trong "$folderPath". '
          'App thấy: ${seen.join(', ')}. '
          'Hãy Import file (.onnx + tokens.txt) hoặc Tải phonemizer.';
    }

    if (copiedEspeak == 0) {
      await _importEspeakNear(listing);
    }

    debugPrint(
        '✅ Import Piper folder: $copiedOnnx onnx, $copiedTokens tokens, '
        '$copiedJson json, $copiedEspeak espeak files');
    return _completePiperImport(
      destDir,
      '✅ Đã import $copiedOnnx file model, $copiedTokens tokens, '
      '$copiedJson config',
    );
  }

  /// Gợi ý đúng thẻ import khi user chọn nhầm loại bundle vào thẻ Piper
  /// (I4U18-MODEL-IMPORT-001 — scanner thống nhất phân loại nguyên folder).
  String? _wrongBundleHint(ModelBundleReport report) {
    final kinds = report.kinds;
    if (kinds.contains(ModelBundleKind.zipformerAsr)) {
      if (report.zipformer?.isNeMoExport ?? false) {
        return 'Đây là bộ STT Parakeet/NeMo (encoder + decoder_joint + nemo128 + '
            'vocab.txt) — không phải giọng Piper. Hãy bấm Import ở mục STT '
            '(Parakeet).';
      }
      return 'Đây là bộ STT Zipformer (encoder/decoder/joiner + tokens.txt) '
          '— không phải giọng Piper. Hãy bấm Import ở mục "5. STT Offline — '
          'Zipformer".';
    }
    if (kinds.contains(ModelBundleKind.sileroVad)) {
      return 'Đây là model Silero VAD (silero_vad.onnx) — hãy bấm Import ở '
          'mục "2. VAD — Silero".';
    }
    if (kinds.contains(ModelBundleKind.whisperGgml)) {
      return 'Đây là model Whisper (ggml-*.bin) — hãy bấm Import ở mục '
          '"1. STT — Whisper" tương ứng với level model.';
    }
    return null;
  }

  /// Báo cáo scanner từ map tên-file → bytes (đường import SAF named-bytes).
  static ModelBundleReport _scanNames(Map<String, List<int>> files) =>
      ModelBundleScanner.scan([
        for (final entry in files.entries)
          ScannedFile(ModelBundleScanner.normSep(entry.key),
              sizeBytes: entry.value.length),
      ]);

  /// Hoàn tất import Piper (folder/file/named-bytes đều gọi):
  ///
  /// FIX IMPORT-TTS-001 — trước đây import kiểu HuggingFace (chỉ .onnx +
  /// .onnx.json, KHÔNG có tokens.txt) báo "✅ Đã import" nhưng giọng không
  /// bao giờ hiện trong thẻ "3. TTS" (discoverVoices bỏ qua onnx thiếu
  /// tokens ⇒ UI vẫn "Chưa có giọng Piper. Bấm Tải giọng").
  ///
  /// Giờ: mọi onnx thiếu tokens sẽ được đảm bảo tokens dùng chung (tokens
  /// giọng khác trong máy, hoặc tải fallback k2-fsa — tokens espeak giống
  /// nhau cho mọi giọng vits-piper), rồi rescan để UI cập nhật NGAY.
  Future<String> _completePiperImport(String destDir, String okMessage) async {
    final missingTokens = <String>[];
    try {
      for (final entity in Directory(destDir).listSync(followLinks: true)) {
        final name = p.basename(entity.path);
        if (!PiperImportPaths.isOnnxModelName(name)) continue;
        final stem = name.substring(0, name.length - '.onnx'.length);
        final named = File(p.join(destDir, '${stem}_tokens.txt'));
        final shared = File(p.join(destDir, 'tokens.txt'));
        // M4U-IMPORT-002 — bộ Piper MỚI (piper 1.0.0) CHỈ có `<voice>.onnx`
        // + `<voice>.onnx.json`, KHÔNG có tokens.txt: bảng phoneme nằm trong
        // `phoneme_id_map` của config ⇒ sinh tokens.txt luôn (không cần tải
        // file ngoài, không báo "thiếu tokens.txt" oan).
        await _generatePiperTokensFromConfig(destDir, stem);
        // Ngưỡng CHUNG với `discoverVoices` (kMinPiperTokensBytes): tokens rỗng
        // / cắt ⇒ coi như THIẾU để lấy lại, đừng để app báo "import OK" rồi
        // phát ra tiếng rỗng.
        final hasTokens =
            (named.existsSync() && named.lengthSync() >= kMinPiperTokensBytes) ||
                (shared.existsSync() &&
                    shared.lengthSync() >= kMinPiperTokensBytes);
        if (!hasTokens) {
          await _ensurePiperTokens(destDir, stem);
          if (!(named.existsSync() &&
              named.lengthSync() >= kMinPiperTokensBytes)) {
            missingTokens.add(stem);
          }
        }
      }
    } catch (e) {
      debugPrint('⚠️ _completePiperImport tokens check: $e');
    }

    await _normalizeSharedTokens(destDir);
    // Rescan trước khi soạn message ⇒ số giọng phản ánh đúng đĩa.
    await rescan();
    final voiceCount = piperInfo.voices.length;

    var message = okMessage;
    if (missingTokens.isEmpty) {
      message = '✅ Đã import xong — $voiceCount giọng Piper khả dụng';
    } else {
      message = '$okMessage — ⚠️ ${missingTokens.length} giọng thiếu '
          'tokens.txt (không lấy được tokens dùng chung): hãy import kèm '
          'tokens.txt hoặc bấm Tải giọng.';
    }
    return _ensureEspeakAfterImport(message);
  }

  Future<void> _normalizeSharedTokens(String destDir) async {
    final dir = Directory(destDir);
    if (!dir.existsSync()) return;
    final onnxStems = <String>[];
    for (final entity in dir.listSync()) {
      final name = p.basename(entity.path);
      if (_isOnnxModelName(name)) {
        onnxStems.add(name.substring(0, name.length - '.onnx'.length));
      }
    }
    final shared = File(p.join(destDir, 'tokens.txt'));
    if (!shared.existsSync() || onnxStems.isEmpty) return;
    for (final stem in onnxStems) {
      final named = File(p.join(destDir, '${stem}_tokens.txt'));
      if (!named.existsSync()) {
        await shared.copy(named.path);
      }
    }
  }

  /// Tải bundle + tự giải nén + cài vào sherpa_piper_models.
  /// Ưu tiên k2-fsa tar.bz2; nếu 404 thì HuggingFace rhasspy/piper-voices.
  Future<String?> downloadPiperBundle({
    required String voice,
  }) async {
    if (piperInfo.isDownloading) return null;

    final token = CancelToken();
    _piperToken = token;
    _piperState.add(_piperState.value.copyWith(
        status: SherpaModelStatus.downloading, clearError: true));

    try {
      final fromK2 = await _downloadPiperK2Fsa(voice, token);
      if (fromK2 != null) return fromK2;
      if (token.isCancelled) return null;

      final fromHf = await _downloadPiperHuggingFace(voice, token);
      if (fromHf != null) return fromHf;

      _piperState.add(SherpaPiperInfo(
        espeakInstalled: _piperState.value.espeakInstalled,
        voices: _piperState.value.voices,
        errorMessage:
            'Could not download Piper $voice (k2-fsa + HuggingFace). '
            'Use Wi-Fi and try again.',
      ));
      return null;
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) {
        _piperState.add(_piperState.value
            .copyWith(status: SherpaModelStatus.notInstalled, clearError: true));
        return null;
      }
      _piperState.add(SherpaPiperInfo(
        espeakInstalled: _piperState.value.espeakInstalled,
        voices: _piperState.value.voices,
        errorMessage:
            'Could not download Piper (HTTP ${e.response?.statusCode ?? '-'}). '
            'Use Wi-Fi and try again.',
      ));
      return null;
    } catch (e) {
      _piperState.add(SherpaPiperInfo(
        espeakInstalled: _piperState.value.espeakInstalled,
        voices: _piperState.value.voices,
        errorMessage: 'Piper download/install error: $e',
      ));
      return null;
    } finally {
      _piperToken = null;
      if (_piperState.value.isDownloading) {
        await rescan();
      }
    }
  }

  Future<String?> _downloadPiperK2Fsa(String voice, CancelToken token) async {
    final url = piperBundleUrl(voice);
    final docs = await _documents();
    final downloadsDir = Directory(p.join(docs, 'downloads'));
    if (!await downloadsDir.exists()) {
      await downloadsDir.create(recursive: true);
    }
    final fileName = 'vits-piper-$voice.tar.bz2';
    final savePath = p.join(downloadsDir.path, fileName);
    final tmpPath = '$savePath.tmp';

    debugPrint('📥 Piper k2-fsa $voice: $url');
    try {
      await _dio.download(
        url,
        tmpPath,
        cancelToken: token,
        deleteOnError: true,
        onReceiveProgress: (received, total) {
          if (total > 0) {
            _piperState.add(_piperState.value
                .copyWith(downloadProgress: received / total * 0.9));
          }
        },
      );
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      debugPrint('⚠️ k2-fsa Piper miss: ${e.response?.statusCode}');
      try {
        await File(tmpPath).delete();
      } catch (_) {}
      return null;
    }

    final tmp = File(tmpPath);
    if (!await tmp.exists() || tmp.lengthSync() < 1000000) {
      try {
        await tmp.delete();
      } catch (_) {}
      return null;
    }
    await _replaceFile(tmpPath, savePath);

    final extractDir =
        p.join(downloadsDir.path, 'vits-piper-$voice-extracted');
    final extract = Directory(extractDir);
    if (await extract.exists()) {
      await extract.delete(recursive: true);
    }
    await extract.create(recursive: true);
    await _extractTarBz2(savePath, extractDir);

    final msg = await importPiperFolder(extractDir);
    try {
      await File(savePath).delete();
    } catch (_) {}
    try {
      await extract.delete(recursive: true);
    } catch (_) {}
    if (!msg.startsWith('✅')) return null;
    await rescan();
    return await _piperDir();
  }

  Future<String?> _downloadPiperHuggingFace(
    String voice,
    CancelToken token,
  ) async {
    final offer = PiperVoiceCatalog.byId(voice);
    if (offer == null) return null;

    final destDir = await _piperDir();
    final onnxDest = p.join(destDir, '${offer.id}.onnx');
    final jsonDest = p.join(destDir, '${offer.id}.onnx.json');
    final tmpOnnx = '$onnxDest.tmp';
    final tmpJson = '$jsonDest.tmp';

    debugPrint('📥 Piper HuggingFace ${offer.id}: ${offer.hfOnnxUrl}');
    await _dio.download(
      offer.hfOnnxUrl,
      tmpOnnx,
      cancelToken: token,
      deleteOnError: true,
      onReceiveProgress: (received, total) {
        if (total > 0) {
          _piperState.add(_piperState.value
              .copyWith(downloadProgress: received / total));
        }
      },
    );
    final onnxFile = File(tmpOnnx);
    if (!await onnxFile.exists() || onnxFile.lengthSync() < 1024 * 1024) {
      try {
        await onnxFile.delete();
      } catch (_) {}
      return null;
    }
    await _replaceFile(tmpOnnx, onnxDest);

    try {
      await _dio.download(
        offer.hfJsonUrl,
        tmpJson,
        cancelToken: token,
        deleteOnError: true,
      );
      final jf = File(tmpJson);
      if (await jf.exists() && jf.lengthSync() > 64) {
        await _replaceFile(tmpJson, jsonDest);
      }
    } catch (e) {
      debugPrint('⚠️ Piper json optional: $e');
    }

    await _ensurePiperTokens(destDir, offer.id);
    await _ensureEspeakAfterImport('HF');
    await rescan();
    if (piperInfo.voices.any((v) => v.name == offer.id)) {
      return destDir;
    }
    return destDir;
  }

  /// Sinh `<stem>_tokens.txt` từ `phoneme_id_map` trong config `<stem>.onnx.json`.
  ///
  /// M4U-IMPORT-002 — bộ Piper đời mới (piper 1.0.0, ví dụ
  /// `rhasspy/piper-voices`) chỉ có `<voice>.onnx` + `<voice>.onnx.json`:
  /// KHÔNG có `tokens.txt` (bảng phoneme nằm trong JSON). Format tokens.txt
  /// của sherpa-onnx là `<symbol> <id>` mỗi dòng ⇒ sinh lại từ
  /// `phoneme_id_map` (giá trị có thể là số hoặc mảng `[id]`) ⇒ giọng dùng
  /// được ngay, KHÔNG cần tải tokens.txt từ mạng.
  ///
  /// Trả null nếu không có config / không có map ⇒ caller giữ đường tải
  /// fallback như cũ.
  Future<void> _generatePiperTokensFromConfig(
    String destDir,
    String stem,
  ) async {
    final named = File(p.join(destDir, '${stem}_tokens.txt'));
    try {
      // Đã có tokens hợp lệ → giữ nguyên (bundle có sẵn tokens.txt).
      if (named.existsSync() && named.lengthSync() >= kMinPiperTokensBytes) {
        return;
      }
      final config = File(p.join(destDir, '$stem.onnx.json'));
      if (!config.existsSync()) return;
      final body =
          PiperImportPaths.tokensFromPiperConfigJson(config.readAsStringSync());
      if (body == null) return;
      await named.writeAsString(body);
      debugPrint(
        '✅ Sinh tokens.txt từ phoneme_id_map của $stem.onnx.json '
        '(${body.trim().split('\n').length} ký hiệu)',
      );
    } catch (e) {
      debugPrint('⚠️ Sinh tokens.txt từ config "$stem" lỗi: $e');
    }
  }

  Future<void> _ensurePiperTokens(String destDir, String voiceId) async {
    final named = File(p.join(destDir, '${voiceId}_tokens.txt'));
    final shared = File(p.join(destDir, 'tokens.txt'));
    if (named.existsSync() && named.lengthSync() > kMinPiperTokensBytes) return;
    if (shared.existsSync() && shared.lengthSync() > kMinPiperTokensBytes) {
      await shared.copy(named.path);
      return;
    }
    for (final entity in Directory(destDir).listSync()) {
      final n = p.basename(entity.path);
      if (n.endsWith('_tokens.txt') &&
          File(entity.path).lengthSync() > kMinPiperTokensBytes) {
        await File(entity.path).copy(named.path);
        return;
      }
    }
    try {
      final tmp = p.join(destDir, 'tokens.txt.tmp');
      await _dio.download(piperTokensFallbackUrl, tmp, deleteOnError: true);
      final f = File(tmp);
      if (await f.exists() && f.lengthSync() > kMinPiperTokensBytes) {
        await _replaceFile(tmp, named.path);
        // Tokens dùng chung: ghi đè file hỏng, không giữ file rác.
        if (!shared.existsSync() ||
            shared.lengthSync() < kMinPiperTokensBytes) {
          await named.copy(shared.path);
        }
      } else {
        // File tải về quá nhỏ (vd trang lỗi HTML) — KHÔNG để lại file rác.
        try {
          if (await f.exists()) await f.delete();
        } catch (_) {}
      }
    } catch (e) {
      debugPrint('⚠️ Piper tokens fallback: $e');
    }
    // M4U-IMPORT-002 — bộ Piper chỉ có `.onnx` + `.onnx.json` (KHÔNG có
    // tokens.txt) là bộ KHÔNG chạy được: tokens của Piper VITS là bảng
    // phoneme espeak (~100KB, DÙNG CHUNG mọi giọng). File tokens quá nhỏ
    // (<1KB) là file cắt/hỏng ⇒ xoá để app KHÔNG liệt kê giọng "chạy được"
    // rồi phát ra tiếng rỗng (tokens=0KB trong log init native).
    try {
      if (named.existsSync() && named.lengthSync() < kMinPiperTokensBytes) {
        await named.delete();
        debugPrint(
          '⚠️ Piper: xoá tokens.txt hỏng của "$voiceId" (<1KB) — cần '
          'tokens.txt hợp lệ (bảng phoneme espeak, dùng chung mọi giọng).',
        );
      }
      if (shared.existsSync() && shared.lengthSync() < kMinPiperTokensBytes) {
        await shared.delete();
        debugPrint('⚠️ Piper: xoá tokens.txt dùng chung hỏng (<1KB).');
      }
    } catch (e) {
      debugPrint('⚠️ Piper tokens cleanup: $e');
    }
  }

  /// Archive lớn hơn ngưỡng này giải nén trong ISOLATE, để UI không đứng
  /// hình vài chục giây (Android ANR) khi bung Parakeet/Whisper large.
  static const int kBigArchiveBytes = 48 * 1024 * 1024;

  /// Giải nén `.tar.bz2` — PARAKEET-002.
  ///
  /// Bản cũ nạp CẢ archive vào RAM rồi giải nén ra thêm một buffer nữa
  /// (`readAsBytes` + `decodeBytes` + `TarDecoder.decodeBytes`): với Parakeet
  /// (~487MB nén / ~670MB sau giải nén) đỉnh >1.1GB ⇒ Android kill tiến trình
  /// giữa lúc import — đúng hiện tượng "import một chặng thì app văng".
  ///
  /// Giờ dùng [extractTarBz2ToDirectorySync]: đọc file theo buffer, giải nén
  /// từng khối bz2 rồi ghi thẳng từng entry ra đĩa (xem
  /// `import/tar_bz2_stream_extractor.dart`), bộ nhớ ~ vài MB.
  Future<void> _extractTarBz2(String tarBz2Path, String destDir) async {
    final archive = File(tarBz2Path);
    if (!await archive.exists()) {
      throw const TarBz2ExtractException('Không tìm thấy archive để giải nén');
    }
    final length = await archive.length();
    if (length > kBigArchiveBytes) {
      // Isolate riêng: chỉ truyền 2 chuỗi đường dẫn, không truyền bytes.
      await Isolate.run(
        () => extractTarBz2ToDirectorySync(tarBz2Path, destDir),
      );
      debugPrint('📦 Giải nén ${(length / (1024 * 1024)).toStringAsFixed(0)}MB '
          'trong isolate → $destDir');
      return;
    }
    extractTarBz2ToDirectorySync(tarBz2Path, destDir);
  }

  void cancelPiperDownload() {
    _piperToken?.cancel('User cancelled');
    _piperToken = null;
    _piperState.add(_piperState.value
        .copyWith(status: SherpaModelStatus.notInstalled, clearError: true));
  }

  Future<void> deletePiperVoice(String voiceName) async {
    try {
      final dir = await _piperDir();
      for (final suffix in [
        '$voiceName.onnx',
        '${voiceName}_tokens.txt',
        '$voiceName.onnx.json',
      ]) {
        final f = File(p.join(dir, suffix));
        if (await f.exists()) await f.delete();
      }
      await rescan();
      debugPrint('🗑️ Deleted Piper voice: $voiceName');
    } catch (e) {
      debugPrint('⚠️ Delete Piper voice error: $e');
    }
  }

  Future<void> deletePiperAll() async {
    try {
      final dir = Directory(
          p.join(await _documents(), SherpaPiperTtsCore.modelsFolderName));
      if (await dir.exists()) await dir.delete(recursive: true);
      await rescan();
      debugPrint('🗑️ Deleted all Piper models');
    } catch (e) {
      debugPrint('⚠️ Delete Piper all error: $e');
    }
  }

  void dispose() {
    _vadToken?.cancel('Disposed');
    _piperToken?.cancel('Disposed');
    for (final token in _asrTokens.values) {
      token.cancel('Disposed');
    }
    _asrTokens.clear();
    _vadState.close();
    _piperState.close();
    _asrState.close();
    _instance = null;
  }
}
