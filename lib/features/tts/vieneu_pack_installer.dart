// lib/features/tts/vieneu_pack_installer.dart
//
// PSRC-VIENEU-PACK · ADR-0091 — "Gói tiếng Việt" của VieNeu-TTS: cài TRỌN một
// chạm phần dữ liệu nặng mà trước đây người dùng phải tự tải từ Hugging Face
// rồi import tay:
//   * model `vieneu-v3-turbo-q8_0.gguf` (~188 MB, Apache-2.0);
//   * giọng mặc định `minh_quan_pro` (ref_codes.txt + speaker.emb.txt) và
//     `voices/manifest.json` — đúng bộ mà audio.cpp coi là gói mặc định
//     (`model_specs/vieneu_v3_turbo.json` của submodule đã ghim);
//   * từ điển phát âm `sea_g2p.bin` (~60 MB, sha256 ghim — dịch vụ có sẵn).
//
// Vì sao TẢI THEO NHU CẦU mà không đóng gói vào app: ~250 MB chỉ phục vụ
// người đọc tiếng Việt; người dùng ngôn ngữ khác không phải gánh. Engine
// native (vài MB) thì ĐÓNG GÓI sẵn trên Android arm64 + Windows x64 — tải mã
// native lúc chạy vừa trái chính sách Google Play vừa dễ hỏng (W^X, chữ ký).
//
// Không tự tải ngầm: app chỉ GỢI Ý (thẻ trong Cài đặt cho máy tiếng Việt, nút
// trong «Tạo bản đọc») — 250 MB qua 4G là chuyện người dùng phải đồng ý.
//
// Nguyên tắc tải: ghi `.part`, tiếp tục bằng HTTP Range khi mạng đứt, kiểm
// file (chữ ký GGUF + dung lượng / sha256 cho từ điển) rồi mới `rename`.

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:in4up_stt/tts/vieneu_model_files.dart';
import 'package:in4up_stt/tts/vieneu_tts_core.dart';
import 'package:in4up_stt/tts/vieneu_tts_paths.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'engines/vieneu_tts_engine.dart';
import 'tts_service.dart';
import 'vieneu_g2p_dictionary.dart';

/// Repo Hugging Face của TÁC GIẢ model (khớp `download.repo` trong
/// `third_party/audio.cpp/model_specs/vieneu_v3_turbo.json`).
const String kVieneuPackRepo = 'pnnbao-ump/VieNeu-TTS-v3-Turbo';

/// Id giọng mặc định của gói (audio.cpp cài kèm đúng giọng này).
const String kVieneuPackDefaultVoice = 'minh_quan_pro';

/// Dung lượng hiển thị (model Q8_0 188 MB + từ điển ~60 MB).
const int kVieneuPackApproxBytes = 188 * 1000 * 1000 + 62829820;

/// URL tải một file trong thư mục `gguf/` của repo.
String vieneuPackUrl(String relativePath) =>
    'https://huggingface.co/$kVieneuPackRepo/resolve/main/gguf/$relativePath';

/// Một file của gói: đường dẫn trong repo (dưới `gguf/`) → đích trong
/// `Documents/vieneu_tts/`.
@immutable
class VieneuPackFile {
  const VieneuPackFile(this.remote, this.local, {this.approxBytes = 0});

  final String remote;
  final String local;
  final int approxBytes;
}

/// Các file lấy từ Hugging Face (từ điển đi đường riêng, có sha256).
const List<VieneuPackFile> kVieneuPackFiles = <VieneuPackFile>[
  VieneuPackFile('voices/manifest.json', 'voices/manifest.json'),
  VieneuPackFile(
    'voices/$kVieneuPackDefaultVoice/ref_codes.txt',
    'voices/$kVieneuPackDefaultVoice/ref_codes.txt',
  ),
  VieneuPackFile(
    'voices/$kVieneuPackDefaultVoice/speaker.emb.txt',
    'voices/$kVieneuPackDefaultVoice/speaker.emb.txt',
  ),
  // Model để CUỐI: file lớn nhất, đứt giữa chừng thì các file nhỏ đã xong.
  VieneuPackFile(
    VieneuTtsCore.modelFileName,
    VieneuTtsCore.modelFileName,
    approxBytes: 188 * 1000 * 1000,
  ),
];

/// Tiếp tục tải từ byte nào? Server trả 206 cho Range ⇒ nối tiếp [partBytes];
/// trả 200 (bỏ qua Range) ⇒ tải lại từ đầu. Hàm thuần để test.
int vieneuResumeOffset({required int partBytes, required int statusCode}) =>
    statusCode == 206 && partBytes > 0 ? partBytes : 0;

