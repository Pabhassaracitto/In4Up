import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show visibleForTesting, ValueNotifier, ValueListenable;
import 'package:path_provider/path_provider.dart';
import 'package:crypto/crypto.dart';

import '../models/dict_entry.dart';
import '../models/dict_info.dart';
import 'dict_bundle_scanner.dart';
import 'dict_mdd_worker.dart';
import 'dict_db_service.dart';
import 'dict_redirect_resolver.dart';
import 'dict_list_order.dart';
import 'dict_sqlite_importer.dart';
import 'dict_skypedia_importer.dart';
import 'dict_title_cleaner.dart';
import 'dict_device_channel.dart';
import 'mdx_parser.dart';
import 'random_access_source.dart';

/// Kết quả import dictionary bundle (I4U18-DICT-001) — để UI hiển thị đúng
/// phần đã import + phần phụ bị thiếu (từ điển vẫn dùng được giảm cấp).
class DictImportOutcome {
  /// Các từ điển đã đăng ký thành công (1 folder có thể chứa nhiều MDX).
  final List<DictInfo> imported;

  /// Phần phụ thiếu của MỌI set (gộp, khử trùng lặp) — nhãn file + hậu quả.
  final List<String> missingParts;

  /// Lỗi tổng (không import được gì) — null khi [imported] không rỗng.
  final String? error;

  /// File .css/.mdd lẻ không ghép được set nào (thông tin thêm cho user).
  final List<String> strayCompanions;

  /// Source SAF died during import; UI should offer to pick it again.
  final bool needsReselect;

  const DictImportOutcome({
    this.imported = const [],
    this.missingParts = const [],
    this.error,
    this.strayCompanions = const [],
    this.needsReselect = false,
  });

  bool get isSuccess => imported.isNotEmpty;
}

/// Lookup results plus diagnostics; names are shown without private paths/errors.
class DictLookupReport {
  final List<DictEntry> entries;
  final List<String> failedSources;
  final List<String> truncatedSources;
  const DictLookupReport({required this.entries, this.failedSources = const [],
    this.truncatedSources = const []});
}

/// Facade quản lý tất cả từ điển đã import
class DictionaryService {
  static DictionaryService? _instance;
  static DictionaryService get instance =>
      _instance ??= DictionaryService._();
  DictionaryService._();

  final List<DictInfo> _dicts = [];
  final MddWorkerPool _mddWorkers = MddWorkerPool();
  final ValueNotifier<int> _resourceRevision = ValueNotifier(0);
  /// Signals that previously loaded resource bytes should be discarded.
  ValueListenable<int> get resourceRevision => _resourceRevision;
  void _invalidateResources() => _resourceRevision.value++;
  Future<void>? _initialization;
  Future<void> _mutationTail = Future<void>.value();

  // Serializes in-process writers (including manifest updates and index
  // promotion). Lookups remain independent and can report transient errors.
  Future<T> _mutate<T>(Future<T> Function() operation) async {
    final previous = _mutationTail;
    final released = Completer<void>();
    _mutationTail = released.future;
    await previous;
    try {
      await ensureInitialized();
      final hook = mutationStartedForTest;
      if (hook != null) await hook();
      return await operation();
    } finally {
      released.complete();
    }
  }

  @visibleForTesting
  static Future<void> Function()? mutationStartedForTest;

  @visibleForTesting
  static Future<void> Function()? initializationStartedForTest;

  /// Test seam (DICT-001 §8): ghi đè thư mục documents — chỉ set trong test,
  /// production luôn dùng path_provider.
  @visibleForTesting
  static Directory? documentsDirectoryOverride;

  /// Injectable source probe for deterministic revoked-URI tests on host CI.
  @visibleForTesting
  static Future<bool> Function(DictInfo)? linkedSourceAccessProbeOverride;

  /// Reset singleton cho test (kèm manifest đã nạp trong lần trước).
  @visibleForTesting
  static void resetForTest() {
    _instance?._dicts.clear();
    _instance = null;
    linkedSourceAccessProbeOverride = null;
    mutationStartedForTest = null;
    initializationStartedForTest = null;
  }

  static Future<Directory> _appDocuments() async =>
      documentsDirectoryOverride ?? await getApplicationDocumentsDirectory();

  List<DictInfo> get dictionaries => List.unmodifiable(_dicts);
  List<DictInfo> get enabledDictionaries =>
      _dicts.where((d) => d.enabled).toList();

  Future<void> ensureInitialized() => _initialization ??= _initialize();

  Future<void> _initialize() async {
    final hook = initializationStartedForTest;
    if (hook != null) await hook();
    await _loadManifest();
  }

  /// Open the read-only SQLite handles in the background. The first lookup
  /// after app start otherwise pays for every dictionary's schema/WAL setup on
  /// the tap that must feel instant.
  Future<void> prewarmLookup() async {
    try {
      await ensureInitialized();
      final sources = enabledDictionaries.take(DictDbService.maxOpenReaders);
      await Future.wait<void>([
        for (final dict in sources) DictDbService.prewarm(dict.dbPath),
      ]);
    } catch (_) {
      // Best-effort warmup; the real lookup reports a named failure.
    }
  }

  /// Tra từ trên TẤT CẢ từ điển đang bật (hoặc chỉ một bộ khi truyền
  /// [dictId] — màn Từ điển có chip chọn bộ).
  ///
  /// Kết quả giữ đúng THỨ TỰ ƯU TIÊN của manifest: bộ đứng trước lên trước,
  /// nên `DictTextCleaner.merge(...)` gộp theo đúng thứ tự người dùng đã sắp.
  Future<List<DictEntry>> lookup(String word, {String? dictId}) async =>
      (await lookupWithReport(word, dictId: dictId)).entries;

  /// Keeps partial results when a DB fails and detects the existing per-source
  /// limit. The extra row is only a sentinel, not rendered or redirect-resolved.
  static const int lookupPageSize = 10;
  static const int maxLookupRecordsPerSource = 100;

  /// Một bộ hỏng/khoá DB không được giữ spinner vô hạn. 6 s cho một bộ là
  /// rộng rãi với index SQLite; 12 s là hạn cho cả trang đầu (nhiều bộ).
  static const Duration sourceLookupTimeout = Duration(seconds: 6);
  static const Duration totalLookupTimeout = Duration(seconds: 12);

