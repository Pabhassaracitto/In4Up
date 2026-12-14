// lib/features/tts/cache/tts_cache.dart

import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'dart:typed_data';

/// TTS-SPEED-001 — tốc độ/cao độ trong khoá cache của engine TRÊN MÁY
/// (VieNeu, Piper).
///
/// Hai engine này luôn tổng hợp ở 1,0× và tốc độ do player áp (giữ cao độ):
/// VieNeu trong audio.cpp bỏ qua `speaking_rate`/`pitch_shift`; Piper trước
/// đây áp tốc độ HAI lần (khi tổng hợp và khi phát). Khoá cố định ⇒ đổi tốc
/// độ không làm mất bản đã nghe, cũng không tạo lại một bản khác ngữ điệu
/// (VieNeu lấy mẫu ngẫu nhiên — mỗi lần tạo là một cách đọc khác).
/// Bằng đúng giá trị mặc định cũ ⇒ bản đã cache ở 1,0× vẫn dùng được.
const double kLocalTtsCacheSpeed = 1.0;
const double kLocalTtsCachePitch = 1.0;

/// Cache audio TTS đã tải về
/// Lưu file MP3 trên disk, tránh tải lại
class TtsCache {
  static final TtsCache _instance = TtsCache._();
  factory TtsCache() => _instance;
  TtsCache._();

  /// Phiên bản công thức khoá cache. TĂNG số này mỗi khi [makeKey] đổi.
  ///
  /// TTS-VOICE-CACHE-002 (audit 1.g): bản 1 ghi file theo khoá
  /// `engine + ngôn ngữ + chữ` — KHÔNG có giọng, nên bản ghi giọng mặc định
  /// (nữ) nằm lại trên máy người dùng cũ. Khi phiên bản khoá đổi, toàn bộ
  /// thư mục phải bị xoá một lần; nếu không, người dùng đã cập nhật app vẫn
  /// nghe lại giọng sai cho tới khi cache hết hạn theo dung lượng.
  ///
  /// **v3 (2026-12-13)** — đổi vì lỗi "giọng clone ngắt quãng": bản ghi do tham
  /// chiếu 16 kHz của 1.40.x sinh ra mang nội dung có khuyết điểm đã biết (mất
  /// dải trên 8 kHz, mối nối có xung), và khoá cache không chứa gì về mẫu tham
  /// chiếu nên chúng sẽ sống tiếp qua bản cập nhật. Dọn một lần, rồi từ đây giữ
  /// sạch bằng [bumpVoiceGeneration] mỗi khi tạo/tạo lại giọng.
  static const int keyVersion = 3;

  /// Giới hạn kích thước cache TTS (MB). Khi vượt ngưỡng, xoá file DÙNG LÂU
  /// NHẤT RỒI (LRU — [get] làm mới thời điểm của file trúng) để tránh làm
  /// đầy ổ lưu trữ thiết bị.
  ///
  /// TTS-PREFETCH-001: 100 MB chỉ chứa ~17 phút WAV 48 kHz của VieNeu, dùng
  /// chung mọi engine ⇒ bài đang học bị đẩy ra trước khi kịp nghe lại. 256 MB
  /// ≈ 45 phút VieNeu; vẫn nằm trong thư mục tạm (hệ điều hành dọn được).
  static const int maxCacheSizeMB = 256;

  /// Tên tệp "bộ sinh giọng" của một voiceId.
  ///
  /// Vì sao dùng bộ sinh thay vì chỉ xoá theo `voiceId`: một lượt tổng hợp đang
  /// chạy có thể ghi cache **sau** khi người dùng bấm tạo lại giọng, và phụ chú
  /// `.json` có thể thiếu/hỏng. Cả hai đều để lại bản ghi cũ dùng lại được.
  ///
  /// Nay mỗi lần tạo/tạo lại giọng sẽ **tăng bộ sinh** của voiceId đó. Bộ sinh
  /// được ghi vào phụ chú lúc `put` và được đối chiếu lúc `get`; bản ghi mang bộ
  /// sinh cũ bị coi là KHÔNG có (và bị xoá) dù tệp còn nằm trên đĩa. Mutation
  /// trong bộ nhớ đồng bộ nên không có khe hở dù hai tác vụ chạy xen kẽ.
  static const String voiceGenerationFile = '_voice_generation.json';

