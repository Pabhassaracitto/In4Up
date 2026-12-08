/// Cách lưu dữ liệu từ điển (I4U18-DICT-001).
enum DictStorageMode {
  /// import/copy toàn bộ bundle (mdx + mdd + css + asset) vào app storage.
  imported,

  /// link/index: CHỈ build index SQLite trong app, giữ nguyên file nguồn
  /// trong thư mục user — không copy dữ liệu lớn.
  linked,
}

/// Cách HIỂN THỊ một bộ từ điển. Dữ liệu tra cứu vẫn nằm trong SQLite; đây chỉ
/// là lựa chọn renderer, không phải chế độ lưu.
enum DictViewMode {
  /// Bản gốc khi có CSS/MDD, kèm nút mở; văn bản sạch luôn có sẵn để dự phòng.
  auto,

  /// Chỉ văn bản sạch + ảnh/âm thanh rời — nhanh, không mở WebView.
  fast,

  /// Ưu tiên bản gốc (CSS đầy đủ + ảnh + âm thanh MDD) trên Android/iOS.
  original;

  static DictViewMode fromName(Object? raw) => switch (raw) {
        'fast' => DictViewMode.fast,
        'original' => DictViewMode.original,
        _ => DictViewMode.auto,
      };
}

/// Metadata cho 1 từ điển đã import.
class DictInfo {
  final String id;
  final String name;
  final String? sourceLang;
  final String? targetLang;
  final int entryCount;
  final String dbPath;
  final String? resourcePath;
  final bool enabled;
  final DateTime importedAt;

  /// Chế độ lưu (mặc định imported cho manifest cũ).
  final DictStorageMode storageMode;

  /// Thư mục/SAF tree URI nguồn khi [storageMode] == linked.
  final String? sourceFolder;

  /// File .css đi kèm set (đường dẫn tuyệt đối hoặc SAF document URI).
  final List<String> cssPaths;

  /// Exact MDD files assigned at import/relink. Null means a legacy manifest;
  /// an empty list means the bundle was scanned and no MDD was assigned.
  final List<String>? mddPaths;

  /// SAF URI của MDX chính và các file thuộc bundle, nếu nguồn nằm trong SAF.
  final String? sourceMdxUri;
  final Map<String, String> sourceUris;

  /// Basename MDX nguồn và kiểu picker, dùng cho thao tác chọn lại nguồn.
  final String? sourceFileName;
  final bool sourceWasFolder;

  /// Nguồn SAF không còn truy cập được; index SQLite vẫn được giữ.
  final bool needsReselect;

  /// Phần phụ bị thiếu lúc import (vd `.mdd (hình ảnh & âm thanh)`);
  /// từ điển vẫn tra được ở chế độ giảm cấp — UI hiện badge cảnh báo.
  final List<String> missingResources;

  /// DICT-STATE-001: id của BỘ trong danh mục `packs.json` đã sinh ra từ điển
  /// này (null = người dùng tự import file/thư mục).
  ///
  /// Vì sao cần: màn "Tải bộ từ điển" phải biết một bộ đã cài chưa. So theo
  /// TÊN không được — tên từ điển lấy từ header `.mdx` (người dựng bộ tự đặt),
  /// khác hẳn tên bộ trong danh mục ⇒ không khớp ⇒ nút "Tải & cài" vẫn xanh
  /// sau khi cài xong, người dùng tưởng chưa cài rồi tải lại.
  final String? packId;

  /// Lựa chọn renderer cho bộ này (manifest cũ mặc định [DictViewMode.auto]).
  final DictViewMode viewMode;

  const DictInfo({
    required this.id,
    required this.name,
    this.sourceLang,
    this.targetLang,
    required this.entryCount,
    required this.dbPath,
    this.resourcePath,
    this.enabled = true,
    required this.importedAt,
    this.packId,
    this.storageMode = DictStorageMode.imported,
    this.sourceFolder,
    this.cssPaths = const [],
    this.mddPaths,
    this.sourceMdxUri,
    this.sourceUris = const {},
    this.sourceFileName,
    this.sourceWasFolder = true,
    this.needsReselect = false,
    this.missingResources = const [],
    this.viewMode = DictViewMode.auto,
  });

  String get langPairLabel {
    final s = sourceLang?.toUpperCase() ?? '?';
    final t = targetLang?.toUpperCase() ?? '?';
    return '$s → $t';
  }