  Future<DictLookupReport> lookupWithReport(String word, {
    String? dictId, int limitPerSource = lookupPageSize,
  }) async {
    if (limitPerSource < 1 || limitPerSource > maxLookupRecordsPerSource) {
      throw RangeError.range(limitPerSource, 1, maxLookupRecordsPerSource);
    }
    await ensureInitialized();
    final sources = dictId == null
        ? enabledDictionaries
        : enabledDictionaries.where((d) => d.id == dictId).toList();
    return lookupSources(word, sources, limitPerSource: limitPerSource);
  }

  /// Shared read-only lookup for a stable source snapshot. Does not read or
  /// write the manifest and can be used by a separate background isolate.
  static Future<DictLookupReport> lookupSources(String word, List<DictInfo> sources, {
    int limitPerSource = lookupPageSize,
    int? maxTotalResults,
  }) async {
    if (limitPerSource < 1 || limitPerSource > maxLookupRecordsPerSource) {
      throw RangeError.range(limitPerSource, 1, maxLookupRecordsPerSource);
    }
    if (maxTotalResults != null && (maxTotalResults < 1 || maxTotalResults > 512)) {
      throw RangeError.range(maxTotalResults, 1, 512);
    }
    final deadline = DateTime.now().add(totalLookupTimeout);
    // Open all first-page handles in parallel. The queries still run in
    // manifest order, but a first lookup no longer pays N sequential schema/WAL
    // opens when the pop-up opened without the screen's prewarm. A single
    // damaged/huge DB must not block the whole page.
    await Future.wait<void>([
      for (final source in sources.take(DictDbService.maxOpenReaders))
        DictDbService.prewarm(source.dbPath)
            .timeout(sourceLookupTimeout)
            .catchError((Object _) {}),
    ]);
    final results = <DictEntry>[];
    final failed = <String>[];
    final truncated = <String>[];
    for (var sourceIndex = 0; sourceIndex < sources.length; sourceIndex++) {
      final dict = sources[sourceIndex];
      final left = deadline.difference(DateTime.now());
      if (left <= Duration.zero) {
        failed.addAll(sources.skip(sourceIndex).map((d) => d.name));
        break;
      }
      final budget = left < sourceLookupTimeout ? left : sourceLookupTimeout;
      final sourceDeadline = DateTime.now().add(budget);
      try {
        final entries = await DictDbService.lookup(
          dict.dbPath,
          word,
          limit: limitPerSource + 1,
        ).timeout(budget);
        var sourceTruncated = entries.length > limitPerSource;
        var redirectFailed = false;
        final resolved = await DictRedirectResolver.resolve(
          entries.take(limitPerSource).toList(),
          (target) async {
            try {
              final redirectLeft = sourceDeadline.difference(DateTime.now());
              if (redirectLeft <= Duration.zero) {
                throw TimeoutException('Dictionary redirect budget exhausted');
              }
              final matches = await DictDbService.lookup(
                dict.dbPath,
                target,
                limit: limitPerSource + 1,
              ).timeout(redirectLeft);
              if (matches.length > limitPerSource) sourceTruncated = true;
              return matches.take(limitPerSource).toList();
            } catch (_) {
              redirectFailed = true;
              rethrow;
            }
          },
          onTruncated: () => sourceTruncated = true,
        );
        final remaining = maxTotalResults == null ? resolved.length : maxTotalResults - results.length;
        results.addAll(resolved.take(remaining));
        if (resolved.length > remaining) sourceTruncated = true;
        if (sourceTruncated) truncated.add(dict.name);
        if (redirectFailed) failed.add(dict.name);
        if (maxTotalResults != null && results.length >= maxTotalResults) {
          truncated.addAll(sources.skip(sourceIndex + 1).map((d) => d.name));
          break;
        }
      } catch (_) {
        failed.add(dict.name);
      }
    }
    return DictLookupReport(entries: results, failedSources: failed,
      truncatedSources: truncated);
  }

  /// Start a cancellable resource read. The worker receives no paths and
  /// indexes/decompresses away from this isolate. The returned task owns its
  /// temporary handles; callers should await cancel on disposal.
  Future<MddReadTask> startMddResourceRead(String dictId, String key) async {
    await ensureInitialized();
    final matches = _dicts.where((dict) => dict.id == dictId);
    if (matches.isEmpty) throw StateError('Dictionary not registered');
    return _mddWorkers.start(matches.first, key);
  }

  /// Resolve several resources with one short-lived index per MDD part.
  Future<MddReadTask> startMddResourceBatch(String dictId, List<String> keys, {
    int maxItemBytes = 2 * 1024 * 1024,
    int maxTotalBytes = 8 * 1024 * 1024,
  }) async {
    await ensureInitialized();
    final matches = _dicts.where((dict) => dict.id == dictId);
    if (matches.isEmpty) throw StateError('Dictionary not registered');
    return _mddWorkers.startBatch(matches.first, keys,
      maxItemBytes: maxItemBytes, maxTotalBytes: maxTotalBytes);
  }

  Future<Uint8List?> readMddResource(String dictId, String key) async =>
      (await startMddResourceRead(dictId, key)).result;

  /// Gợi ý headword theo tiền tố cho ô tìm của MÀN TỪ ĐIỂN (ADR-0018).
  ///
  /// Khác [lookupPrefix]: bản cũ DỪNG ở bộ đầu tiên có kết quả (đúng cho
  /// autocomplete một dòng), còn ở đây gộp từ **mọi bộ đang bật** và khử trùng
  /// — nếu không, người dùng có 2 bộ sẽ chỉ thấy gợi ý của bộ đứng đầu.
  /// Thứ tự ưu tiên manifest được giữ: từ của bộ đứng trước lên trước.
  Future<List<String>> suggest(
    String prefix, {
    int limit = 12,
    String? dictId,
  }) async {
    await ensureInitialized();
    final needle = prefix.trim();
    if (needle.isEmpty || limit <= 0) return const <String>[];
    final sources = dictId == null
        ? enabledDictionaries
        : enabledDictionaries.where((d) => d.id == dictId).toList();
    final seen = <String>{};
    final out = <String>[];
    for (final dict in sources) {
      if (out.length >= limit) break;
      try {
        final entries = await DictDbService.lookupPrefix(
          dict.dbPath,
          needle,
          limit: limit,
        );
        for (final entry in entries) {
          final head = entry.headword.trim();
          if (head.isEmpty) continue;
          if (!seen.add(head.toLowerCase())) continue;
          out.add(head);
          if (out.length >= limit) break;
        }
      } catch (e) {
        // Bộ hỏng thì bỏ qua, các bộ khác vẫn gợi ý được.
      }
    }
    return out;
  }