  /// Bộ sinh giọng đã cấp trong tiến trình này (voiceId → số hiện tại).
  ///
  /// Giữ ở bộ nhớ để `put` không phải đọc đĩa mỗi lần; `loadGeneration` vẫn đọc
  /// đĩa cho tác vụ định kỳ/khác tiến trình.
  final Map<String, int> _generations = <String, int>{};

  /// Khoá SharedPreferences ghi phiên bản khoá đang dùng trên máy này.
  static const String keyVersionPrefsKey = 'tts_cache_key_version';

  String? _cacheDir;
  bool _keyVersionChecked = false;

  /// Trỏ cache sang một thư mục cụ thể — dùng cho TEST HÀNH VI (không có
  /// `path_provider` trong môi trường test) và cho công cụ chẩn đoán.
  ///
  /// Không dùng trong luồng thật: đường thật luôn đi qua `getTemporaryDirectory`.
  @visibleForTesting
  void debugUseDirectory(String path) {
    _cacheDir = path;
    _generations.clear();
    _keyVersionChecked = false; // thư mục mới ⇒ phải kiểm lại (test dùng)
  }

  Future<String> get _cachePath async {
    if (_cacheDir == null) {
      final dir = await getTemporaryDirectory();
      _cacheDir = '${dir.path}/tts_cache';
      await _ensureKeyVersion();
    }

    final cacheFolder = Directory(_cacheDir!);
    if (!await cacheFolder.exists()) {
      await cacheFolder.create(recursive: true);
    }

    return _cacheDir!;
  }

  /// Có phải xoá cache khi phiên bản khoá đã ghi trên máy là [storedVersion]?
  ///
  /// Tách riêng để test thuần (không cần path_provider/plugin): lần đầu chạy
  /// (`null`) coi như khớp — máy mới thì chưa có gì để xoá.
  @visibleForTesting
  static bool shouldWipeForStoredVersion(int? storedVersion) {
    if (storedVersion == null) return false;
    return storedVersion != keyVersion;
  }

  /// Xoá cache một lần khi phiên bản công thức khoá đổi (chạy tối đa 1
  /// lần/tiến trình nhờ [_cachePath] memo hoá).
  Future<void> _ensureKeyVersion() async {
    final dir = _cacheDir;
    if (dir == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getInt(keyVersionPrefsKey);
      if (shouldWipeForStoredVersion(stored)) {
        final folder = Directory(dir);
        if (await folder.exists()) {
          await folder.delete(recursive: true);
        }
        debugPrint(
            '🧹 TTS Cache: phiên bản khoá $stored → $keyVersion — đã xoá cache cũ.');
      }
      if (stored != keyVersion) {
        await prefs.setInt(keyVersionPrefsKey, keyVersion);
      }
      final folder = Directory(dir);
      if (!await folder.exists()) {
        await folder.create(recursive: true);
      }
    } catch (e) {
      // Không có SharedPreferences (test/đời nền) → KHÔNG xoá gì: thà giữ
      // cache cũ còn hơn làm hỏng đường phát âm.
      debugPrint('⚠️ TTS Cache: không kiểm được phiên bản khoá: $e');
    }
  }

  /// Tạo key từ text + language + engine + GIỌNG + tốc độ + cao độ.
  ///
  /// TTS-VOICE-CACHE-001 (audit 1.g — "chọn giọng nam mà giọng nữ đọc"):
  /// key cũ chỉ gồm engine+ngôn ngữ+chữ ⇒ một file audio đọc bằng giọng
  /// mặc định (nữ) có thể được phát lại cho MỌI giọng của cùng ngôn ngữ.
  /// Giọng/tốc độ/cao độ là một phần danh tính của bản ghi nên phải nằm
  /// trong key.
  @visibleForTesting
  static String makeKey(
    String text,
    String language,
    String engineId, {
    String? voiceId,
    String? modelVariant,
    double speed = 1.0,
    double pitch = 1.0,
  }) {
    final voice = (voiceId ?? '').trim().isEmpty ? 'default' : voiceId!.trim();
    final variant = (modelVariant ?? '').trim().isEmpty
        ? 'default'
        : modelVariant!.trim();
    final input = '${engineId}_${language}_${voice}_${variant}_'
        '${speed.toStringAsFixed(2)}_${pitch.toStringAsFixed(2)}_$text';
    return md5.convert(utf8.encode(input)).toString();
  }

  /// Bộ sinh ghi trong một phụ chú; `null` khi thiếu/hỏng (coi như KHÔNG khớp).
  Future<int?> _readGeneration(String sidecarPath) async {
    try {
      final file = File(sidecarPath);
      if (!await file.exists()) return null;
      final meta = jsonDecode(await file.readAsString());
      if (meta is! Map) return null;
      final g = meta['generation'];
      return g is num ? g.toInt() : null;
    } catch (_) {
      return null;
    }
  }