  bool get isLinked => storageMode == DictStorageMode.linked;

  /// Từ điển thiếu file phụ (vẫn dùng được ở chế độ giảm cấp).
  bool get hasMissingResources => missingResources.isNotEmpty;

  DictInfo copyWith({
    String? name,
    String? sourceLang,
    String? targetLang,
    int? entryCount,
    String? dbPath,
    String? resourcePath,
    bool? enabled,
    DictStorageMode? storageMode,
    String? sourceFolder,
    List<String>? cssPaths,
    List<String>? mddPaths,
    String? sourceMdxUri,
    Map<String, String>? sourceUris,
    String? sourceFileName,
    bool? sourceWasFolder,
    bool? needsReselect,
    List<String>? missingResources,
    String? packId,
    DictViewMode? viewMode,
  }) =>
      DictInfo(
        id: id,
        name: name ?? this.name,
        sourceLang: sourceLang ?? this.sourceLang,
        targetLang: targetLang ?? this.targetLang,
        entryCount: entryCount ?? this.entryCount,
        dbPath: dbPath ?? this.dbPath,
        resourcePath: resourcePath ?? this.resourcePath,
        enabled: enabled ?? this.enabled,
        importedAt: importedAt,
        packId: packId ?? this.packId,
        storageMode: storageMode ?? this.storageMode,
        sourceFolder: sourceFolder ?? this.sourceFolder,
        cssPaths: cssPaths ?? this.cssPaths,
        mddPaths: mddPaths ?? this.mddPaths,
        sourceMdxUri: sourceMdxUri ?? this.sourceMdxUri,
        sourceUris: sourceUris ?? this.sourceUris,
        sourceFileName: sourceFileName ?? this.sourceFileName,
        sourceWasFolder: sourceWasFolder ?? this.sourceWasFolder,
        needsReselect: needsReselect ?? this.needsReselect,
        missingResources: missingResources ?? this.missingResources,
        viewMode: viewMode ?? this.viewMode,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'source_lang': sourceLang,
        'target_lang': targetLang,
        'entry_count': entryCount,
        'db_path': dbPath,
        'resource_path': resourcePath,
        'enabled': enabled,
        'imported_at': importedAt.toIso8601String(),
        'storage_mode': storageMode.name,
        'pack_id': packId,
        'source_folder': sourceFolder,
        'css_paths': cssPaths,
        if (mddPaths != null) 'mdd_paths': mddPaths,
        'source_mdx_uri': sourceMdxUri,
        'source_uris': sourceUris,
        'source_file_name': sourceFileName,
        'source_was_folder': sourceWasFolder,
        'needs_reselect': needsReselect,
        'missing_resources': missingResources,
        'view_mode': viewMode.name,
      };

  factory DictInfo.fromJson(Map<String, dynamic> json) {
    final rawSourceUris = json['source_uris'];
    return DictInfo(
      id: json['id'] as String,
      name: json['name'] as String,
      sourceLang: json['source_lang'] as String?,
      targetLang: json['target_lang'] as String?,
      entryCount: json['entry_count'] as int,
      dbPath: json['db_path'] as String,
      resourcePath: json['resource_path'] as String?,
      enabled: json['enabled'] as bool? ?? true,
      importedAt: DateTime.parse(json['imported_at'] as String),
      packId: json['pack_id'] as String?,
      storageMode: json['storage_mode'] == 'linked'
          ? DictStorageMode.linked
          : DictStorageMode.imported,
      sourceFolder: json['source_folder'] as String?,
      cssPaths: (json['css_paths'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      mddPaths: (json['mdd_paths'] as List<dynamic>?)
          ?.map((e) => e.toString()).toList(),
      sourceMdxUri: json['source_mdx_uri'] as String?,
      sourceUris: rawSourceUris is Map
          ? rawSourceUris.map(
              (key, value) => MapEntry(key.toString(), value.toString()),
            )
          : const {},
      sourceFileName: json['source_file_name'] as String?,
      sourceWasFolder: json['source_was_folder'] as bool? ?? true,
      needsReselect: json['needs_reselect'] as bool? ?? false,
      viewMode: DictViewMode.fromName(json['view_mode']),
      missingResources: (json['missing_resources'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
    );
  }
}