  /// Tra prefix (autocomplete)
  Future<List<DictEntry>> lookupPrefix(String prefix,
      {int limit = 10}) async {
    await ensureInitialized();
    for (final dict in enabledDictionaries) {
      try {
        final entries = await DictDbService.lookupPrefix(
          dict.dbPath,
          prefix,
          limit: limit,
        );
        if (entries.isNotEmpty) return entries;
      } catch (e) {
        // skip
      }
    }
    return [];
  }

  /// Import file .mdx đơn lẻ (đường cũ — giữ tương thích).
  ///
  /// Đi qua `importDictionaryBundle` ở chế độ copy để hành vi nhất quán.
  Future<DictInfo?> importMdx(
    String mdxPath, {
    String? mddPath,
    void Function(double progress, String message)? onProgress,
  }) async {
    final files = [mdxPath, if (mddPath != null) mddPath];
    final outcome = await importDictionaryBundle(
      absoluteFilePaths: files,
      rootPath: '',
      mode: DictStorageMode.imported,
      onProgress: onProgress,
    );
    if (outcome.error != null) {
      onProgress?.call(1.0, outcome.error!);
    }
    return outcome.imported.isEmpty ? null : outcome.imported.first;
  }

  /// Link/index một tập file SAF mà không materialize chúng thành bản sao.
  /// Paths giả chỉ dùng nội bộ scanner; parser đọc MDX bằng document URI.
  Future<DictImportOutcome> importSafDictionaryBundle({
    required List<DictDeviceFile> files,
    required DictStorageMode mode,
    String? treeUri,
    required bool sourceWasFolder,
    void Function(double progress, String message)? onProgress,
  }) async {
    const root = 'saf://in4up-dictionary';
    final safeFiles = <DictDeviceFile>[];
    final sourceUris = <String, String>{};
    final sourceSizes = <String, int>{};
    for (final file in files) {
      final normalized = DictBundleScanner.normSep(file.relativePath);
      final parts = normalized
          .split('/')
          .where((part) => part.isNotEmpty && part != '.')
          .toList();
      if (file.uri.isEmpty || parts.isEmpty || parts.any((part) => part == '..')) {
        continue;
      }
      final relativePath = parts.join('/');
      safeFiles.add(DictDeviceFile(
        uri: file.uri,
        name: file.name,
        relativePath: relativePath,
        sizeBytes: file.sizeBytes,
        extension: file.extension,
      ));
      sourceUris[relativePath] = file.uri;
      sourceSizes[relativePath] = file.sizeBytes;
    }

    return importDictionaryBundle(
      absoluteFilePaths: [for (final file in safeFiles) '$root/${file.relativePath}'],
      rootPath: root,
      mode: mode,
      sourceUris: sourceUris,
      sourceSizes: sourceSizes,
      sourceFolderOverride: treeUri,
      sourceWasFolder: sourceWasFolder,
      onProgress: onProgress,
    );
  }

  /// Import một NGUỒN từ điển (folder đã walk hoặc nhóm file user chọn) —
  /// I4U18-DICT-001: hai chế độ rõ ràng.
  ///
  /// - [DictStorageMode.imported]: copy mdx + mdd + css vào
  ///   `dictionaries/<id>.bundle-<unique>/` rồi index — ổn định lâu dài.
  /// - [DictStorageMode.linked]: KHÔNG copy file nguồn (tránh nhân đôi dữ
  ///   liệu lớn); chỉ index SQLite trong app, mdd/css/asset resolve từ
  ///   thư mục gốc của user.
  ///
  /// [absoluteFilePaths]: path tuyệt đối của mọi file trong nguồn.
  /// [rootPath]: gốc folder khi chọn folder (để tính path tương đối giữ cấu
  /// trúc). Để rỗng → path tương đối = basename (multi-file pick phẳng).
  Future<DictImportOutcome> importDictionaryBundle({
    required List<String> absoluteFilePaths,
    required String rootPath,
    required DictStorageMode mode,
    Map<String, String> sourceUris = const {},
    Map<String, int> sourceSizes = const {},
    String? sourceFolderOverride,
    bool sourceWasFolder = true,
    void Function(double progress, String message)? onProgress,
  }) {
    final paths = List<String>.of(absoluteFilePaths);
    final uris = Map<String, String>.of(sourceUris);
    final sizes = Map<String, int>.of(sourceSizes);
    return _mutate(() => _importDictionaryBundle(
      absoluteFilePaths: paths,
      rootPath: rootPath,
      mode: mode,
      sourceUris: uris,
      sourceSizes: sizes,
      sourceFolderOverride: sourceFolderOverride,
      sourceWasFolder: sourceWasFolder,
      onProgress: onProgress,
    ));
  }

