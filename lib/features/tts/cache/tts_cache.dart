// lib/features/tts/cache/tts_cache.dart

import 'dart:async';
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

/// Bản chụp bộ sinh của một giọng tại một thời điểm — **kể cả `generation == 0`**.
///
/// Phải phân biệt rõ với `null`:
///   * `null` = lượt ghi này KHÔNG áp dụng kiểm bộ sinh (ví dụ không có voiceId).
///   * `VoiceGeneration(generation: 0)` = đã chụp THẬT một giọng chưa từng được
///     tạo lại. Giá trị `0` này phải được ghi thẳng vào phụ chú — TUYỆT ĐỐI không
///     được đọc bộ sinh hiện hành lúc ghi, vì nếu người dùng tạo lại giọng trong
///     lúc tổng hợp (`0 → 1`) thì audio cũ sẽ bị đóng dấu bộ sinh MỚI.
class VoiceGeneration {
  const VoiceGeneration(this.voiceId, this.generation);

  final String voiceId;
  final int generation;

  @override
  String toString() => 'VoiceGeneration($voiceId, $generation)';
}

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

  /// Khoá tuần tự hoá theo TỪNG KEY cache.
  ///
  /// Hai lượt `put` cùng key (ví dụ một lượt tổng hợp cũ xong muộn sau lượt
  /// mới) không được xen kẽ ghi tệp audio / phụ chú, và audio cũ không được ghi
  /// đè audio mới hơn.
  final Map<String, Future<void>> _keyLocks = <String, Future<void>>{};

  // Test điều phối các điểm await thật bên trong giao dịch generation.
  @visibleForTesting
  Future<void> Function(String voiceId)? debugAfterGenerationRead;
  @visibleForTesting
  Future<void> Function()? debugBeforeGenerationPublish;

  static const String _generationLock = '#voice-generations';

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
    _keyLocks.clear();
    _keyVersionChecked = false; // thư mục mới ⇒ phải kiểm lại (test dùng)
  }

  Future<T> _withKeyLock<T>(String key, Future<T> Function() action) async {
    final previous = _keyLocks[key] ?? Future<void>.value();
    final gate = Completer<void>();
    _keyLocks[key] = gate.future;
    try {
      await previous;
      return await action();
    } finally {
      gate.complete();
      if (identical(_keyLocks[key], gate.future)) _keyLocks.remove(key);
    }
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
  /// Đọc nguội và bump cùng dùng một khoá; giá trị đọc trước bump không thể
  /// ghi đè RAM sau bump. Helper bên dưới chỉ gọi khi đã giữ khoá.
  Future<int> voiceGeneration(String voiceId) async {
    final id = voiceId.trim();
    if (id.isEmpty) return 0;
    return _withKeyLock(_generationLock, () => _voiceGenerationLocked(id));
  }

  Future<int> _voiceGenerationLocked(String id) async {
    final cached = _generations[id];
    if (cached != null) return cached;
    try {
      final file = File('${await _cachePath}/$voiceGenerationFile');
      var value = 0;
      if (await file.exists()) {
        final raw = jsonDecode(await file.readAsString());
        if (raw is! Map) throw const FormatException('Invalid generations');
        if (raw.containsKey(id)) {
          final generation = raw[id];
          if (generation is! int) {
            throw const FormatException('Invalid voice generation');
          }
          // Giá trị âm là giao dịch tạo giọng chưa hoàn tất, không phải 0.
          if (generation < 0) return -1;
          value = generation;
        }
      }
      final hook = debugAfterGenerationRead;
      if (hook != null) await hook(id);
      _generations[id] = value;
      return value;
    } catch (e) {
      // Không ghi 0 vào RAM khi đọc lỗi: lần sau phải thử đọc lại.
      debugPrint('⚠️ TTS Cache: không đọc được bộ sinh "$id": $e');
      return -1; // không xác định, khác hẳn thế hệ 0 hợp lệ
    }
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
    // Mọi giọng dùng chung một tệp: khoá theo từng giọng không bảo vệ
    // chu kỳ đọc–sửa–ghi của tệp trước một giọng khác. Khoá chung cũng
    // tuần tự các lần bump cùng giọng, không làm mất bản cập nhật trên đĩa.
    return _withKeyLock(_generationLock, () async {
      final current = await _voiceGenerationLocked(id);
      if (current < 0) {
        throw StateError('Không đọc được generation; không được giả định là 0');
      }
      final next = current + 1;
      try {
        final dir = Directory(await _cachePath);
        final totals = await _readGenerationsFile(dir);
        totals[id] = next;
        final target = File('${dir.path}/$voiceGenerationFile');
        final temporary = File('${target.path}.tmp');
        await temporary.writeAsString(jsonEncode(totals), flush: true);
        final hook = debugBeforeGenerationPublish;
        if (hook != null) await hook();
        await temporary.rename(target.path);
      } catch (e) {
        // Không báo thành công và không để RAM khác đĩa.
        _generations.remove(id);
        rethrow;
      }
      _generations[id] = next;
      await _deleteVoiceEntries(id, keepGeneration: next);
      return next;
    });
  }

  Future<Map<String, int>> _readGenerationsFile(Directory dir) async {
    final out = <String, int>{};
    final file = File('${dir.path}/$voiceGenerationFile');
    if (await file.exists()) {
      final raw = jsonDecode(await file.readAsString());
      if (raw is! Map) throw const FormatException('Invalid generations');
      for (final entry in raw.entries) {
        final value = entry.value;
        if (entry.key is! String || value is! int) {
          throw const FormatException('Invalid voice generations');
        }
        out[entry.key as String] = value;
      }
    }
    for (final entry in _generations.entries) {
      final disk = out[entry.key];
      if (disk == null || (disk >= 0 && entry.value > disk)) {
        out[entry.key] = entry.value;
      }
    }
    return out;
  }

  /// Mark a clone transaction durable *before* touching its samples or codes.
  /// A negative on-disk value disables cache across a crash/restart. Retrying
  /// an interrupted clone preserves the intended next generation.
  Future<void> beginVoiceChange(String voiceId) async {
    final id = voiceId.trim();
    if (id.isEmpty) throw ArgumentError('Empty voice ID');
    await _withKeyLock(_generationLock, () async {
      final dir = Directory(await _cachePath);
      final totals = await _readGenerationsFile(dir);
      final current = totals[id] ?? 0;
      if (current >= 0) totals[id] = -(current + 2);
      await _publishVoiceGenerations(dir, totals);
      _generations.remove(id);
    });
  }

  /// Publish only after clone succeeds. On failure the durable marker remains,
  /// so old cache remains unavailable until a successful retry.
  Future<void> finishVoiceChange(String voiceId) async {
    final id = voiceId.trim();
    if (id.isEmpty) throw ArgumentError('Empty voice ID');
    await _withKeyLock(_generationLock, () async {
      final dir = Directory(await _cachePath);
      final totals = await _readGenerationsFile(dir);
      final marker = totals[id];
      if (marker == null || marker >= -1) {
        throw StateError('Voice change was not started');
      }
      final next = -marker - 1;
      totals[id] = next;
      await _publishVoiceGenerations(dir, totals);
      _generations[id] = next;
    });
  }

  Future<void> _publishVoiceGenerations(
      Directory dir, Map<String, int> totals) async {
    final target = File('${dir.path}/$voiceGenerationFile');
    final temporary = File('${target.path}.tmp');
    await temporary.writeAsString(jsonEncode(totals), flush: true);
    final hook = debugBeforeGenerationPublish;
    if (hook != null) await hook();
    await temporary.rename(target.path);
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
  /// Trả `null` chỉ khi voiceId trống; giọng chưa từng cấp vẫn chụp số 0.
  ///
  /// Dùng cặp với [put] như sau:
  /// ```dart
  /// final capture = await cache.captureVoiceGeneration(voiceId);
  /// final audio = await synthesize();            // có thể mất hàng giây
  /// await cache.put(..., capture: capture);
  /// ```
  /// Nhờ vậy audio sinh ra từ tham chiếu CŨ không bao giờ được đóng dấu bộ sinh
  /// MỚI khi người dùng tạo lại giọng chen vào giữa lúc tổng hợp.
  Future<VoiceGeneration?> captureVoiceGeneration(String? voiceId) async {
    final id = (voiceId ?? '').trim();
    if (id.isEmpty) return null;
    // Trả snapshot KỂ CẢ generation == 0: khác hoàn toàn với `null`.
    return VoiceGeneration(id, await voiceGeneration(id));
  }

  /// Bản chụp ở [capture] còn hợp lệ để GHI cache không (bộ sinh chưa đổi).
  ///
  /// Chỉ là gợi ý tối ưu: dù trả `true`, audio vẫn có thể lỗi thời ngay sau đó
  /// — nên [put] PHẢI ghi bộ sinh đã chụp vào phụ chú để [get] kiểm lại. Hàm
  /// này chỉ để tránh ghi một tệp chắc chắn vô dụng.
  Future<bool> isVoiceGenerationCurrent(VoiceGeneration? capture) async {
    if (capture == null) return true;
    return capture.generation >= 0 &&
        await voiceGeneration(capture.voiceId) == capture.generation;
  }

  /// Lưu audio vào cache — **kiểm bộ sinh TRƯỚC khi publish**.
  ///
  /// [capture] là bản chụp lấy TRƯỚC khi tổng hợp bắt đầu
  /// ([captureVoiceGeneration]). Ba trường hợp, phân biệt rạch ròi:
  ///
  ///   * `capture == null` — lượt ghi này KHÔNG áp dụng kiểm bộ sinh (không có
  ///     voiceId, hoặc engine online). Phụ chú ghi `generation: null`.
  ///   * `capture.generation == 0` — giọng chưa từng được tạo lại. Giá trị 0 ĐƯỢC
  ///     ghi thẳng vào phụ chú. Đây chính là khe 0→1 trước đây bị hở: nếu đọc bộ
  ///     sinh hiện hành lúc ghi thì audio sinh từ tham chiếu CŨ (bộ sinh 0) sẽ bị
  ///     đóng dấu bộ sinh MỚI (1).
  ///   * `capture.generation > 0` — như trên.
  ///
  /// Nếu bộ sinh đã đổi trong lúc tổng hợp, audio KHÔNG vào cache (không ghi đè
  /// bản hợp lệ, không để lại phụ chú mồ côi): ghi ra thư mục nháp `_stale/` để
  /// lượt phát đang chờ vẫn có tệp dùng, rồi trả đường dẫn nháp đó. Thư mục nháp
  /// nằm ngoài vùng LRU và không có phụ chú nên không bao giờ được `get` trả về.
  ///
  /// Hai lượt ghi cùng key được tuần tự hoá ([_withKeyLock]) và ghi qua tệp tạm
  /// + `rename` nên không có tệp dở dang nào bị đọc, và audio cũ KHÔNG ghi đè
  /// audio mới.
  Future<String> put({
    required String text,
    required String language,
    required String engineId,
    required Uint8List audioData,
    String? voiceId,
    String? modelVariant,
    double speed = 1.0,
    double pitch = 1.0,
    VoiceGeneration? capture,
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
    return _withKeyLock(key, () async {
      final dirPath = await _cachePath;
      final owner = (voiceId ?? '').trim();
      final captured = capture != null &&
              owner.isNotEmpty &&
              capture.voiceId == owner
          ? capture
          : null;

      // ── 1. Kiểm trước khi publish ──────────────────────────────────────
      // Nếu bộ sinh đã đổi trong lúc tổng hợp thì audio này thuộc tham chiếu CŨ.
      // KHÔNG được ghi vào vị trí cache (sẽ đóng dấu mới hoặc đè audio mới);
      // cũng không xoá bản mới hơn. Chỉ trả một tệp nháp cho lượt phát.
      if (captured != null &&
          (captured.generation < 0 ||
              await voiceGeneration(captured.voiceId) != captured.generation)) {
        debugPrint(
            '🧹 TTS Cache: bỏ audio tổng hợp từ bộ sinh ${captured.generation} '
            '(hiện tại đã đổi) — không đưa vào cache');
        return _writeStaleDraft(dirPath, key, audioData);
      }

      // Nếu đã có bản ghi CÙNG key mang bộ sinh hiện hành (mới hơn) thì không
      // ghi đè bằng bản ta đang giữ.
      final path = '$dirPath/$key.mp3';
      if (captured != null) {
        final existing = await _readGeneration('$path.json');
        if (existing != null && existing != captured.generation) {
          final current = await voiceGeneration(captured.voiceId);
          if (existing == current && await File(path).exists()) {
            debugPrint(
                '💾 TTS Cache: đã có bản mang bộ sinh $existing — không ghi đè');
            return path;
          }
        }
      }

      // ── 2. Ghi nguyên tử: tệp tạm cùng thư mục rồi rename ──────────────
      final tmpAudio = File('$path.tmp');
      await tmpAudio.writeAsBytes(audioData, flush: true);
      await tmpAudio.rename(path);

      // Phụ chú danh tính bản ghi — KHÔNG nằm trong khoá (khoá chỉ là hash).
      // `generation` = bộ sinh ĐÃ CHỤP (kể cả 0); `null` = không áp dụng.
      // Lỗi ghi phụ chú không được làm hỏng việc phát.
      final sidecarTmp = File('$path.json.tmp');
      try {
        await sidecarTmp.writeAsString(
            jsonEncode(<String, Object?>{
              'voiceId': voiceId,
              'generation': captured?.generation,
              'audioSha256': sha256.convert(audioData).toString(),
              'engineId': engineId,
              'language': language,
              'variant': modelVariant,
              'speed': speed,
              'pitch': pitch,
              'createdAt': DateTime.now().toIso8601String(),
            }),
            flush: true);
        await sidecarTmp.rename('$path.json');
      } catch (e) {
        // Không có phụ chú ⇒ lần `get` sau không chứng minh được chủ ⇒ bị loại.
        try {
          if (await sidecarTmp.exists()) await sidecarTmp.delete();
        } catch (_) {}
        debugPrint('⚠️ TTS Cache: không ghi được phụ chú ($key): $e');
      }

      // Kiểm LẦN NỮA sau khi ghi: bumpVoiceGeneration không giữ khoá key nên nó
      // có thể chạy xen giữa lúc ta ghi (và xoá bản ghi ta vừa tạo). Khi đó bản
      // ghi là của tham chiếu cũ ⇒ rút khỏi cache và đổi thành nháp để lượt
      // phát đang chờ vẫn có tệp.
      if (captured != null &&
          await voiceGeneration(captured.voiceId) != captured.generation) {
        try {
          await File(path).delete();
          await File('$path.json').delete();
        } catch (_) {}
        return _writeStaleDraft(dirPath, key, audioData);
      }

      debugPrint(
          '💾 TTS Cache saved: ${text.substring(0, text.length.clamp(0, 30))}...');

      // Giữ cache trong ngưỡng cho phép để tránh làm đầy disk.
      await enforceMaxSize();

      return path;
    });
  }

  /// Ghi audio KHÔNG vào cache (dùng cho lượt phát đang chờ khi bộ sinh đã đổi).
  ///
  /// Nằm trong thư mục con `_stale/` nên không bị [enforceMaxSize] hay LRU đụng
  /// tới (chúng chỉ duyệt tệp ở tầng trên), không có phụ chú nên `get` không bao
  /// giờ trả về. Dọn tệp nháp cũ khi ghi tệp mới.
  String _writeStaleDraft(String dirPath, String key, Uint8List audioData) {
    final draftDir = Directory('$dirPath/_stale');
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final file = File('${draftDir.path}/${key}_$stamp.mp3');
    try {
      draftDir.createSync(recursive: true);
      file.writeAsBytesSync(audioData, flush: true);
      // Dọn nháp cũ (> 5 phút) — không chặn đường phát nếu lỗi.
      final cutoff =
          DateTime.now().subtract(const Duration(minutes: 5));
      for (final e in draftDir.listSync()) {
        if (e is! File) continue;
        try {
          if (e.statSync().modified.isBefore(cutoff)) e.deleteSync();
        } catch (_) {}
      }
    } catch (e) {
      debugPrint('⚠️ TTS Cache: không ghi được nháp $key: $e');
    }
    return file.path;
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

  /// Lấy audio từ cache.
  ///
  /// Chốt chặn cuối về bộ sinh giọng: nếu giọng VieNeu đã từng được tạo lại
  /// (`generation > 0`) thì phụ chú phải mang ĐÚNG bộ sinh hiện hành; lệch ⇒
  /// bản ghi là của tham chiếu cũ ⇒ không dùng và dọn đi. Giọng chưa từng tạo lại
  /// (`generation == 0`) vẫn dùng được bản ghi không có phụ chú — cần cho engine
  /// online (`vi-VN-NamMinhNeural`) và giọng clone cũ do 1.40.x tạo.
  ///
  /// Chạy dưới [_withKeyLock] để một lượt [put] đang ghi không bị ta xoá nhầm.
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
    return _withKeyLock(key, () async {
      final path = '${await _cachePath}/$key.mp3';
      final file = File(path);
      if (!await file.exists() || await file.length() <= 100) return null;

      // Audio và phụ chú là hai rename độc lập. Không tin cặp VieNeu nếu
      // thiếu hash hoặc hash không khớp (kể cả generation 0); crash hay lỗi
      // ghi sidecar có thể để audio mới đi kèm sidecar cũ. Chỉ bỏ qua cache,
      // không xoá file để tránh động đến dữ liệu khác.
      if (engineId == 'vieneu_tts') {
        try {
          final metadata = jsonDecode(await File('$path.json').readAsString());
          if (metadata is! Map || metadata['audioSha256'] is! String) {
            return null;
          }
          final actualHash = sha256.convert(await file.readAsBytes()).toString();
          if (actualHash != metadata['audioSha256']) return null;
        } catch (_) {
          return null;
        }
      }

      final owner = (voiceId ?? '').trim();
      final expected = owner.isEmpty || engineId != 'vieneu_tts'
          ? 0 : await voiceGeneration(owner);
      if (expected < 0) return null;
      if (engineId == 'vieneu_tts' && owner.isNotEmpty) {
        final actual = await _readGeneration('$path.json');
        if (actual != expected) {
          // Bản ghi thuộc bộ sinh cũ (hoặc không rõ chủ) ⇒ dọn luôn cho gọn.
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
      // LRU: bản vừa dùng lại là bản đáng giữ nhất.
      try {
        await file.setLastModified(DateTime.now());
      } catch (_) {}
      return path;
    });
  }

  /// Xóa cache
  Future<void> clear() async {
    // The generation file also contains interrupted clone transactions; it
    // must survive cache eviction. Serialize with changes to that file.
    await _withKeyLock(_generationLock, () async {
      final dir = Directory(await _cachePath);
      if (await dir.exists()) {
        await for (final entity in dir.list()) {
          if (entity.path == '${dir.path}/$voiceGenerationFile') continue;
          await entity.delete(recursive: true);
        }
      }
      _generations.clear();
    });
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
