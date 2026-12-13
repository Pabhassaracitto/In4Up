// lib/features/tts/cache/tts_cache.dart

import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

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
  /// **v3 (2026-12-13)** — đổi vì lỗi "giọng clone ngắt quãng": mọi bản ghi do
  /// tham chiếu 16 kHz của 1.40.x sinh ra đều hỏng theo cùng một kiểu, và khoá
  /// cache không chứa gì về mẫu tham chiếu nên chúng sẽ sống tiếp qua bản cập
  /// nhật. Dọn một lần rồi từ đây giữ sạch bằng [clearVoice] khi tạo lại giọng.
  static const int keyVersion = 3;

  /// Giới hạn kích thước cache TTS (MB). Khi vượt ngưỡng, xoá file DÙNG LÂU
  /// NHẤT RỒI (LRU — [get] làm mới thời điểm của file trúng) để tránh làm
  /// đầy ổ lưu trữ thiết bị.
  ///
  /// TTS-PREFETCH-001: 100 MB chỉ chứa ~17 phút WAV 48 kHz của VieNeu, dùng
  /// chung mọi engine ⇒ bài đang học bị đẩy ra trước khi kịp nghe lại. 256 MB
  /// ≈ 45 phút VieNeu; vẫn nằm trong thư mục tạm (hệ điều hành dọn được).
  static const int maxCacheSizeMB = 256;

  /// Khoá SharedPreferences ghi phiên bản khoá đang dùng trên máy này.
  static const String keyVersionPrefsKey = 'tts_cache_key_version';

  String? _cacheDir;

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

  /// Lưu audio vào cache
  Future<String> put({
    required String text,
    required String language,
    required String engineId,
    required Uint8List audioData,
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
    await file.writeAsBytes(audioData);

    // Phụ chú danh tính bản ghi — KHÔNG nằm trong khoá (khoá chỉ là hash) nhưng
    // cần cho [clearVoice]: khi người dùng tạo lại giọng cùng tên, phải xoá được
    // các bản ghi do tham chiếu cũ sinh ra. Lỗi ghi phụ chú không được làm hỏng
    // việc phát: bọc try/catch và bỏ qua.
    try {
      await File('$path.json').writeAsString(jsonEncode(<String, Object?>{
        'voiceId': voiceId,
        'engineId': engineId,
        'language': language,
        'variant': modelVariant,
        'speed': speed,
        'pitch': pitch,
        'createdAt': DateTime.now().toIso8601String(),
      }));
    } catch (_) {}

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
    if (await file.exists() && await file.length() > 100) {
      debugPrint(
          '💾 TTS Cache HIT: ${text.substring(0, text.length.clamp(0, 30))}...');
      // LRU: bản vừa dùng lại là bản đáng giữ nhất ([enforceMaxSize] xoá
      // theo thời điểm sửa đổi, cũ nhất trước).
      try {
        await file.setLastModified(DateTime.now());
      } catch (_) {}
      return path;
    }

    return null;
  }

  /// Xoá mọi bản ghi của MỘT giọng (mọi engine/biến thể/tốc độ/cao độ).
  ///
  /// Vì sao cần: khoá cache là md5 của `engine_lang_voice_variant_speed_pitch_text`
  /// — **không** chứa nội dung mẫu hay thời điểm tạo giọng. Người dùng tạo lại
  /// giọng cùng tên (`Hải Đăng` → thu lại mẫu → tạo lại) thì voiceId không đổi,
  /// nên các bản ghi do tham chiếu HỎNG cũ vẫn còn và được phát lại ⇒ lỗi
  /// "ngắt quãng" tiếp tục tái hiện dù mã đã sửa. Xoá theo tiền tố không thể
  /// (khoá là hash), nên dò ngược: mỗi file cache lưu phụ chú JSON cạnh file
  /// (`<key>.json`, xem [put]) — đọc `voiceId` trong đó rồi xoá cặp file.
  Future<void> clearVoice(String voiceId) async {
    final wanted = voiceId.trim();
    if (wanted.isEmpty) return;
    final dir = Directory(await _cachePath);
    if (!await dir.exists()) return;
    var removed = 0;
    try {
      await for (final entity in dir.list()) {
        if (entity is! File || !entity.path.endsWith('.json')) continue;
        String? owner;
        try {
          final meta = jsonDecode(await entity.readAsString());
          if (meta is Map) owner = meta['voiceId']?.toString();
        } catch (_) {
          continue; // phụ chú hỏng: để nguyên, không xoá bừa
        }
        if (owner == null || owner.trim() != wanted) continue;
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
      debugPrint('⚠️ TTS Cache: không xoá được cache của giọng "$wanted": $e');
    }
    if (removed > 0) {
      debugPrint('🧹 TTS Cache: đã xoá $removed bản ghi của giọng "$wanted"');
    }
  }

  /// Xóa cache
  Future<void> clear() async {
    final dir = Directory(await _cachePath);
    if (await dir.exists()) {
      await dir.delete(recursive: true);
      await dir.create();
    }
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