  Future<DictImportOutcome> _importDictionaryBundle({
    required List<String> absoluteFilePaths,
    required String rootPath,
    required DictStorageMode mode,
    required Map<String, String> sourceUris,
    required Map<String, int> sourceSizes,
    required String? sourceFolderOverride,
    required bool sourceWasFolder,
    void Function(double progress, String message)? onProgress,
  }) async {
    if (absoluteFilePaths.isEmpty) {
      return const DictImportOutcome(error: 'Chưa chọn file/thư mục nào');
    }

    final relRoot = _norm(rootPath);
    // Giữ map tương đối → tuyệt đối: multi-file pick làm phẳng basename
    // nên không dựng lại path tuyệt đối được nếu không có map.
    final relToAbs = <String, String>{};
    final scanned = <DictScannedFile>[];
    for (final path in absoluteFilePaths) {
      final rel = _relativeToRoot(path, relRoot);
      if (rel.isEmpty || relToAbs.containsKey(rel)) {
        continue; // thư mục gốc / trùng basename — bỏ bản sau.
      }
      relToAbs[rel] = DictBundleScanner.normSep(path);
      scanned.add(
        DictScannedFile(rel, sizeBytes: sourceSizes[rel] ?? _safeLength(path)),
      );
    }
    final report = DictBundleScanner.scan(scanned);

    // DICT-SQLITE-001 (2026-10-28): nguồn là file SQLite (`.db`/`.sqlite`).
    // Không có `.mdx` là ĐÚNG với loại nguồn này — trước đây rơi vào nhánh
    // "Không tìm thấy file .mdx nào" ⇒ người dùng tưởng app không hỗ trợ.
    final sqliteFiles = scanned
        .where((f) => DictBundleScanner.isSqliteName(f.name))
        .toList(growable: false);

    if (!report.hasSets && sqliteFiles.isEmpty) {
      final stray = report.strayCompanions.map((f) => f.name).join(', ');
      return DictImportOutcome(
        error: 'Không tìm thấy file .mdx hoặc .db/.sqlite nào trong nguồn '
            'đã chọn${stray.isEmpty ? '' : ' (có file lẻ: $stray)'}',
        strayCompanions: [
          for (final f in report.strayCompanions) f.name,
        ],
      );
    }

    final appDir = await _appDocuments();
    final dictDir = Directory('${appDir.path}/dictionaries');
    if (!dictDir.existsSync()) {
      dictDir.createSync(recursive: true);
    }

    // Nguồn SQLite: nạp thẳng vào index nội bộ rồi trả về (không đi qua MDX).
    if (!report.hasSets && sqliteFiles.isNotEmpty) {
      return _importSqliteSources(
        sqliteFiles,
        relToAbs: relToAbs,
        dictDir: dictDir.path,
        sourceUris: sourceUris,
        onProgress: onProgress,
      );
    }

    final imported = <DictInfo>[];
    final missingAll = <String>{};
    var setIndex = 0;
    var needsReselect = false;
    for (final set in report.sets) {
      setIndex++;
      final progressBase = 0.1 + 0.85 * (setIndex - 1) / report.sets.length;
      final progressSpan = 0.85 / report.sets.length;
      onProgress?.call(progressBase, 'Index ${set.suggestedName}…');

      try {
        final info = await _importSet(
          set,
          relToAbs: relToAbs,
          relRoot: relRoot,
          dictDir: dictDir.path,
          mode: mode,
          sourceUris: sourceUris,
          sourceFolderOverride: sourceFolderOverride,
          sourceWasFolder: sourceWasFolder,
          onFileProgress: (p, message) =>
              onProgress?.call(progressBase + progressSpan * p, message),
        );
        if (info != null) {
          // Thay thế bản cũ cùng id (re-import sau khi user thêm file phụ).
          _dicts.removeWhere((d) => d.id == info.id);
          _dicts.add(info);
          imported.add(info);
          missingAll.addAll(info.missingResources);
        } else {
          missingAll.add('${set.suggestedName}: File .mdx không có entry nào');
        }
      } catch (e) {
        if (e is MdxParseException && e.needsReselect) {
          needsReselect = true;
        }
        missingAll.add('${set.suggestedName}: $e');
      } finally {
        // A read could start while reimport awaited I/O; discard it as well.
        _invalidateResources();
      }
    }

    await _saveManifest();
    onProgress?.call(
      1.0,
      imported.isEmpty
          ? 'Không import được từ điển nào'
          : 'Đã đăng ký ${imported.length} từ điển',
    );
    return DictImportOutcome(
      imported: imported,
      missingParts: missingAll.toList(),
      // Lỗi tổng kèm lý do parse cụ thể của set đầu tiên (AT #6: báo lỗi rõ).
      error: imported.isEmpty
          ? (missingAll.isEmpty
              ? 'Không import được từ điển nào'
              : 'Không import được từ điển nào: ${missingAll.first}')
          : null,
      strayCompanions: [
        for (final f in report.strayCompanions) f.name,
      ],
      needsReselect: needsReselect,
    );
  }

  /// DICT-SQLITE-001 — import từng file SQLite (`.db`/`.sqlite`) thành một
  /// từ điển riêng.
  ///
  /// Vì sao không dùng lại `_importSet`: nguồn không có MDX header, không có
  /// MDD/CSS, và không cần copy file nguồn (dữ liệu đã được chép sang index
  /// nội bộ). Dùng chung `DictDbService` + `DictInfo` để phần tra cứu không
  /// phải biết nguồn gốc.
  Future<DictImportOutcome> _importSqliteSources(
    List<DictScannedFile> files, {
    required Map<String, String> relToAbs,
    required String dictDir,
    required Map<String, String> sourceUris,
    void Function(double progress, String message)? onProgress,
  }) async {
    final imported = <DictInfo>[];
    final problems = <String>[];
    Directory? tempRoot;

    try {
      var index = 0;
      for (final file in files) {
        index++;
        final progressBase = 0.05 + 0.9 * (index - 1) / files.length;
        onProgress?.call(progressBase, 'Đang import từ điển…');

        String? sourcePath;
        try {
          final uri = sourceUris[file.path];
          if (uri != null && uri.isNotEmpty && DictDeviceChannel.isSupported) {
            // SAF: bộ đọc SQLite cần PATH thật ⇒ copy sang thư mục tạm rồi mở.
            final temp = tempRoot ??= await _sqliteTempDir();
            final dest = '${temp.path}/${DateTime.now().microsecondsSinceEpoch}'
                '_${file.name.replaceAll('/', '_')}';
            final copied =
                await DictDeviceChannel.copyDocumentToPath(uri, dest);
            if (copied) sourcePath = dest;
          }
          sourcePath ??= relToAbs[file.path];
          if (sourcePath == null || !File(sourcePath).existsSync()) {
            problems.add('${file.name}: không đọc được file');
            continue;
          }

          final dictId = md5
              .convert(utf8.encode('sqlite:${file.name}'))
              .toString()
              .substring(0, 12);
          final dbPath = '$dictDir/$dictId.dict.sqlite';

          // DICT-SKYPEDIA-001: thử adapter Skypedia trước (đa bảng);
          // nếu không phải schema Skypedia thì lùi về bộ đoán tổng quát.
          final skypediaResult = await importSkypediaDictionary(
            sourcePath: sourcePath,
            targetDbPath: dbPath,
            dictId: dictId,
            onProgress: (p, message) =>
                onProgress?.call(progressBase + 0.09 * p, message),
          );

          int entryCount;
          if (skypediaResult.isSuccess) {
            entryCount = skypediaResult.entryCount;
          } else if (skypediaResult.warning == 'not_skypedia') {
            // Không phải schema Skypedia — xoá db tạm, thử bộ đoán tổng quát.
            try {
              await DictDbService.deleteDb(dbPath);
            } catch (_) {}
            final result = await importSqliteDictionary(
              sourcePath: sourcePath,
              targetDbPath: dbPath,
              dictId: dictId,
              onProgress: (p, message) =>
                  onProgress?.call(progressBase + 0.09 * p, message),
            );
            if (!result.isSuccess) {
              problems.add('${file.name}: ${_sqliteWarningText(result.warning)}');
              continue;
            }
            entryCount = result.entryCount;
          } else {
            problems.add('${file.name}: ${_sqliteWarningText(skypediaResult.warning)}');
            continue;
          }

          final langs = detectLangPairFromFileName(file.name);
          final info = DictInfo(
            id: dictId,
            name: _sqliteDisplayName(file.name),
            sourceLang: langs.source,
            targetLang: langs.target,
            entryCount: entryCount,
            dbPath: dbPath,
            enabled: true,
            importedAt: DateTime.now(),
            storageMode: DictStorageMode.imported,
            sourceFileName: file.name,
            sourceWasFolder: false,
          );
          _dicts.removeWhere((d) => d.id == info.id);
          _dicts.add(info);
          _invalidateResources();
          imported.add(info);
        } catch (e) {
          problems.add('${file.name}: $e');
        }
      }
    } finally {
      if (tempRoot != null) {
        try {
          if (tempRoot.existsSync()) tempRoot.deleteSync(recursive: true);
        } catch (_) {
          // Dọn tạm là best effort.
        }
      }
    }

    await _saveManifest();
    onProgress?.call(
      1.0,
      imported.isEmpty
          ? 'Không import được từ điển nào'
          : 'Đã đăng ký ${imported.length} từ điển',
    );
    return DictImportOutcome(
      imported: imported,
      missingParts: problems,
      error: imported.isEmpty
          ? (problems.isEmpty
              ? 'Không import được từ điển nào'
              : 'Không import được từ điển nào: ${problems.first}')
          : null,
    );
  }