  /// Đọc bộ sinh hiện tại của [voiceId] (0 nếu chưa từng cấp).
  ///
  /// Thứ tự: bộ nhớ → đĩa. Ghi bộ nhớ ngay sau khi đọc để `put` (đường nóng)
  /// không phải chạm đĩa.
  Future<int> voiceGeneration(String voiceId) async {
    final id = voiceId.trim();
    if (id.isEmpty) return 0;
    final cached = _generations[id];
    if (cached != null) return cached;
    var value = 0;
    try {
      final file = File('${await _cachePath}/$voiceGenerationFile');
      if (await file.exists()) {
        final raw = jsonDecode(await file.readAsString());
        if (raw is Map && raw[id] is num) value = (raw[id] as num).toInt();
      }
    } catch (_) {
      value = 0; // tệp hỏng ⇒ coi như 0, KHÔNG ném vào đường phát
    }
    _generations[id] = value;
    return value;
  }

  /// Hai lớp bảo vệ (cần CẢ HAI, không lớp nào thay được lớp kia):
  ///
  /// 1. **[keyVersion] = 3** — dọn MỘT LẦN toàn bộ cache khi nâng cấp. Đây là
  ///    lớp duy nhất xử lý được các giọng clone đã tạo trên 1.40.x: chúng chưa
  ///    bao giờ được cấp bộ sinh (bộ sinh = 0), nên lớp 2 không áp dụng. Nếu
  ///    `SharedPreferences` không đọc được thì `_ensureKeyVersion` bỏ qua và
  ///    lớp này KHÔNG chạy — đó là đánh đổi đã biết (thà giữ cache còn hơn làm
  ///    hỏng đường phát), giảm nhẹ nhờ lớp 2 khi người dùng tạo lại giọng.
  /// 2. **Bộ sinh** (hàm này) — xử lý mọi lần tạo/tạo lại giọng từ nay.
  ///
  /// Gọi ở MỌI đường tạo/tạo lại giọng (đơn lẻ **và** theo lô). Nhờ bộ sinh ghi
  /// vào phụ chú lúc `put`:
  ///   * bản ghi thiếu phụ chú / phụ chú hỏng ⇒ mang bộ sinh 0 ⇒ bị coi là cũ;
  ///   * một lượt tổng hợp đang chạy ghi xong sau lệnh xoá ⇒ mang bộ sinh CŨ (đọc
  ///     trước khi cấp mới) ⇒ lần `get` sau cũng bị loại.
  ///
  /// Trả về bộ sinh mới. Không bao giờ ném: hỏng cache không được làm hỏng việc
  /// tạo giọng.
  Future<int> bumpVoiceGeneration(String voiceId) async {
    final id = voiceId.trim();
    if (id.isEmpty) return 0;
    final next = (await voiceGeneration(id)) + 1;
    _generations[id] = next; // ĐỒNG BỘ: đóng khe hở với tác vụ đang chạy
    try {
      final dir = Directory(await _cachePath);
      final totals = await _readGenerationsFile(dir);
      totals[id] = next;
      await File('${dir.path}/$voiceGenerationFile')
          .writeAsString(jsonEncode(totals), flush: true);
    } catch (e) {
      debugPrint('⚠️ TTS Cache: không ghi được bộ sinh giọng "$id": $e');
    }
    await _deleteVoiceEntries(id, keepGeneration: next);
    return next;
  }

  Future<Map<String, int>> _readGenerationsFile(Directory dir) async {
    final out = <String, int>{};
    try {
      final file = File('${dir.path}/$voiceGenerationFile');
      if (await file.exists()) {
        final raw = jsonDecode(await file.readAsString());
        if (raw is Map) {
          for (final entry in raw.entries) {
            final v = entry.value;
            if (v is num) out['${entry.key}'] = v.toInt();
          }
        }
      }
    } catch (_) {}
    // Giữ cả các bộ sinh đã biết trong bộ nhớ (tệp có thể đang thiếu).
    for (final entry in _generations.entries) {
      out.putIfAbsent(entry.key, () => entry.value);
    }
    return out;
  }