/// Giai đoạn cài gói.
enum VieneuPackPhase { downloading, dictionary, verifying, done }

@immutable
class VieneuPackProgress {
  const VieneuPackProgress(this.phase, this.fraction, {this.file});

  final VieneuPackPhase phase;

  /// 0..1 trên toàn gói (ước theo dung lượng).
  final double fraction;
  final String? file;
}

/// Lỗi có [message] là câu nguồn tiếng Việt (UI dịch qua `uiText`).
class VieneuPackException implements Exception {
  const VieneuPackException(this.message, {this.detail});

  final String message;
  final String? detail;

  @override
  String toString() => detail == null ? message : '$message ($detail)';
}

/// Trạng thái gói trên đĩa (không nạp model).
@immutable
class VieneuPackStatus {
  const VieneuPackStatus({
    required this.engineShips,
    required this.nativeLibrary,
    required this.model,
    required this.dictionary,
    required this.defaultVoice,
  });

  /// Nền tảng có đóng gói engine native không (Android arm64, Windows x64).
  final bool engineShips;
  final bool nativeLibrary;
  final bool model;
  final bool dictionary;
  final bool defaultVoice;

  /// Gói dữ liệu đủ để đọc (giọng mặc định không bắt buộc — GGUF có giọng
  /// dự phòng, và người dùng có thể đã import giọng khác).
  bool get installed => model && dictionary;

  /// Có nên gợi ý cài không: nền tảng hỗ trợ + engine có mặt + thiếu dữ liệu.
  bool get canOffer => engineShips && nativeLibrary && !installed;
}

class VieneuPackInstaller {
  VieneuPackInstaller({http.Client? client})
      : _client = client ?? http.Client();

  static final VieneuPackInstaller instance = VieneuPackInstaller();

  final http.Client _client;
  bool _busy = false;
  bool get isBusy => _busy;