  Future<Directory> _sqliteTempDir() async {
    final temp = await getTemporaryDirectory();
    final dir = Directory(
      '${temp.path}/in4up_dict_sqlite_'
      '${DateTime.now().microsecondsSinceEpoch}',
    );
    await dir.create(recursive: true);
    return dir;
  }

  /// Mã lỗi máy → câu chrome (đã đăng ký catalog rule #5).
  String _sqliteWarningText(String? warning) {
    switch (warning) {
      case 'no_table':
        return 'File .db không có bảng từ điển phù hợp';
      case 'empty':
        return 'File .db không có dòng nào';
      case 'read_failed':
      default:
        return 'File .db không phải SQLite hợp lệ';
    }
  }

  /// Tên hiển thị: bỏ đuôi file, giữ nguyên chữ user đặt.
  String _sqliteDisplayName(String fileName) {
    final dot = fileName.lastIndexOf('.');
    final stem = dot > 0 ? fileName.substring(0, dot) : fileName;
    return stem.trim().isEmpty ? fileName : stem;
  }

  /// Import 1 set (copy hoặc link) → DictInfo; null khi MDX rỗng/đọc lỗi.
  Future<DictInfo?> _importSet(
    DictSetCandidate set, {
    required Map<String, String> relToAbs,
    required String relRoot,
    required String dictDir,
    required DictStorageMode mode,
    required Map<String, String> sourceUris,
    required String? sourceFolderOverride,
    required bool sourceWasFolder,
    void Function(double progress, String message)? onFileProgress,
  }) async {
    String absOf(DictScannedFile f) =>
        relToAbs[f.path] ?? _absoluteFromRel(f.path, relRoot);

    final fileName = set.mdx.name;
    final dictId =
        md5.convert(utf8.encode(fileName)).toString().substring(0, 12);
    final dbPath = '$dictDir/$dictId.dict.sqlite';

    // Reimport can replace a bundle before indexing completes.
    _invalidateResources();
    final absMdx = absOf(set.mdx);

    String? resourcePath;
    String? sourceFolder;
    final cssAbs = <String>[];
    final mddAbs = <String>[];
    final copyFailures = <String>[];
    final orderedMdds = DictBundleScanner.sortMddFiles(set.mddFiles);

    if (mode == DictStorageMode.imported) {
      // Stage into a fresh app-owned directory. Never delete the currently
      // registered bundle before the replacement has been fully indexed.
      // createTemp avoids collisions with concurrent imports of the same name.
      final bundleDir = await Directory(dictDir).createTemp('$dictId.bundle-');
      var accepted = false;
      try {
        for (final f in [set.mdx, ...orderedMdds, ...set.cssFiles]) {
          final abs = absOf(f);
          final dest = '${bundleDir.path}/${f.name}';
          try {
            await File(abs).copy(dest);
          } catch (_) {
            if (DictBundleScanner.isMddName(f.name) ||
                DictBundleScanner.isCssName(f.name)) {
              copyFailures.add(f.name);
              continue;
            }
            rethrow; // An MDX copy failure must never index an incomplete file.
          }
          if (DictBundleScanner.isCssName(f.name)) cssAbs.add(dest);
          if (DictBundleScanner.isMddName(f.name)) mddAbs.add(dest);
        }
        // Preserve an existing working registration rather than replacing it
        // with a degraded copy when one selected companion cannot be copied.
        if (copyFailures.isNotEmpty && _dicts.any((dict) => dict.id == dictId)) {
          throw FileSystemException(
            'Could not copy selected companion files: ${copyFailures.join(', ')}',
          );
        }
        final copiedMdx = '${bundleDir.path}/${set.mdx.name}';
        resourcePath = bundleDir.path;
        final info = await _indexAndRegister(
          set,
          mdxToParse: copiedMdx,
          dictId: dictId,
          dbPath: dbPath,
          resourcePath: resourcePath,
          storageMode: mode,
          cssPaths: cssAbs,
          mddPaths: mddAbs,
          additionalMissingResources: copyFailures,
          langProbe: copiedMdx,
          sourceFileName: set.mdx.name,
          sourceWasFolder: sourceWasFolder,
          onFileProgress: onFileProgress,
        );
        accepted = info != null;
        return info;
      } finally {
        if (!accepted) {
          try {
            await bundleDir.delete(recursive: true);
          } catch (_) {
            // Leave the staging directory if cleanup fails; never touch the
            // previous bundle or the user-selected source.
          }
        }
      }
    }

    // LINK mode — không copy; index thẳng từ nguồn.
    final mdxUri = sourceUris[set.mdx.path];
    if (mdxUri != null) {
      sourceFolder = sourceFolderOverride;
      final linkedUris = <String, String>{
        for (final file in set.allFiles)
          if (sourceUris[file.path] != null) file.path: sourceUris[file.path]!,
      };
      for (final css in set.cssFiles) {
        final uri = sourceUris[css.path];
        if (uri != null) cssAbs.add(uri);
      }
      mddAbs.addAll([
        for (final mdd in orderedMdds)
          if (sourceUris[mdd.path] != null) sourceUris[mdd.path]!,
      ]);
      return _indexAndRegister(
        set,
        mdxToParse: null,
        mdxUri: mdxUri,
        dictId: dictId,
        dbPath: dbPath,
        resourcePath: sourceFolder,
        storageMode: mode,
        sourceFolder: sourceFolder,
        cssPaths: cssAbs,
        mddPaths: mddAbs,
        langProbe: '',
        sourceUris: linkedUris,
        sourceFileName: set.mdx.name,
        sourceWasFolder: sourceWasFolder,
      );
    }

    sourceFolder = set.folder.isEmpty
        ? (relRoot.isEmpty ? _parentOf(absMdx) : relRoot)
        : (relRoot.isEmpty ? set.folder : '$relRoot/${set.folder}');
    for (final f in set.cssFiles) {
      cssAbs.add(absOf(f));
    }
    mddAbs.addAll(orderedMdds.map(absOf));
    return _indexAndRegister(
      set,
      mdxToParse: absMdx,
      dictId: dictId,
      dbPath: dbPath,
      resourcePath: sourceFolder,
      storageMode: mode,
      sourceFolder: sourceFolder,
      cssPaths: cssAbs,
      mddPaths: mddAbs,
      langProbe: absMdx,
      sourceFileName: set.mdx.name,
      sourceWasFolder: sourceWasFolder,
    );
  }