  /// Xoá các bản ghi của [voiceId] mang bộ sinh KHÁC [keepGeneration].
  ///
  /// Duyệt phụ chú `.json` để biết chủ sở hữu. Bản ghi **không có** phụ chú
  /// (ghi bởi bản cũ, hoặc lượt `put` bị lỗi giữa đường) được coi là bộ sinh 0 —
  /// nên khi [keepGeneration] > 0 chúng cũng bị xoá, đúng ý "làm sạch giọng này".
  Future<void> _deleteVoiceEntries(
    String voiceId, {
    int? keepGeneration,
  }) async {
    final dir = Directory(await _cachePath);
    if (!await dir.exists()) return;
    var removed = 0;
    try {
      await for (final entity in dir.list()) {
        if (entity is! File || !entity.path.endsWith('.json')) continue;
        if (entity.path.endsWith(voiceGenerationFile)) continue;
        String? owner;
        int? generation;
        try {
          final meta = jsonDecode(await entity.readAsString());
          if (meta is Map) {
            owner = meta['voiceId']?.toString();
            final g = meta['generation'];
            if (g is num) generation = g.toInt();
          }
        } catch (_) {
          // Phụ chú hỏng: KHÔNG biết chủ sở hữu nên không xoá bừa dữ liệu khác.
          continue;
        }
        if (owner == null || owner.trim() != voiceId) continue;
        if (keepGeneration != null && generation == keepGeneration) continue;
        final audio = File(
          entity.path.substring(0, entity.path.length - '.json'.length),
        );
        try {
          if (await audio.exists()) await audio.delete();
          await entity.delete();
          removed++;
        } catch (_) {}
      }
    } catch (e) {
      debugPrint('⚠️ TTS Cache: không xoá được bản ghi của giọng "$voiceId": $e');
    }
    if (removed > 0) {
      debugPrint('🧹 TTS Cache: đã xoá $removed bản ghi cũ của giọng "$voiceId"');
    }
  }

  /// Xoá mọi bản ghi của MỘT giọng (giữ nguyên API cũ, dùng bộ sinh mới).
  Future<void> clearVoice(String voiceId) async {
    final id = voiceId.trim();
    if (id.isEmpty) return;
    await _deleteVoiceEntries(id);
  }

  /// Chụp bộ sinh của [voiceId] **TRƯỚC khi tổng hợp bắt đầu**.
  ///
  /// Trả `null` khi lần ghi này không cần kiểm bộ sinh (giọng đã cấp bộ sinh =
  /// 0, tức giọng chưa từng bị tạo lại — engine online, hoặc giọng clone cũ).
  ///
  /// Dùng cặp với [put] như sau:
  /// ```dart
  /// final capture = await cache.voiceCapture(voiceId);
  /// final audio = await synthesize();            // có thể mất hàng giây
  /// await cache.put(..., capturedGeneration: capture);
  /// ```
  /// Nhờ vậy audio sinh ra từ tham chiếu CŨ không bao giờ được đóng dấu bộ sinh
  /// MỚI khi người dùng tạo lại giọng chen vào giữa lúc tổng hợp.
  Future<int?> voiceCapture(String? voiceId) async {
    final id = (voiceId ?? '').trim();
    if (id.isEmpty) return null;
    final current = await voiceGeneration(id);
    // 0 = giọng chưa từng được tạo lại ⇒ không có gì để so, ghi như cũ.
    return current == 0 ? null : current;
  }

  /// Bản chụp ở [capture] còn hợp lệ để GHI cache không (bộ sinh chưa đổi).
  ///
  /// Chỉ là gợi ý tối ưu: dù trả `true`, audio vẫn có thể lỗi thời ngay sau đó
  /// — nên [put] PHẢI ghi bộ sinh đã chụp vào phụ chú để [get] kiểm lại. Hàm
  /// này chỉ để tránh ghi một tệp chắc chắn vô dụng.
  Future<bool> isVoiceCaptureCurrent(String? voiceId, int? capture) async {
    if (capture == null) return true;
    final id = (voiceId ?? '').trim();
    if (id.isEmpty) return true;
    return await voiceGeneration(id) == capture;
  }

