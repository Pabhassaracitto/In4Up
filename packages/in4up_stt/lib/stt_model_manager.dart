import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:rxdart/rxdart.dart';

import 'models/stt_model_info.dart';
import 'utils/free_space.dart';
import 'utils/whisper_language.dart';

class SttModelManager {
  static SttModelManager? _instance;
  factory SttModelManager() => _instance ??= SttModelManager._internal();
  SttModelManager._internal();

  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(minutes: 30),
      headers: const {
        'User-Agent': 'Mozilla/5.0 (compatible; in4upApp/1.0)',
      },
    ),
  );

  static const Map<WhisperModelLevel, String> _bundledAssetPaths = {
    WhisperModelLevel.tiny: 'assets/whisper_models/ggml-tiny.bin',
    WhisperModelLevel.base: 'assets/whisper_models/ggml-base.bin',
    WhisperModelLevel.small: 'assets/whisper_models/ggml-small.bin',
    WhisperModelLevel.medium: 'assets/whisper_models/ggml-medium.bin',
    WhisperModelLevel.large: 'assets/whisper_models/ggml-large-v2.bin',
  };

  final _modelStates = <WhisperModelLevel, BehaviorSubject<SttModelInfo>>{};
  final _activeDownloads = <WhisperModelLevel, CancelToken>{};

  final Map<WhisperModelLevel, List<String>> _urlOverrides = {};
  final Map<WhisperModelLevel, List<String>> _nameOverrides = {};

  String? _modelDirectory;
  bool _initialized = false;
  Future<void>? _initialization;

  // ───────────────────────────────────────────────────────────────────────────
  // Public config
  // ───────────────────────────────────────────────────────────────────────────

  /// Gọi trước initialize().
  ///
  /// - urls: đúng 5 link bạn chỉ định cho từng model
  /// - acceptedFileNames: thêm tên file custom nếu bạn muốn app auto nhận
  void configureSources({
    Map<WhisperModelLevel, List<String>>? urls,
    Map<WhisperModelLevel, List<String>>? acceptedFileNames,
  }) {
    if (urls != null) {
      _urlOverrides
        ..clear()
        ..addAll(urls.map(
          (key, value) => MapEntry(key, _normalizeStringList(value)),
        ));
    }

    if (acceptedFileNames != null) {
      _nameOverrides
        ..clear()
        ..addAll(acceptedFileNames.map(
          (key, value) => MapEntry(key, _normalizeStringList(value)),
        ));
    }
  }

  /// Shared by facade sessions and model-management screens. Coalesce all
  /// concurrent initializations, and permit retry after a failure.
  Future<void> initialize() {
    if (_initialized) return Future.value();
    return _initialization ??= _initializeInternal();
  }

  Future<void> _initializeInternal() async {
    try {
      _ensureSubjects();
      _modelDirectory = await _resolveModelDirectory();
      debugPrint('📁 STT model dir: $_modelDirectory');

      await _seedWhisperFromDevModels();

      // ★ Chỉ SCAN, không copy - nhanh hơn nhiều
      await _scanExistingModels();

      // ★ Copy model chạy background, không await
      _copyBundledAssetsIfAvailable().then((_) {
        // Scan lại sau khi copy xong để cập nhật UI
        _scanExistingModels();
      }).catchError((e) {
        debugPrint('⚠️ Copy bundled assets error: $e');
      });

      _initialized = true;
    } finally {
      _initialization = null;
    }
  }

  Stream<SttModelInfo> watchModel(WhisperModelLevel level) {
    _ensureSubjects();
    return _modelStates[level]!.stream;
  }

  SttModelInfo getModelInfo(WhisperModelLevel level) {
    _ensureSubjects();
    return _modelStates[level]!.value;
  }

  bool isModelReady(WhisperModelLevel level) => getModelInfo(level).isReady;

  String? getModelPath(WhisperModelLevel level) {
    final info = getModelInfo(level);
    return info.isReady ? info.localPath : null;
  }

  String get modelDirectoryPath => _modelDirectory ?? 'Chưa khởi tạo';


  Future<void> rescan() async {
    _ensureInitialized();
    await _scanExistingModels();
  }

  /// Auto-download (startup / ensureModel / lần STT đầu) vẫn TẮT.
  /// Lý do tablet đen màn hình: sai filePath → HTTP GET HuggingFace lúc
  /// bootstrap → Battery Saver đóng kết nối → HttpException không bắt.
  /// User bấm "Tải về" thì được phép gọi [downloadModel].
  Future<bool> ensureModel(WhisperModelLevel level) async {
    _ensureSubjects();
    if (_modelDirectory == null) {
      _emitState(
        level,
        ModelStatus.notDownloaded,
        errorMessage: 'Đang khởi tạo kho model. Thử lại sau vài giây.',
      );
      return false;
    }

    final existing = await _findExistingModelFile(level);
    if (existing != null) {
      // Rule 3 — Local Verification trước khi coi là ready
      final ok = await _verifyFileWithAbsoluteCheck(existing.path, level);
      if (ok) {
        _emitState(
          level,
          ModelStatus.downloaded,
          localPath: existing.path,
          progress: 1.0,
        );
        return true;
      }
    }

    _emitState(
      level,
      ModelStatus.notDownloaded,
      errorMessage:
          'Chưa có model ${level.name}. '
          'Mở Home → Quản lý Model AI rồi bấm Tải về, hoặc Import file .bin.',
    );
    return false;
  }

  Future<bool> downloadModel(
    WhisperModelLevel level, {
    int maxRetries = 2,
  }) async {
    _ensureSubjects();
    if (_modelDirectory == null) {
      _emitState(
        level,
        ModelStatus.notDownloaded,
        errorMessage: 'Đang khởi tạo kho model. Thử lại sau vài giây.',
      );
      return false;
    }

    if (isModelReady(level)) return true;

    if (_activeDownloads.containsKey(level)) return false;

    final urls = _urlsFor(level);
    if (urls.isEmpty) {
      _emitState(
        level,
        ModelStatus.notDownloaded,
        errorMessage: 'Chưa cấu hình URL download cho model ${level.name}',
      );
      return false;
    }

    final hasSpace = await _checkFreeSpace(level);
    if (!hasSpace) {
      final freeMB = await _getFreeSpaceMB();
      _emitState(
        level,
        ModelStatus.insufficientSpace,
        errorMessage:
            'Cần ${level.requiredFreeSpaceMB}MB, còn ${freeMB ?? '?'} MB',
      );
      return false;
    }

    final cancelToken = CancelToken();
    _activeDownloads[level] = cancelToken;
    _emitState(level, ModelStatus.downloading, progress: 0.0);

    try {
      for (final url in urls) {
        final success = await _downloadFromUrl(
          level: level,
          url: url,
          cancelToken: cancelToken,
          maxRetries: maxRetries,
        );

        if (success) {
          _activeDownloads.remove(level);
          return true;
        }

        if (cancelToken.isCancelled) {
          _activeDownloads.remove(level);
          _emitState(level, ModelStatus.notDownloaded);
          return false;
        }
      }

      _activeDownloads.remove(level);
      _emitState(
        level,
        ModelStatus.notDownloaded,
        errorMessage:
            'Không tải được ${level.name} (mạng đứt hoặc CDN đóng kết nối). '
            'Giữ app mở, thử lại khi Wi-Fi ổn định, hoặc Import file ${level.fileName}.',
      );
      return false;
    } catch (e) {
      _activeDownloads.remove(level);
      _emitState(
        level,
        ModelStatus.notDownloaded,
        errorMessage:
            'Không tải được ${level.name}. Thử lại hoặc Import file .bin. ($e)',
      );
      return false;
    }
  }

  /// Rule 3 — Local Verification helper
  /// Kiểm tra absolute path tồn tại + size > 1_000_000 trước init Whisper
  Future<bool> _verifyFileWithAbsoluteCheck(
      String absolutePath, WhisperModelLevel level) async {
    try {
      final file = File(absolutePath);
      // Dùng existsSync() như yêu cầu handover
      if (!file.existsSync()) {
        debugPrint('❌ Verify Rule3: File không tồn tại (existsSync false): $absolutePath');
        return false;
      }
      final size = file.lengthSync();
      if (size <= 1000000) {
        debugPrint('❌ Verify Rule3: File quá nhỏ ($size bytes) — yêu cầu >1_000_000: $absolutePath');
        return false;
      }
      // Kiểm tra thêm minimum theo level
      return await _verifyFile(absolutePath, level);
    } catch (e) {
      debugPrint('❌ Verify Rule3 exception: $e');
      return false;
    }
  }

  void cancelDownload(WhisperModelLevel level) {
    _activeDownloads[level]?.cancel('User cancelled');
    _activeDownloads.remove(level);
    _emitState(level, ModelStatus.notDownloaded);
  }

  Future<void> deleteModel(WhisperModelLevel level) async {
    _ensureInitialized();

    final files = await _listLocalBinFiles();
    for (final file in files) {
      if (await _belongsToLevel(file, level)) {
        try {
          await file.delete();
        } catch (_) {}
        try {
          await File('${file.path}.level').delete();
        } catch (_) {}
        debugPrint('🗑️ Deleted model file: ${file.path}');
      }
    }

    // WHISPER-VARIANT-001: model `.en` có bản sao/link cho plugin trong
    // `plugin_alias/<level>/` — xoá luôn để không "mồ côi" vài trăm MB.
    if (level.pluginAliasSubdir.isNotEmpty) {
      try {
        final alias = Directory(
          p.join(_modelDirectory!, level.pluginAliasSubdir),
        );
        if (await alias.exists()) await alias.delete(recursive: true);
      } catch (e) {
        debugPrint('⚠️ Không xoá được alias plugin của ${level.name}: $e');
      }
    }

    _emitState(level, ModelStatus.notDownloaded);
  }

  /// Import file .bin từ bất kỳ path nào.
  ///
  /// Nếu [level] == null:
  /// - app sẽ cố detect theo tên file
  /// - nếu không detect được, file vẫn được copy vào thư mục model
  ///   nhưng bạn nên gọi lại với level cụ thể để pin chính xác
  Future<bool> importModelFromPath(
    String sourcePath, {
    WhisperModelLevel? level,
  }) async {
    _ensureInitialized();

    try {
      final sourceFile = File(sourcePath);
      if (!await sourceFile.exists()) {
        debugPrint('❌ Source không tồn tại: $sourcePath');
        return false;
      }

      if (p.extension(sourcePath).toLowerCase() != '.bin') {
        debugPrint('❌ File không phải .bin: $sourcePath');
        return false;
      }

      final detectedLevel = level ?? detectLevelFromFileName(sourcePath);
      final fileName = p.basename(sourcePath);
      final destPath = p.join(_modelDirectory!, fileName);

      _emitState(
        detectedLevel ?? WhisperModelLevel.base,
        ModelStatus.downloading,
        progress: 0.0,
      );

      final total = await sourceFile.length();
      var copied = 0;

      final outFile = File(destPath);
      final sink = outFile.openWrite();

      await for (final chunk in sourceFile.openRead()) {
        sink.add(chunk);
        copied += chunk.length;

        if (detectedLevel != null && total > 0) {
          _emitState(
            detectedLevel,
            ModelStatus.downloading,
            progress: copied / total,
          );
        }
      }

      await sink.flush();
      await sink.close();

      if (detectedLevel != null) {
        final valid = await _verifyFile(destPath, detectedLevel);
        if (!valid) {
          try {
            await outFile.delete();
          } catch (_) {}
          _emitState(detectedLevel, ModelStatus.corrupted);
          return false;
        }

        await _writePinnedLevel(destPath, detectedLevel);
        _emitState(
          detectedLevel,
          ModelStatus.downloaded,
          localPath: destPath,
          progress: 1.0,
        );
      }

      await _scanExistingModels();
      debugPrint('✅ Import thành công: $destPath');
      return true;
    } catch (e) {
      debugPrint('❌ Import error: $e');
      return false;
    }
  }

  WhisperModelLevel? detectLevelFromFileName(String pathOrName) {
    final fileName = p.basename(pathOrName).toLowerCase();

    for (final level in WhisperModelLevel.values) {
      if (_matchScore(fileName, level) > 0) {
        return level;
      }
    }
    return null;
  }

  void dispose() {
    for (final token in _activeDownloads.values) {
      token.cancel('Disposed');
    }
    _activeDownloads.clear();

    for (final subject in _modelStates.values) {
      subject.close();
    }
    _modelStates.clear();

    _instance = null;
  }

  // ───────────────────────────────────────────────────────────────────────────
  // Internal
  // ───────────────────────────────────────────────────────────────────────────

  void _ensureSubjects() {
    for (final level in WhisperModelLevel.values) {
      _modelStates.putIfAbsent(
        level,
        () => BehaviorSubject<SttModelInfo>.seeded(
          SttModelInfo(level: level, status: ModelStatus.notDownloaded),
        ),
      );
    }
  }

  void _ensureInitialized() {
    if (_modelDirectory == null) {
      throw StateError(
        'SttModelManager chưa được khởi tạo. Gọi initialize() trước.',
      );
    }
  }

  /// Rule 1 — Absolute Path via path_provider (handover SECTION 1)
  /// Trước đây hardcode string gây lỗi trên Android Tablet.
  /// Giờ dùng getApplicationDocumentsDirectory() để có absolute path chuẩn,
  /// không phụ thuộc flavor / sandbox của Android.
  Future<void> _seedWhisperFromDevModels() async {
    if (!kDebugMode || _modelDirectory == null) return;
    final env = Platform.environment['IN4UP_MODELS_DIR'];
    String? root;
    if (env != null && env.isNotEmpty && Directory(env).existsSync()) {
      root = env;
    } else {
      var dir = Directory.current;
      for (var i = 0; i < 6; i++) {
        final candidate = Directory(p.join(dir.path, 'dev_models', 'whisper'));
        if (candidate.existsSync()) {
          root = candidate.path;
          break;
        }
        final parent = dir.parent;
        if (parent.path == dir.path) break;
        dir = parent;
      }
    }
    if (root == null) return;
    final srcDir = Directory(
      root.endsWith('whisper') ? root : p.join(root, 'whisper'),
    );
    if (!srcDir.existsSync()) return;
    try {
      await for (final entity in srcDir.list()) {
        if (entity is! File) continue;
        if (p.extension(entity.path).toLowerCase() != '.bin') continue;
        final dest = File(p.join(_modelDirectory!, p.basename(entity.path)));
        if (!dest.existsSync()) {
          await entity.copy(dest.path);
          debugPrint('🌱 seed whisper ${p.basename(entity.path)}');
        }
      }
    } catch (e) {
      debugPrint('⚠️ seed whisper from dev_models: $e');
    }
  }

  Future<String> _resolveModelDirectory() async {
    // Handover yêu cầu: final dir = await getApplicationDocumentsDirectory();
    // Tạo folder con để gom model
    Directory baseDir;
    try {
      baseDir = await getApplicationDocumentsDirectory();
    } catch (_) {
      // Fallback nếu documents không khả dụng (test env)
      baseDir = await getApplicationSupportDirectory();
    }
    final dir = Directory(p.join(baseDir.path, 'in4up_whisper_models'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }

    // Đồng thời đảm bảo folder cũ (support dir) vẫn được quét khi rescan
    // để không mất model của user cũ — scan sẽ merge từ _listLocalBinFiles
    // có thêm fallback scan ở dưới.
    return dir.path;
  }

  /// Thêm scan fallback: nếu model không có ở documents, thử tìm ở support dir cũ
  Future<String?> _resolveLegacySupportDirectory() async {
    try {
      final sup = await getApplicationSupportDirectory();
      final legacy = Directory(p.join(sup.path, 'in4up_whisper_models'));
      if (await legacy.exists()) return legacy.path;
    } catch (_) {}
    return null;
  }

  List<String> _normalizeStringList(List<String> input) {
    final result = <String>{};
    for (final item in input) {
      final trimmed = item.trim();
      if (trimmed.isNotEmpty) result.add(trimmed);
    }
    return result.toList();
  }

  List<String> _acceptedFileNamesFor(WhisperModelLevel level) {
    final merged = <String>{
      ...level.candidateFileNames,
      ...?_nameOverrides[level],
    };
    return merged.map((e) => e.toLowerCase()).toList();
  }

  List<String> _urlsFor(WhisperModelLevel level) {
    final defaults = <String>[
      '${level.downloadUrl}?download=true',
      level.mirrorUrl,
    ].where((url) => url.trim().isNotEmpty).toList();
    final override = _urlOverrides[level];
    if (override == null || override.isEmpty) return defaults;

    // URL cấu hình trước, HuggingFace + GitHub làm dự phòng.
    final seen = <String>{};
    final urls = <String>[];
    for (final url in [...override, ...defaults]) {
      if (seen.add(url)) urls.add(url);
    }
    return urls;
  }

  Future<List<File>> _listLocalBinFiles() async {
    _ensureInitialized();
    final result = <File>[];

    // Primary: documents/in4up_whisper_models (Rule 1)
    final primaryDir = Directory(_modelDirectory!);
    if (await primaryDir.exists()) {
      await for (final entity in primaryDir.list()) {
        if (entity is File && p.extension(entity.path).toLowerCase() == '.bin') {
          result.add(entity);
        }
      }
    }

    // Fallback: legacy support dir — để không mất model cũ khi migrate
    try {
      final legacyPath = await _resolveLegacySupportDirectory();
      if (legacyPath != null && legacyPath != _modelDirectory) {
        final legacyDir = Directory(legacyPath);
        if (await legacyDir.exists()) {
          await for (final entity in legacyDir.list()) {
            if (entity is File &&
                p.extension(entity.path).toLowerCase() == '.bin') {
              // Tránh duplicate cùng tên đã có ở primary
              final name = p.basename(entity.path);
              if (!result.any((f) => p.basename(f.path) == name)) {
                result.add(entity);
              }
            }
          }
        }
      }
    } catch (_) {}

    return result;
  }

  Future<void> _scanExistingModels() async {
    _ensureInitialized();

    final files = await _listLocalBinFiles();
    debugPrint(
        'DEBUG [STT]: Scanning models in $_modelDirectory. Found ${files.length} candidates.');

    for (final level in WhisperModelLevel.values) {
      File? found;

      for (final file in files) {
        debugPrint('DEBUG [STT]: Checking file $file for level ${level.name}');
        if (await _belongsToLevel(file, level) &&
            await _verifyFile(file.path, level)) {
          found = file;
          break;
        }
      }

      if (found != null) {
        debugPrint(
            'DEBUG [STT]: Model ${level.name} resolved to ${found.path}');
        _emitState(
          level,
          ModelStatus.downloaded,
          localPath: found.path,
          progress: 1.0,
        );
      } else {
        _emitState(level, ModelStatus.notDownloaded);
      }
    }
  }

  Future<bool> _belongsToLevel(File file, WhisperModelLevel level) async {
    final pinned = await _readPinnedLevel(file.path);
    if (pinned == level) return true;

    final name = p.basename(file.path).toLowerCase();
    return _matchScore(name, level) > 0;
  }

  /// File tên có dấu hiệu model English-only (`.en`) — `ggml-tiny.en.bin`,
  /// `ggml-base.en-q5_1.bin`, `ggml-tiny_en.bin`…
  static bool _fileNameLooksEnglishOnly(String lowerName) {
    if (!lowerName.endsWith('.bin')) return false;
    return lowerName.contains('.en') ||
        lowerName.contains('-en.') ||
        lowerName.contains('_en.');
  }

  int _matchScore(String fileName, WhisperModelLevel level) {
    final lower = fileName.toLowerCase();
    if (!lower.endsWith('.bin')) return 0;

    final accepted = _acceptedFileNamesFor(level);
    if (accepted.contains(lower)) return 1000;

    // WHISPER-VARIANT-001: `ggml-tiny.en.bin` KHÔNG phải model đa ngữ `tiny`
    // (và ngược lại). Trước đây fuzzy `ggml-tiny` khớp cả hai ⇒ import file
    // .en xong app tưởng đã có model đa ngữ.
    if (_fileNameLooksEnglishOnly(lower) != level.isEnglishOnly) return 0;

    if (level == WhisperModelLevel.large && lower.contains('large-v3')) {
      return 880;
    }

    // So khớp FUZZY theo KÍCH THƯỚC, sau khi bỏ marker `.en` và hậu tố lượng
    // tử hoá — nhờ vậy `ggml-small.en-q5_1.bin` vẫn ra `smallEn` (tên enum
    // `smallen` không bao giờ xuất hiện trong tên file thật), còn
    // `ggml-base-q5_1.bin` ra `base`. Dòng model đã được chặn ở guard phía
    // trên nên bước này KHÔNG thể trộn đa ngữ ↔ `.en`.
    final size = level.multilingualTwin.keyName;
    final stripped = lower
        .replaceAll(RegExp(r'[-_.]en(?=$|[-_.])'), '')
        .replaceAll(RegExp(r'[-_](?:q[0-9]_[0-9]|f16|f32)(?=$|\.)'), '');

    if (stripped.contains('ggml-$size')) return 900;
    if (stripped.contains('whisper-$size')) return 850;
    if (_containsToken(stripped, size)) return 800;

    return 0;
  }

  bool _containsToken(String text, String token) {
    final regex = RegExp('(^|[^a-z])${RegExp.escape(token)}([^a-z]|\$)');
    return regex.hasMatch(text);
  }

  Future<File?> _findExistingModelFile(WhisperModelLevel level) async {
    final files = await _listLocalBinFiles();

    // Ưu tiên file pinned chính xác
    for (final file in files) {
      final pinned = await _readPinnedLevel(file.path);
      // WHISPER-VARIANT-001: sidecar `.level` do bản cũ ghi có thể pin file
      // `.en` cho level đa ngữ (lúc đó app chưa phân biệt 2 dòng) ⇒ bỏ qua
      // pin sai dòng, nếu không audio VI sẽ được bóc bằng model chỉ-tiếng-Anh.
      if (pinned == level &&
          _fileNameLooksEnglishOnly(p.basename(file.path).toLowerCase()) ==
              level.isEnglishOnly &&
          await _verifyFile(file.path, level)) {
        return file;
      }
    }

    // Sau đó đến tên file exact/fuzzy
    final scored = <MapEntry<File, int>>[];
    for (final file in files) {
      final score = _matchScore(p.basename(file.path), level);
      if (score > 0) {
        scored.add(MapEntry(file, score));
      }
    }

    scored.sort((a, b) => b.value.compareTo(a.value));

    for (final entry in scored) {
      if (await _verifyFile(entry.key.path, level)) {
        return entry.key;
      }
    }

    return null;
  }

  Future<void> _copyBundledAssetsIfAvailable() async {
    _ensureInitialized();

    for (final entry in _bundledAssetPaths.entries) {
      final level = entry.key;
      final assetPath = entry.value;

      // ★ Kiểm tra file đã tồn tại chưa trước khi copy
      final existing = await _findExistingModelFile(level);
      if (existing != null) {
        debugPrint('✅ Model ${level.name} đã có: ${existing.path}');
        continue;
      }

      try {
        // ★ Check asset có tồn tại không trước khi load
        ByteData? data;
        try {
          data = await rootBundle.load(assetPath);
        } catch (_) {
          continue;
        }

        final bytes = data.buffer.asUint8List(
          data.offsetInBytes,
          data.lengthInBytes,
        );

        // ★ File rỗng thì bỏ qua
        if (bytes.isEmpty) continue;

        final savePath = p.join(_modelDirectory!, level.fileName);
        await File(savePath).writeAsBytes(bytes, flush: true);

        final valid = await _verifyFile(savePath, level);
        if (!valid) {
          try {
            await File(savePath).delete();
          } catch (_) {}
          continue;
        }

        await _writePinnedLevel(savePath, level);

        _emitState(
          level,
          ModelStatus.downloaded,
          localPath: savePath,
          progress: 1.0,
        );
        debugPrint('✅ Copied bundled model: ${level.name}');
      } catch (e) {
        debugPrint('ℹ️ Không có bundled asset cho ${level.name}: $e');
      }
    }
  }

  Future<bool> _downloadFromUrl({
    required WhisperModelLevel level,
    required String url,
    required CancelToken cancelToken,
    required int maxRetries,
  }) async {
    var attempt = 0;

    while (attempt < maxRetries) {
      attempt++;

      if (cancelToken.isCancelled) return false;

      try {
        final fileName = _safeFileNameFromUrl(url, fallback: level.fileName);
        final savePath = p.join(_modelDirectory!, fileName);
        final tmpPath = '$savePath.tmp';

        debugPrint('📥 Download ${level.name} từ: $url');

        await _dio.download(
          url,
          tmpPath,
          cancelToken: cancelToken,
          deleteOnError: true,
          onReceiveProgress: (received, total) {
            if (total <= 0) return;
            _emitState(
              level,
              ModelStatus.downloading,
              progress: received / total,
            );
          },
        );

        final tmpFile = File(tmpPath);
        if (!await tmpFile.exists()) return false;

        final finalFile = File(savePath);
        if (await finalFile.exists()) {
          try {
            await finalFile.delete();
          } catch (_) {}
        }
        await tmpFile.rename(savePath);

        final valid = await _verifyFile(savePath, level);
        if (!valid) {
          try {
            await File(savePath).delete();
          } catch (_) {}
          throw Exception('File verify failed: $savePath');
        }

        await _writePinnedLevel(savePath, level);

        _emitState(
          level,
          ModelStatus.downloaded,
          localPath: savePath,
          progress: 1.0,
        );

        debugPrint('✅ Download thành công: $savePath');
        return true;
      } on DioException catch (e) {
        if (CancelToken.isCancel(e)) {
          debugPrint('🚫 Download bị huỷ');
          return false;
        }

        debugPrint(
          '⚠️ Download ${level.name} thất bại '
          '($attempt/$maxRetries) - HTTP ${e.response?.statusCode}: ${e.message}',
        );

        if (attempt < maxRetries) {
          await Future.delayed(Duration(seconds: attempt * 2));
        }
      } catch (e) {
        debugPrint(
            '⚠️ Download ${level.name} error ($attempt/$maxRetries): $e');
        if (attempt < maxRetries) {
          await Future.delayed(Duration(seconds: attempt * 2));
        }
      }
    }

    return false;
  }

  String _safeFileNameFromUrl(String url, {required String fallback}) {
    try {
      final uri = Uri.parse(url);
      final name = p.basename(uri.path);
      if (name.toLowerCase().endsWith('.bin')) return name;
    } catch (_) {}
    return fallback;
  }

  Future<bool> _verifyFile(String path, WhisperModelLevel level) async {
    debugPrint('DEBUG [STT]: Verifying file $path for level ${level.name}');
    try {
      final file = File(path);
      if (!await file.exists()) return false;
      if (p.extension(path).toLowerCase() != '.bin') return false;

      final sizeMB = await file.length() / (1024 * 1024);
      if (sizeMB < level.minimumAcceptedSizeMB) {
        debugPrint(
          '❌ File quá nhỏ cho ${level.name}: ${sizeMB.toStringAsFixed(1)}MB',
        );
        return false;
      }

      final expectedSha1 = level.expectedSha1;
      final baseName = p.basename(path).toLowerCase();

      // Chỉ cảnh báo SHA1, không block file custom khác nguồn.
      if (expectedSha1.isNotEmpty &&
          _acceptedFileNamesFor(level).contains(baseName)) {
        final actualSha1 = await _computeSha1(file);
        if (actualSha1 != expectedSha1) {
          debugPrint(
            '⚠️ SHA1 khác kỳ vọng cho ${level.name}: '
            '$actualSha1 != $expectedSha1 (chấp nhận vì có thể là nguồn custom)',
          );
        }
      }

      return true;
    } catch (e) {
      debugPrint('❌ Verify error: $e');
      return false;
    }
  }

  Future<String> _computeSha1(File file) async {
    final digest = await sha1.bind(file.openRead()).last;
    return digest.toString();
  }

  Future<bool> _checkFreeSpace(WhisperModelLevel level) async {
    final freeMB = await _getFreeSpaceMB();
    // Không đo được dung lượng (nền tảng không có statvfs qua FFI) ⇒ KHÔNG
    // chặn: để tầng tải báo lỗi thật. Trước đây hàm này trả hằng số 2048MB
    // nên máy chỉ còn 300MB vẫn cho tải model 670MB rồi chết giữa đường.
    if (freeMB == null) return true;
    return freeMB >= level.requiredFreeSpaceMB;
  }

  /// Dung lượng trống (MB) — `null` khi không đo được.
  Future<int?> getFreeSpaceMB() => _getFreeSpaceMB();

  Future<int?> _getFreeSpaceMB() async {
    final dir = _modelDirectory;
    if (dir == null) return null;
    return probeFreeSpaceMB(dir);
  }

  Future<void> _writePinnedLevel(
    String modelPath,
    WhisperModelLevel level,
  ) async {
    final sidecar = File('$modelPath.level');
    await sidecar.writeAsString(level.name, flush: true);
  }

  Future<WhisperModelLevel?> _readPinnedLevel(String modelPath) async {
    try {
      final sidecar = File('$modelPath.level');
      if (!await sidecar.exists()) return null;

      final raw = (await sidecar.readAsString()).trim();
      for (final level in WhisperModelLevel.values) {
        if (level.name == raw) return level;
      }
    } catch (_) {}
    return null;
  }

  void _emitState(
    WhisperModelLevel level,
    ModelStatus status, {
    String? localPath,
    double? progress,
    String? errorMessage,
  }) {
    final current = _modelStates[level]!.value;
    final clearError = status == ModelStatus.downloading ||
        status == ModelStatus.downloaded ||
        (status == ModelStatus.notDownloaded && errorMessage == null);
    _modelStates[level]!.add(
      current.copyWith(
        status: status,
        localPath: localPath,
        downloadProgress: progress,
        errorMessage: errorMessage,
        clearErrorMessage: clearError,
      ),
    );
  }

  WhisperModelLevel? getBestAvailableLocalModel({
    List<WhisperModelLevel>? preferredOrder,
  }) {
    // FIX OOM Android: uu tien tiny truoc base de tiet kiem RAM (tiny 75MB vs base 142MB)
    // Tren device RAM thap (gts9fe SM-X516B) base model 3phut da gay Scudo OOM
    final order = preferredOrder ??
        const [
          WhisperModelLevel.tiny,
          WhisperModelLevel.base,
          WhisperModelLevel.small,
          WhisperModelLevel.medium,
          WhisperModelLevel.large,
          // Chỉ dùng khi KHÔNG có model đa ngữ nào (xem
          // getBestModelLevelForLanguage: ngôn ngữ ≠ EN sẽ loại các model này).
          WhisperModelLevel.tinyEn,
          WhisperModelLevel.baseEn,
          WhisperModelLevel.smallEn,
          WhisperModelLevel.mediumEn,
        ];

    for (final level in order) {
      final info = getModelInfo(level);
      if (info.isReady && info.localPath != null) {
        return level;
      }
    }
    return null;
  }

  /// Model tốt nhất đang có, ưu tiên theo SCRIPT của [language].
  ///
  /// Script ngoài Latin (Devanagari, Hán, Kana, Hangul, Thái, Khmer, Miến
  /// Điện, Ả Rập, Hebrew…) cần model ≥ base: tiny/base rất hay "Latin-hóa"
  /// kết quả — audio Hindi in ra "main bahut khush" thay vì "मैं खुश".
  /// Ngôn ngữ Latin giữ chính sách tiny-first (fix OOM Android).
  WhisperModelLevel? getBestModelLevelForLanguage(String language) {
    // WHISPER-VARIANT-001 — model `.en` chỉ nhận tiếng Anh: với ngôn ngữ
    // khác (kể cả 'auto') KHÔNG được chọn nó, nếu không audio VI/ZH sẽ ra
    // chữ tiếng Anh. Chỉ khi người dùng chọn rõ tiếng Anh mới xét `.en`
    // (sau các model đa ngữ — auto vẫn an toàn hơn).
    final code = WhisperLanguage.code(language);
    final allowEnglishOnly = code == 'en';
    final englishOnly = allowEnglishOnly
        ? kWhisperEnglishOnlyLevels
        : const <WhisperModelLevel>[];

    if (!WhisperLanguage.prefersStrongModel(language)) {
      return getBestAvailableLocalModel(
        preferredOrder: [...kWhisperMultilingualLevels, ...englishOnly],
      );
    }
    return getBestAvailableLocalModel(
      preferredOrder: [
        WhisperModelLevel.base,
        WhisperModelLevel.small,
        WhisperModelLevel.medium,
        WhisperModelLevel.large,
        WhisperModelLevel.tiny,
        ...englishOnly,
      ],
    );
  }

  bool get hasAnyLocalModel =>
      WhisperModelLevel.values.any((level) => getModelInfo(level).isReady);
}