  /// Parse MDX → SQLite index rồi đăng ký DictInfo.
  Future<DictInfo?> _indexAndRegister(
    DictSetCandidate set, {
    required String? mdxToParse,
    String? mdxUri,
    required String dictId,
    required String dbPath,
    required DictStorageMode storageMode,
    String? resourcePath,
    String? sourceFolder,
    List<String> cssPaths = const [],
    List<String>? mddPaths,
    List<String> additionalMissingResources = const [],
    required String langProbe,
    Map<String, String> sourceUris = const {},
    String? sourceFileName,
    bool sourceWasFolder = true,
    void Function(double progress, String message)? onFileProgress,
  }) async {
    // Build a replacement beside the current index. If the linked URI has
    // been revoked or parsing fails, the user's last working SQLite index
    // must remain available for lookup/reselection.
    final buildDbPath =
        '$dbPath.rebuilding-${DateTime.now().microsecondsSinceEpoch}';
    try {
      await DictDbService.deleteDb(buildDbPath);
    } catch (_) {}

    final entries = <Map<String, dynamic>>[];
    var entryCount = 0;
    final parseStream = mdxUri != null
        ? MdxParser.parseSafDocument(
            mdxUri,
            dictId: dictId,
            onProgress: onFileProgress,
          )
        : MdxParser.parse(
            mdxToParse ?? (throw StateError('Missing MDX source')),
            dictId: dictId,
            onProgress: onFileProgress,
          );
    try {
      await for (final entry in parseStream) {
        entries.add(entry.toMap());
        entryCount++;
        // Tránh quá tải RAM với từ điển lớn: flush theo batch.
        if (entries.length >= 4000) {
          await DictDbService.createDb(buildDbPath);
          await DictDbService.insertBatch(buildDbPath, entries);
          entries.clear();
        }
      }
      if (entries.isNotEmpty) {
        await DictDbService.createDb(buildDbPath);
        await DictDbService.insertBatch(buildDbPath, entries);
      }
    } catch (_) {
      // Parse/link lỗi giữa chừng chỉ dọn index tạm, không đụng tới bản cũ.
      try {
        await DictDbService.deleteDb(buildDbPath);
      } catch (_) {}
      rethrow;
    }
    if (entryCount == 0) {
      try {
        await DictDbService.deleteDb(buildDbPath);
      } catch (_) {}
      return null;
    }

    await _promoteBuiltIndex(buildDbPath, dbPath);

    Map<String, String?> langInfo;
    try {
      langInfo = mdxUri != null
          ? await MdxParser.detectLanguageFromSource(
              await SafRandomAccessSource.open(mdxUri),
              fileName: sourceFileName ?? set.mdx.name,
            )
          : await MdxParser.detectLanguage(langProbe);
    } catch (_) {
      // Metadata is optional. Keep the successfully-built index even if the
      // provider disappears between parse completion and this small probe.
      langInfo = const {};
    }
    return DictInfo(
      id: dictId,
      name: langInfo['name'] ?? set.suggestedName,
      sourceLang: langInfo['source_lang'],
      targetLang: langInfo['target_lang'],
      entryCount: entryCount,
      dbPath: dbPath,
      resourcePath: resourcePath,
      enabled: true,
      importedAt: DateTime.now(),
      storageMode: storageMode,
      sourceFolder: sourceFolder,
      cssPaths: cssPaths,
      mddPaths: mddPaths,
      sourceMdxUri: mdxUri,
      sourceUris: sourceUris,
      sourceFileName: sourceFileName ?? set.mdx.name,
      sourceWasFolder: sourceWasFolder,
      missingResources: [...set.missingParts, ...additionalMissingResources],
    );
  }

  /// Replace the registered index only after the rebuilt SQLite file is
  /// complete. Keep a rollback file during the rename so a failed promotion
  /// cannot discard the previous lookup index.
  Future<void> _promoteBuiltIndex(String buildDbPath, String dbPath) async {
    final built = File(buildDbPath);
    if (!await built.exists()) {
      throw StateError('Dictionary index build did not create a database.');
    }

    // A cached read-only handle would keep the old inode/data visible after
    // the rename. Close it before replacing the file; the next lookup reopens.
    await DictDbService.closeReader(dbPath);
    final current = File(dbPath);
    final backupPath =
        '$dbPath.previous-${DateTime.now().microsecondsSinceEpoch}';
    var backedUp = false;
    if (await current.exists()) {
      await current.rename(backupPath);
      backedUp = true;
    }

    try {
      await built.rename(dbPath);
    } catch (_) {
      if (backedUp && !await current.exists()) {
        try {
          await File(backupPath).rename(dbPath);
        } catch (_) {
          // Preserve the backup if rollback itself is blocked by the platform.
        }
      }
      try {
        await DictDbService.deleteDb(buildDbPath);
      } catch (_) {}
      rethrow;
    }

    if (backedUp) {
      try {
        await File(backupPath).delete();
      } catch (_) {
        // The new index is active; orphaned backup cleanup is best effort.
      }
    }
  }