  Future<Directory> _dir() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(base.path, 'vieneu_tts'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<VieneuPackStatus> status() async {
    final dir = await _dir();
    final modelFile = File(p.join(dir.path, VieneuTtsCore.modelFileName));
    var model = false;
    if (await modelFile.exists()) {
      final report = await inspectVieneuModelOnDisk(modelFile.path);
      model = report.ok;
    }
    // Đã import biến thể khác (bf16) cũng tính là có model.
    if (!model) model = await VieneuTtsCore.modelPath() != null;
    final dictionary = (await VieneuG2pDictionaryService.instance.status()).installed;
    final voice = await File(p.join(dir.path, 'voices', kVieneuPackDefaultVoice,
            'ref_codes.txt'))
        .exists();
    return VieneuPackStatus(
      engineShips: VieneuTtsCore.engineShipsOnThisPlatform,
      nativeLibrary: await VieneuTtsCore.isNativeLibraryAvailable(),
      model: model,
      dictionary: dictionary,
      defaultVoice: voice,
    );
  }

  /// Cài phần còn thiếu của gói. [cancel] hoàn tất ⇒ dừng (file `.part` giữ
  /// lại để lần sau tải tiếp).
  Future<VieneuPackStatus> install({
    void Function(VieneuPackProgress progress)? onProgress,
    Future<void>? cancel,
  }) async {
    if (_busy) {
      throw const VieneuPackException('Đang cài gói tiếng Việt — chờ xong rồi thử lại.');
    }
    _busy = true;
    var cancelled = false;
    if (cancel != null) unawaited(cancel.then((_) => cancelled = true));
    try {
      final dir = await _dir();
      final before = await status();
      final pending = <VieneuPackFile>[
        for (final file in kVieneuPackFiles)
          if (!(await _alreadyHave(dir, file, before))) file,
      ];
      final dictBytes = before.dictionary ? 0 : vieneuG2pDictBytes;
      final total = pending.fold<int>(0, (a, f) => a + (f.approxBytes > 0 ? f.approxBytes : 4096)) +
          dictBytes;
      var doneBytes = 0;
      void report(VieneuPackPhase phase, int current, {String? file}) {
        final fraction =
            total <= 0 ? 1.0 : ((doneBytes + current) / total).clamp(0.0, 1.0).toDouble();
        onProgress?.call(VieneuPackProgress(phase, fraction, file: file));
      }

      for (final file in pending) {
        if (cancelled) throw const VieneuPackException('Đã huỷ — phần đã tải được giữ lại để lần sau tải tiếp.');
        final target = File(p.join(dir.path, file.local));
        await target.parent.create(recursive: true);
        await _download(
          vieneuPackUrl(file.remote),
          target,
          isCancelled: () => cancelled,
          onBytes: (received) =>
              report(VieneuPackPhase.downloading, received, file: p.basename(file.local)),
        );
        doneBytes += file.approxBytes > 0 ? file.approxBytes : 4096;
      }

      if (!before.dictionary) {
        if (cancelled) throw const VieneuPackException('Đã huỷ — phần đã tải được giữ lại để lần sau tải tiếp.');
        final cancelDict = Completer<void>();
        final watcher = Timer.periodic(const Duration(milliseconds: 300), (_) {
          if (cancelled && !cancelDict.isCompleted) cancelDict.complete();
        });
        try {
          await VieneuG2pDictionaryService.instance.download(
            cancelToken: cancelDict.future,
            onProgress: (f) => report(VieneuPackPhase.dictionary, (f * dictBytes).round(),
                file: 'sea_g2p.bin'),
          );
        } on VieneuG2pException catch (e) {
          throw VieneuPackException(
            'Không tải được từ điển phát âm sea_g2p.bin — kiểm tra mạng rồi thử lại.',
            detail: e.toString(),
          );
        } finally {
          watcher.cancel();
        }
        doneBytes += dictBytes;
      }

      // Đăng ký model qua ĐÚNG đường import (kiểm GGUF, ghi biến thể, dọn
      // worker, hỏi lại engine) — không tự làm lại logic ở đây.
      report(VieneuPackPhase.verifying, 0);
      final modelFile = File(p.join(dir.path, VieneuTtsCore.modelFileName));
      if (await modelFile.exists()) {
        try {
          await TtsService().importVieneuModel(modelFile);
        } on VieneuModelImportException catch (e) {
          try {
            await modelFile.delete();
          } catch (_) {}
          throw VieneuPackException(
            'Model tải về không dùng được (hỏng hoặc không phải GGUF) — tải lại.',
            detail: e.toString(),
          );
        }
      } else {
        await VieneuTtsEngine.instance.invalidate();
      }
      final after = await status();
      onProgress?.call(const VieneuPackProgress(VieneuPackPhase.done, 1));
      return after;
    } finally {
      _busy = false;
    }
  }

  Future<bool> _alreadyHave(Directory dir, VieneuPackFile file, VieneuPackStatus status) async {
    if (file.local == VieneuTtsCore.modelFileName) return status.model;
    final f = File(p.join(dir.path, file.local));
    return await f.exists() && await f.length() > 0;
  }

  /// Tải [url] về [target] qua `<target>.part`, tiếp tục bằng Range nếu có.
  Future<void> _download(
    String url,
    File target, {
    required bool Function() isCancelled,
    required void Function(int received) onBytes,
  }) async {
    final part = File('${target.path}.part');
    final existing = await part.exists() ? await part.length() : 0;
    final request = http.Request('GET', Uri.parse(url));
    request.headers['User-Agent'] = 'in4up (VieNeu pack)';
    if (existing > 0) request.headers['Range'] = 'bytes=$existing-';
    final http.StreamedResponse response;
    try {
      response = await _client.send(request);
    } catch (e) {
      throw VieneuPackException(
        'Không kết nối được máy chủ tải gói — kiểm tra mạng rồi thử lại.',
        detail: '$e',
      );
    }
    if (response.statusCode == 416 && existing > 0) {
      // `.part` đã đủ (lần trước đứt ngay trước rename).
      await response.stream.drain<void>();
      await part.rename(target.path);
      return;
    }
    if (response.statusCode != 200 && response.statusCode != 206) {
      await response.stream.drain<void>();
      throw VieneuPackException(
        'Máy chủ từ chối tải gói — thử lại sau.',
        detail: 'HTTP ${response.statusCode} · ${p.basename(target.path)}',
      );
    }
    final offset = vieneuResumeOffset(partBytes: existing, statusCode: response.statusCode);
    final sink = part.openWrite(mode: offset > 0 ? FileMode.append : FileMode.write);
    var received = offset;
    try {
      await for (final chunk in response.stream) {
        if (isCancelled()) {
          throw const VieneuPackException('Đã huỷ — phần đã tải được giữ lại để lần sau tải tiếp.');
        }
        sink.add(chunk);
        received += chunk.length;
        onBytes(received);
      }
    } catch (e) {
      await sink.close();
      if (e is VieneuPackException) rethrow;
      throw VieneuPackException(
        'Mạng bị gián đoạn — thử lại để tải tiếp phần còn lại.',
        detail: '$e',
      );
    }
    await sink.close();
    if (await target.exists()) await target.delete();
    await part.rename(target.path);
    debugPrint('[VieNeuPack] ✓ ${p.basename(target.path)} ($received B)');
  }
}