  /// Lưu audio vào cache
  ///
  /// [capturedGeneration] — **bộ sinh đọc TRƯỚC khi tổng hợp bắt đầu**. Đây là
  /// tham số chống race quan trọng nhất của cache; xem [voiceCapture].
  ///
  /// Vì sao KHÔNG đọc bộ sinh ở đây: audio được tạo ra từ nội dung mẫu tham
  /// chiếu tại thời điểm **bắt đầu** tổng hợp. Nếu đọc bộ sinh tại lúc ghi (sau
  /// khi tổng hợp xong) thì một lần "tạo lại giọng" chen vào GIỮA hai mốc sẽ
  /// khiến audio cũ được đóng dấu bộ sinh MỚI ⇒ nó sống sót qua `get` và người
  /// dùng nghe lại đúng bản hỏng. Đó là race đã được nghiệm thu chỉ ra.
  ///
  /// Bỏ trống ⇒ đọc tại lúc ghi (tương thích ngược, nhưng đường tổng hợp thật
  /// LUÔN phải truyền vào).
  Future<String> put({
    required String text,
    required String language,
    required String engineId,
    required Uint8List audioData,
    String? voiceId,
    String? modelVariant,
    double speed = 1.0,
    double pitch = 1.0,
    int? capturedGeneration,
  }) async {
    final key = makeKey(
      text,
      language,
      engineId,
      voiceId: voiceId,
      modelVariant: modelVariant,
      speed: speed,
      pitch: pitch,
    );
    final path = '${await _cachePath}/$key.mp3';

    final file = File(path);
    await file.writeAsBytes(audioData);

    // Phụ chú danh tính bản ghi — KHÔNG nằm trong khoá (khoá chỉ là hash) nhưng
    // cần để invalidate theo giọng khi người dùng tạo lại giọng cùng tên.
    //
    // `generation` = bộ sinh mà nội dung audio này THUỘC VỀ, không phải bộ sinh
    // hiện tại lúc ghi. Ưu tiên giá trị người gọi đã chụp TRƯỚC khi tổng hợp.
    // Lỗi ghi phụ chú không được làm hỏng việc phát.
    int? generation = capturedGeneration;
    if (generation == null && (voiceId ?? '').trim().isNotEmpty) {
      try {
        generation = await voiceGeneration(voiceId!);
      } catch (_) {}
    }
    try {
      await File('$path.json').writeAsString(jsonEncode(<String, Object?>{
        'voiceId': voiceId,
        'generation': generation,
        'engineId': engineId,
        'language': language,
        'variant': modelVariant,
        'speed': speed,
        'pitch': pitch,
        'createdAt': DateTime.now().toIso8601String(),
      }));
    } catch (e) {
      // Không có phụ chú thì lần `get` sau không chứng minh được bản ghi này là
      // của bộ sinh hiện tại ⇒ nó sẽ bị loại. Ghi log để không im lặng.
      debugPrint('⚠️ TTS Cache: không ghi được phụ chú ($key): $e');
    }

    debugPrint(
        '💾 TTS Cache saved: ${text.substring(0, text.length.clamp(0, 30))}...');

    // Giữ cache trong ngưỡng cho phép để tránh làm đầy disk.
    await enforceMaxSize();

    return path;
  }

  /// Xoá file cache cũ nhất cho đến khi tổng dung lượng <= [maxCacheSizeMB].
  /// Chạy sau mỗi lần [put] để tránh disk văng khi người dùng đọc nhiều đoạn
  /// dài liên tiếp (tiết kiệm ổ lưu trữ thiết bị).
  Future<void> enforceMaxSize() async {
    final dir = Directory(await _cachePath);
    if (!await dir.exists()) return;

    // Thu thập các file AUDIO (bỏ phụ chú `.json` — nếu tính cả chúng thì
    // ngưỡng dung lượng bị thổi phồng gấp đôi và xoá nhầm).
    final files = <FileSystemEntity>[];
    final sidecars = <File>[];
    await for (final entity in dir.list()) {
      if (entity is! File) continue;
      if (entity.path.endsWith(voiceGenerationFile)) continue; // không phải cache
      if (entity.path.endsWith('.json')) {
        sidecars.add(entity);
        continue;
      }
      files.add(entity);
    }
    // Dọn phụ chú mồ côi (audio đã bị xoá ở lần trước).
    for (final sidecar in sidecars) {
      final audioPath =
          sidecar.path.substring(0, sidecar.path.length - '.json'.length);
      if (!await File(audioPath).exists()) {
        try {
          await sidecar.delete();
        } catch (_) {}
      }
    }
    if (files.isEmpty) return;

    // Tính tổng dung lượng.
    int totalBytes = 0;
    for (final f in files) {
      totalBytes += await (f as File).length();
    }

    const maxBytes = maxCacheSizeMB * 1024 * 1024;
    if (totalBytes <= maxBytes) return;

    // Sắp xếp theo thời gian sửa đổi: cũ nhất trước (xoá cũ trước).
    files.sort((a, b) {
      final ma = a.statSync().modified;
      final mb = b.statSync().modified;
      return ma.compareTo(mb);
    });

    // Xoá từ file cũ nhất cho khi đủ ngưỡng.
    for (final f in files) {
      if (totalBytes <= maxBytes) break;
      final file = f as File;
      final size = await file.length();
      await file.delete();
      // Xoá phụ chú đi kèm để không còn rác `.json` trỏ vào file đã mất.
      try {
        await File('${file.path}.json').delete();
      } catch (_) {}
      totalBytes -= size;
    }
  }