  /// Rebind an existing linked dictionary to a newly selected SAF source.
  /// Its SQLite index is deliberately untouched.
  Future<bool> relinkSafSource(
    String dictId, {
    required List<DictDeviceFile> files,
    required String? treeUri,
    required bool sourceWasFolder,
  }) {
    final selected = List<DictDeviceFile>.of(files);
    return _mutate(() => _relinkSafSource(dictId, files: selected,
      treeUri: treeUri, sourceWasFolder: sourceWasFolder));
  }

  Future<bool> _relinkSafSource(String dictId, {
    required List<DictDeviceFile> files,
    required String? treeUri,
    required bool sourceWasFolder,
  }) async {
    final dictIndex = _dicts.indexWhere((dict) => dict.id == dictId);
    if (dictIndex < 0) return false;
    final dict = _dicts[dictIndex];
    final sourceName = dict.sourceFileName?.toLowerCase();
    if (sourceName == null || sourceName.isEmpty) return false;

    final normalizedFiles = <DictDeviceFile>[];
    for (final file in files) {
      final path = DictBundleScanner.normSep(file.relativePath);
      final parts = path
          .split('/')
          .where((part) => part.isNotEmpty && part != '.')
          .toList();
      if (file.uri.isEmpty || parts.isEmpty || parts.any((part) => part == '..')) {
        continue;
      }
      normalizedFiles.add(DictDeviceFile(
        uri: file.uri,
        name: file.name,
        relativePath: parts.join('/'),
        sizeBytes: file.sizeBytes,
        extension: file.extension,
      ));
    }
    final report = DictBundleScanner.scan([
      for (final file in normalizedFiles)
        DictScannedFile(file.relativePath, sizeBytes: file.sizeBytes),
    ]);
    DictSetCandidate? match;
    for (final candidate in report.sets) {
      if (candidate.mdx.name.toLowerCase() == sourceName) {
        match = candidate;
        break;
      }
    }
    if (match == null) return false;

    final uriByPath = <String, String>{
      for (final file in normalizedFiles) file.relativePath: file.uri,
    };
    final linkedUris = <String, String>{
      for (final file in match.allFiles)
        if (uriByPath[file.path] != null) file.path: uriByPath[file.path]!,
    };
    final mdxUri = uriByPath[match.mdx.path];
    if (mdxUri == null) return false;

    _invalidateResources();
    _dicts[dictIndex] = dict.copyWith(
      sourceFolder: treeUri,
      resourcePath: treeUri,
      cssPaths: [
        for (final css in match.cssFiles)
          if (uriByPath[css.path] != null) uriByPath[css.path]!,
      ],
      mddPaths: [
        for (final mdd in DictBundleScanner.sortMddFiles(match.mddFiles))
          if (uriByPath[mdd.path] != null) uriByPath[mdd.path]!,
      ],
      sourceMdxUri: mdxUri,
      sourceUris: linkedUris,
      sourceFileName: match.mdx.name,
      sourceWasFolder: sourceWasFolder,
      needsReselect: false,
      missingResources: match.missingParts,
    );
    await _saveManifest();
    return true;
  }

  /// DICT-STATE-001: ghi dấu bộ danh mục (`packs.json`) đã sinh ra các từ điển
  /// này. Nhờ đó lần sau mở màn "Tải bộ từ điển" biết ngay là **đã cài**, thay
  /// vì so tên (tên từ điển do người dựng bộ đặt trong header .mdx nên gần như
  /// không bao giờ trùng tên bộ trong danh mục).
  Future<void> tagPackId(Iterable<String> dictIds, String packId) {
    final wanted = dictIds.toSet();
    return _mutate(() => _tagPackId(wanted, packId));
  }

  Future<void> _tagPackId(Set<String> wanted, String packId) async {
    if (wanted.isEmpty || packId.isEmpty) return;
    var changed = false;
    for (var i = 0; i < _dicts.length; i++) {
      final dict = _dicts[i];
      if (!wanted.contains(dict.id)) continue;
      if (dict.packId == packId) continue;
      _dicts[i] = dict.copyWith(packId: packId);
      changed = true;
    }
    if (changed) await _saveManifest();
  }

  /// DICT-STATE-001: đổi THỨ TỰ ƯU TIÊN của từ điển (kéo thả ở màn quản lý).
  ///
  /// Thứ tự trong manifest chính là thứ tự tra/gộp nghĩa: bộ đứng trước được
  /// ưu tiên khi cùng một từ có ở nhiều bộ (xem [lookup] duyệt
  /// `enabledDictionaries` theo đúng thứ tự này).
  Future<void> reorderDicts(List<String> orderedIds) {
    final ids = List<String>.of(orderedIds);
    return _mutate(() => _reorderDicts(ids));
  }

  Future<void> _reorderDicts(List<String> orderedIds) async {
    if (orderedIds.isEmpty || _dicts.isEmpty) return;
    final next = applyDictOrder(_dicts, orderedIds);
    var same = next.length == _dicts.length;
    if (same) {
      for (var i = 0; i < next.length; i++) {
        if (next[i].id != _dicts[i].id) {
          same = false;
          break;
        }
      }
    }
    if (same) return;
    _dicts
      ..clear()
      ..addAll(next);
    _invalidateResources();
    await _saveManifest();
  }

  Future<void> toggleDict(String dictId, bool enabled) =>
      _mutate(() => _toggleDict(dictId, enabled));

  Future<void> _toggleDict(String dictId, bool enabled) async {
    final idx = _dicts.indexWhere((d) => d.id == dictId);
    if (idx < 0 || _dicts[idx].enabled == enabled) return;
    _dicts[idx] = _dicts[idx].copyWith(enabled: enabled);
    _invalidateResources();
    await _saveManifest();
  }

  /// Đổi renderer của một bộ (DB thuần / tự động / bản gốc). Chỉ lưu lựa chọn;
  /// dữ liệu tra cứu và index SQLite không đổi.
  Future<void> setViewMode(String dictId, DictViewMode mode) =>
      _mutate(() => _setViewMode(dictId, mode));

  Future<void> _setViewMode(String dictId, DictViewMode mode) async {
    final idx = _dicts.indexWhere((d) => d.id == dictId);
    if (idx < 0 || _dicts[idx].viewMode == mode) return;
    _dicts[idx] = _dicts[idx].copyWith(viewMode: mode);
    await _saveManifest();
  }

  Future<void> deleteDict(String dictId) => _mutate(() => _deleteDict(dictId));

  Future<void> _deleteDict(String dictId) async {
    final idx = _dicts.indexWhere((d) => d.id == dictId);
    if (idx < 0) return;
    final dict = _dicts[idx];
    _invalidateResources();

    try {
      await DictDbService.deleteDb(dict.dbPath);
    } catch (e) {
      // skip
    }

    // Imported resourcePath is always the app-owned bundle created by
    // _importSet.  Do not check for a literal '/' here: Windows stores this
    // path with backslashes, so the old check leaked every bundle on Windows.
    if (dict.resourcePath != null && !dict.isLinked) {
      try {
        final appDir = await _appDocuments();
        final dictionariesRoot = Directory(
          '${appDir.path}${Platform.pathSeparator}dictionaries',
        ).absolute.path;
        final resourcePath = Directory(dict.resourcePath!).absolute.path;
        final isOwned = resourcePath == dictionariesRoot ||
            resourcePath.startsWith(
              '$dictionariesRoot${Platform.pathSeparator}',
            );
        if (isOwned) {
          await Directory(resourcePath).delete(recursive: true);
        }
      } catch (e) {
        // skip
      }
    }

    _dicts.removeAt(idx);
    _invalidateResources();
    await _saveManifest();
  }

  /// Revalidate linked sources without deleting the local SQLite index.
  /// Android links are checked by opening the persisted SAF document URI;
  /// filesystem links use the original path.
  Future<List<DictInfo>> refreshLinkedSources() => _mutate(_refreshLinkedSources);

  Future<List<DictInfo>> _refreshLinkedSources() async {
    var changed = false;
    for (var i = 0; i < _dicts.length; i++) {
      final dict = _dicts[i];
      if (!dict.isLinked) continue;

      bool accessible;
      final testProbe = linkedSourceAccessProbeOverride;
      if (testProbe != null) {
        accessible = await testProbe(dict);
      } else if (dict.sourceMdxUri != null &&
          dict.sourceMdxUri!.startsWith('content://')) {
        accessible = await DictDeviceChannel.isDocumentAccessible(
          dict.sourceMdxUri!,
        );
      } else if (dict.sourceFolder != null &&
          dict.sourceFolder!.startsWith('content://')) {
        // Old/incomplete SAF manifest: no stable MDX URI means reselect rather
        // than guessing a filesystem path from a content URI.
        accessible = false;
      } else if (dict.sourceFolder != null && dict.sourceFileName != null) {
        accessible = File(
          '${dict.sourceFolder}${Platform.pathSeparator}${dict.sourceFileName}',
        ).existsSync();
      } else if (dict.sourceFolder != null) {
        accessible = Directory(dict.sourceFolder!).existsSync();
      } else {
        // A linked manifest without any durable source locator is unusable;
        // keep its index but ask the user to reselect a source.
        accessible = false;
      }

      if (dict.needsReselect != !accessible) {
        _dicts[i] = dict.copyWith(needsReselect: !accessible);
        _invalidateResources();
        changed = true;
      }
    }
    if (changed) await _saveManifest();
    return dictionaries;
  }

  Future<String> get _manifestPath async {
    final appDir = await _appDocuments();
    return '${appDir.path}/dictionaries/manifest.json';
  }

  Future<void> _loadManifest() async {
    try {
      final path = await _manifestPath;
      final file = File(path);
      if (!file.existsSync()) return;
      final content = await file.readAsString();
      final List<dynamic> json = jsonDecode(content);
      _dicts.clear();
      for (final item in json) {
        _dicts.add(DictInfo.fromJson(item as Map<String, dynamic>));
      }
      // A missing/unreadable index is not an instruction to forget the source.
      // Keep its manifest entry so lookup can report the failed dictionary and
      // later manifest writes do not silently erase recovery information.
      // DICT-TITLE-001: manifest của bản cũ (≤1.17.0) đã lưu tên lấy nguyên
      // văn từ header .mdx (`<html><b>…</b></html>`, `Từ\điẻn\ Anh -\ Việt`).
      // Máy đang cài không cài lại từ điển ⇒ phải sửa NGAY khi nạp manifest.
      var renamed = false;
      for (var i = 0; i < _dicts.length; i++) {
        final dict = _dicts[i];
        if (!DictTitleCleaner.needsClean(dict.name)) continue;
        final clean = DictTitleCleaner.clean(dict.name);
        if (clean == null || clean.isEmpty) continue;
        _dicts[i] = dict.copyWith(name: clean);
        renamed = true;
      }
      if (renamed) await _saveManifest();
    } catch (e) {
      _dicts.clear();
    }
  }

  Future<void> _saveManifest() async {
    try {
      final path = await _manifestPath;
      final file = File(path);
      if (!file.parent.existsSync()) {
        file.parent.createSync(recursive: true);
      }
      final json = _dicts.map((d) => d.toJson()).toList();
      await file.writeAsString(jsonEncode(json));
    } catch (e) {
      // skip
    }
  }

  // ── Path helpers (thuần) ──────────────────────────────────────────────

  static String _norm(String path) => path.replaceAll('\\', '/');

  /// Path tương đối (posix) so với root; root rỗng ⇒ basename (flat pick).
  static String _relativeToRoot(String absolutePath, String relRoot) {
    final norm = _norm(absolutePath);
    if (relRoot.isEmpty) {
      final i = norm.lastIndexOf('/');
      return i < 0 ? norm : norm.substring(i + 1);
    }
    if (norm == relRoot) return '';
    if (norm.startsWith('$relRoot/')) {
      return norm.substring(relRoot.length + 1);
    }
    // File ngoài root (multi-file pick lạc folder) → dùng basename.
    final i = norm.lastIndexOf('/');
    return i < 0 ? norm : norm.substring(i + 1);
  }

  /// Dựng path tuyệt đối từ path tương đối của scanner.
  static String _absoluteFromRel(String relPath, String relRoot) {
    if (relRoot.isEmpty) return relPath;
    if (relPath.startsWith('/')) return relPath;
    return '$relRoot/$relPath';
  }

  static String _parentOf(String path) {
    final norm = _norm(path);
    final i = norm.lastIndexOf('/');
    return i < 0 ? '' : norm.substring(0, i);
  }

  static int _safeLength(String path) {
    try {
      return File(path).lengthSync();
    } catch (_) {
      return 0;
    }
  }

  static bool _listEquals(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