  /// Lấy audio từ cache
  Future<String?> get({
    required String text,
    required String language,
    required String engineId,
    String? voiceId,
    String? modelVariant,
    double speed = 1.0,
    double pitch = 1.0,
  }) async {
    final key = makeKey(
      text,
      language,
      engineId,
      voiceId: voiceId,
      modelVariant: modelVariant,
      speed: speed,
      pitch: pitch,
    );
    final path = '${await _cachePath}/$key.mp3';

    final file = File(path);
    if (!await file.exists() || await file.length() <= 100) return null;

    // ── Kiểm bộ sinh giọng ────────────────────────────────────────────────
    // Khoá cache KHÔNG chứa nội dung mẫu tham chiếu, nên một bản ghi do tham
    // chiếu cũ sinh ra vẫn nằm đúng chỗ sau khi người dùng tạo lại giọng. Đối
    // chiếu bộ sinh ở đây là chốt chặn cuối: sai/thiếu phụ chú ⇒ KHÔNG dùng.
    //
    // ⚠️ CHỈ áp cho bản ghi của giọng VieNeu đã được cấp bộ sinh (> 0). Nếu áp
    // cho mọi bản ghi thì engine online (voiceId kiểu `vi-VN-NamMinhNeural`,
    // không bao giờ bump) và mọi bản ghi cũ sẽ bị coi là hỏng và xoá — đó là
    // làm hỏng dữ liệu người dùng, không phải làm sạch.
    final owner = (voiceId ?? '').trim();
    final expected = owner.isEmpty ? 0 : await voiceGeneration(owner);
    if (expected > 0) {
      final actual = await _readGeneration('$path.json');
      if (actual != expected) {
        // Bản ghi thuộc bộ sinh cũ (hoặc không rõ chủ) ⇒ dọn luôn cho gọn,
        // không để nó chiếm chỗ trong ngân sách 256 MB.
        try {
          await file.delete();
          await File('$path.json').delete();
        } catch (_) {}
        debugPrint(
            '🧹 TTS Cache: bỏ bản ghi cũ (bộ sinh $actual ≠ $expected) — $owner');
        return null;
      }
    }

    debugPrint(
        '💾 TTS Cache HIT: ${text.substring(0, text.length.clamp(0, 30))}...');
    // LRU: bản vừa dùng lại là bản đáng giữ nhất ([enforceMaxSize] xoá
    // theo thời điểm sửa đổi, cũ nhất trước).
    try {
      await file.setLastModified(DateTime.now());
    } catch (_) {}
    return path;
  }


  /// Xóa cache
  Future<void> clear() async {
    final dir = Directory(await _cachePath);
    if (await dir.exists()) {
      await dir.delete(recursive: true);
      await dir.create();
    }
    // Bộ sinh trong bộ nhớ phải quên đi cùng: nếu không, lần `put` kế tiếp ghi
    // phụ chú mang bộ sinh cao hơn tệp (đã bị xoá) và `get` coi mọi bản ghi là cũ.
    _generations.clear();
    debugPrint('🗑️ TTS Cache cleared');
  }

  /// Kích thước cache (MB)
  Future<double> getCacheSizeMB() async {
    final dir = Directory(await _cachePath);
    if (!await dir.exists()) return 0;

    int totalBytes = 0;
    await for (final entity in dir.list()) {
      // Chỉ tính audio: phụ chú `.json` chỉ vài trăm byte nhưng làm sai lệch
      // con số người dùng thấy trong Cài đặt.
      if (entity is File && !entity.path.endsWith('.json')) {
        totalBytes += await entity.length();
      }
    }
    return totalBytes / (1024 * 1024);
  }

  /// Số file trong cache
  Future<int> getCacheCount() async {
    final dir = Directory(await _cachePath);
    if (!await dir.exists()) return 0;

    int count = 0;
    await for (final entity in dir.list()) {
      if (entity is File && !entity.path.endsWith('.json')) count++;
    }
    return count;
  }
}
