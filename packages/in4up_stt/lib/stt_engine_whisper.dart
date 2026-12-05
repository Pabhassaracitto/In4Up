// ignore_for_file: non_constant_identifier_names, camel_case_types, library_private_types_in_public_api, curly_braces_in_flow_control_structures, prefer_interpolation_to_compose_strings, unintended_html_in_doc_comment, dead_null_aware_expression, unnecessary_non_null_assertion, unused_element
// packages/in2up_stt/lib/stt_engine_whisper.dart
//
// in2up v11.0 — Stateless Whisper Engine
// Đã rà soát và sửa toàn bộ FFI signatures theo whisper.cpp chuẩn.
//
// NGUỒN THAM KHẢO:
//   https://github.com/ggerganov/whisper.cpp/blob/master/whisper.h
//   Commit được verify: master branch, struct whisper_full_params
//
// NGUYÊN TẮC AN TOÀN BỘ NHỚ:
// ┌────────────────────────────────────────────────────────────────────┐
// │  1. Mọi calloc.alloc() đều có calloc.free() tương ứng trong      │
// │     finally block.                                                 │
// │  2. whisper_context được free trong finally của _transcribeCore.  │
// │  3. Không giữ Pointer qua ranh giới hàm (no escaping pointers).  │
// │  4. String C (const char*) từ Whisper KHÔNG được free —          │
// │     chúng thuộc về context, giải phóng cùng whisper_free().      │
// │  5. Struct params được cấp phát bằng calloc, giải phóng sau      │
// │     whisper_full() hoàn thành.                                    │
// └────────────────────────────────────────────────────────────────────┘

import 'dart:async';
import 'dart:ffi' as ffi;
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:path/path.dart' as path;
import 'package:whisper_flutter_new/whisper_flutter_new.dart';

import 'models/content_id.dart';
import 'models/stt_isolate_payload.dart';
import 'models/stt_config.dart';
import 'models/stt_model_info.dart';
import 'models/stt_result.dart';
import 'utils/audio_converter.dart';
import 'utils/src/whisper_chunk_guard.dart';
import 'utils/src/whisper_cli_locator.dart';
import 'utils/src/whisper_cli_runtime.dart';
import 'utils/whisper_language.dart';

// ═══════════════════════════════════════════════════════════════════════════
// PHẦN 1: FFI TYPE DEFINITIONS — ĐÃ RÀ SOÁT VỚI WHISPER.H
// ═══════════════════════════════════════════════════════════════════════════

final class WhisperContext extends ffi.Opaque {}

final class WhisperState extends ffi.Opaque {}

// ─────────────────────────────────────────────────────────────────────────────
// whisper_context_params + các struct hỗ trợ
// (whisper.h — dùng cho whisper_init_from_file_with_params)
// ─────────────────────────────────────────────────────────────────────────────

final class WhisperAhead extends ffi.Struct {
  @ffi.Int32()
  external int n_text_layer;

  @ffi.Int32()
  external int n_head;
}

final class WhisperAheads extends ffi.Struct {
  @ffi.Size()
  external int n_heads;

  external ffi.Pointer<WhisperAhead> heads;
}

final class WhisperContextParams extends ffi.Struct {
  @ffi.Bool()
  external bool use_gpu;

  @ffi.Bool()
  external bool flash_attn;

  @ffi.Int32()
  external int gpu_device;

  @ffi.Bool()
  external bool dtw_token_timestamps;

  @ffi.Int32()
  external int dtw_aheads_preset;

  @ffi.Int32()
  external int dtw_n_top;

  external WhisperAheads dtw_aheads;

  @ffi.Size()
  external int dtw_mem_size;
}

// ─────────────────────────────────────────────────────────────────────────────
// Callback typedefs (Native) cho các con trỏ hàm trong whisper_full_params
// ─────────────────────────────────────────────────────────────────────────────

typedef _WhisperNewSegmentCbN = ffi.Void Function(ffi.Pointer<WhisperContext>,
    ffi.Pointer<WhisperState>, ffi.Int32, ffi.Pointer<ffi.Void>);

typedef _WhisperProgressCbN = ffi.Void Function(ffi.Pointer<WhisperContext>,
    ffi.Pointer<WhisperState>, ffi.Int32, ffi.Pointer<ffi.Void>);

typedef _WhisperEncoderBeginCbN = ffi.Bool Function(
    ffi.Pointer<WhisperContext>, ffi.Pointer<WhisperState>, ffi.Pointer<ffi.Void>);

typedef _GgmlAbortCbN = ffi.Bool Function(ffi.Pointer<ffi.Void>);

typedef _WhisperLogitsFilterCbN = ffi.Void Function(
    ffi.Pointer<WhisperContext>,
    ffi.Pointer<WhisperState>,
    ffi.Pointer<WhisperTokenData>,
    ffi.Int32,
    ffi.Pointer<ffi.Float>,
    ffi.Pointer<ffi.Void>);

// ─────────────────────────────────────────────────────────────────────────────
// Struct nhỏ nhúng trong whisper_full_params
// ─────────────────────────────────────────────────────────────────────────────

final class _WhisperGreedyParams extends ffi.Struct {
  @ffi.Int32()
  external int best_of;
}

final class _WhisperBeamSearchParams extends ffi.Struct {
  @ffi.Int32()
  external int beam_size;

  @ffi.Float()
  external double patience;
}

final class WhisperGrammarElement extends ffi.Struct {
  @ffi.Int32()
  external int type;

  @ffi.Uint32()
  external int value;
}

final class WhisperVadParams extends ffi.Struct {
  @ffi.Float()
  external double threshold;

  @ffi.Int32()
  external int min_speech_duration_ms;

  @ffi.Int32()
  external int min_silence_duration_ms;

  @ffi.Float()
  external double max_speech_duration_s;

  @ffi.Int32()
  external int speech_pad_ms;

  @ffi.Float()
  external double samples_overlap;
}

// ─────────────────────────────────────────────────────────────────────────────
// whisper_full_params — ĐẦY ĐỦ theo whisper.h (không cắt bớt trường)
// ─────────────────────────────────────────────────────────────────────────────

final class WhisperFullParams extends ffi.Struct {
  @ffi.Int32()
  external int strategy;

  @ffi.Int32()
  external int n_threads;

  @ffi.Int32()
  external int n_max_text_ctx;

  @ffi.Int32()
  external int offset_ms;

  @ffi.Int32()
  external int duration_ms;

  @ffi.Bool()
  external bool translate;

  @ffi.Bool()
  external bool no_context;

  @ffi.Bool()
  external bool no_timestamps;

  @ffi.Bool()
  external bool single_segment;

  @ffi.Bool()
  external bool print_special;

  @ffi.Bool()
  external bool print_progress;

  @ffi.Bool()
  external bool print_realtime;

  @ffi.Bool()
  external bool print_timestamps;

  @ffi.Bool()
  external bool token_timestamps;

  @ffi.Float()
  external double thold_pt;

  @ffi.Float()
  external double thold_ptsum;

  @ffi.Int32()
  external int max_len;

  @ffi.Bool()
  external bool split_on_word;

  @ffi.Int32()
  external int max_tokens;

  @ffi.Bool()
  external bool debug_mode;

  @ffi.Int32()
  external int audio_ctx;

  @ffi.Bool()
  external bool tdrz_enable;

  external ffi.Pointer<ffi.Char> suppress_regex;

  external ffi.Pointer<ffi.Char> initial_prompt;

  @ffi.Bool()
  external bool carry_initial_prompt;

  external ffi.Pointer<ffi.Int32> prompt_tokens;

  @ffi.Int32()
  external int prompt_n_tokens;

  external ffi.Pointer<ffi.Char> language;

  @ffi.Bool()
  external bool detect_language;

  @ffi.Bool()
  external bool suppress_blank;

  @ffi.Bool()
  external bool suppress_nst;

  @ffi.Float()
  external double temperature;

  @ffi.Float()
  external double max_initial_ts;

  @ffi.Float()
  external double length_penalty;

  @ffi.Float()
  external double temperature_inc;

  @ffi.Float()
  external double entropy_thold;

  @ffi.Float()
  external double logprob_thold;

  @ffi.Float()
  external double no_speech_thold;

  external _WhisperGreedyParams greedy;

  external _WhisperBeamSearchParams beam_search;

  external ffi.Pointer<ffi.NativeFunction<_WhisperNewSegmentCbN>>
      new_segment_callback;

  external ffi.Pointer<ffi.Void> new_segment_callback_user_data;

  external ffi.Pointer<ffi.NativeFunction<_WhisperProgressCbN>>
      progress_callback;

  external ffi.Pointer<ffi.Void> progress_callback_user_data;

  external ffi.Pointer<ffi.NativeFunction<_WhisperEncoderBeginCbN>>
      encoder_begin_callback;

  external ffi.Pointer<ffi.Void> encoder_begin_callback_user_data;

  external ffi.Pointer<ffi.NativeFunction<_GgmlAbortCbN>> abort_callback;

  external ffi.Pointer<ffi.Void> abort_callback_user_data;

  external ffi.Pointer<ffi.NativeFunction<_WhisperLogitsFilterCbN>>
      logits_filter_callback;

  external ffi.Pointer<ffi.Void> logits_filter_callback_user_data;

  external ffi.Pointer<ffi.Pointer<WhisperGrammarElement>> grammar_rules;

  @ffi.Size()
  external int n_grammar_rules;

  @ffi.Size()
  external int i_start_rule;

  @ffi.Float()
  external double grammar_penalty;

  @ffi.Bool()
  external bool vad;

  external ffi.Pointer<ffi.Char> vad_model_path;

  external WhisperVadParams vad_params;
}

final class WhisperTokenData extends ffi.Struct {
  @ffi.Int32()
  external int id;

  @ffi.Int32()
  external int tid;

  @ffi.Float()
  external double p;

  @ffi.Float()
  external double plog;

  @ffi.Float()
  external double pt;

  @ffi.Float()
  external double ptsum;

  @ffi.Int64()
  external int t0;

  @ffi.Int64()
  external int t1;

  @ffi.Int64()
  external int t_dtw;

  @ffi.Float()
  external double vlen;
}

// ═══════════════════════════════════════════════════════════════════════════
// PHẦN 2: FFI FUNCTION TYPEDEFS
// ═══════════════════════════════════════════════════════════════════════════

// whisper_init_from_file_with_params — API mới (recommended trong whisper.h),
// thay thế cho whisper_init_from_file bị deprecated (có thể bị bỏ khỏi build).
typedef _WhisperContextDefaultParamsN = WhisperContextParams Function();
typedef _WhisperContextDefaultParamsD = WhisperContextParams Function();

typedef _WhisperInitFromFileWithParamsN = ffi.Pointer<WhisperContext> Function(
    ffi.Pointer<ffi.Char>, WhisperContextParams);
typedef _WhisperInitFromFileWithParamsD = ffi.Pointer<WhisperContext> Function(
    ffi.Pointer<ffi.Char>, WhisperContextParams);

// whisper_init_from_file — API deprecated, giữ lại làm fallback cho DLL cũ.
typedef _WhisperInitFromFileN = ffi.Pointer<WhisperContext> Function(
    ffi.Pointer<ffi.Char>);
typedef _WhisperInitFromFileD = ffi.Pointer<WhisperContext> Function(
    ffi.Pointer<ffi.Char>);

typedef _WhisperFreeN = ffi.Void Function(ffi.Pointer<WhisperContext>);
typedef _WhisperFreeD = void Function(ffi.Pointer<WhisperContext>);

typedef _WhisperFullDefaultParamsN = WhisperFullParams Function(ffi.Int32);
typedef _WhisperFullDefaultParamsD = WhisperFullParams Function(int);

typedef _WhisperFullN = ffi.Int32 Function(ffi.Pointer<WhisperContext>,
    WhisperFullParams, ffi.Pointer<ffi.Float>, ffi.Int32);
typedef _WhisperFullD = int Function(ffi.Pointer<WhisperContext>,
    WhisperFullParams, ffi.Pointer<ffi.Float>, int);

typedef _WhisperFullNSegsN = ffi.Int32 Function(ffi.Pointer<WhisperContext>);
typedef _WhisperFullNSegsD = int Function(ffi.Pointer<WhisperContext>);

typedef _WhisperGetSegTextN = ffi.Pointer<ffi.Char> Function(
    ffi.Pointer<WhisperContext>, ffi.Int32);
typedef _WhisperGetSegTextD = ffi.Pointer<ffi.Char> Function(
    ffi.Pointer<WhisperContext>, int);

typedef _WhisperGetSegT0N = ffi.Int64 Function(
    ffi.Pointer<WhisperContext>, ffi.Int32);
typedef _WhisperGetSegT0D = int Function(ffi.Pointer<WhisperContext>, int);

typedef _WhisperGetSegT1N = ffi.Int64 Function(
    ffi.Pointer<WhisperContext>, ffi.Int32);
typedef _WhisperGetSegT1D = int Function(ffi.Pointer<WhisperContext>, int);

typedef _WhisperFullNTokensN = ffi.Int32 Function(
    ffi.Pointer<WhisperContext>, ffi.Int32);
typedef _WhisperFullNTokensD = int Function(ffi.Pointer<WhisperContext>, int);

typedef _WhisperGetTokenDataN = WhisperTokenData Function(
    ffi.Pointer<WhisperContext>, ffi.Int32, ffi.Int32);
typedef _WhisperGetTokenDataD = WhisperTokenData Function(
    ffi.Pointer<WhisperContext>, int, int);

typedef _WhisperGetTokenTextN = ffi.Pointer<ffi.Char> Function(
    ffi.Pointer<WhisperContext>, ffi.Int32, ffi.Int32);
typedef _WhisperGetTokenTextD = ffi.Pointer<ffi.Char> Function(
    ffi.Pointer<WhisperContext>, int, int);

// ═══════════════════════════════════════════════════════════════════════════
// PHẦN 2B: LANGUAGE PINNER
// ═══════════════════════════════════════════════════════════════════════════

class _LanguagePinner {
  ffi.Pointer<Utf8>? _ptr;

  ffi.Pointer<ffi.Char> pin(String languageCode) {
    assert(_ptr == null, 'LanguagePinner đã được dùng — gọi dispose() trước');
    _ptr = languageCode.toNativeUtf8(allocator: calloc);
    return _ptr!.cast<ffi.Char>();
  }

  void dispose() {
    if (_ptr != null) {
      calloc.free(_ptr!);
      _ptr = null;
    }
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// PHẦN 3: FFI LIBRARY WRAPPER
// ═══════════════════════════════════════════════════════════════════════════

class _WhisperLib {
  // Tất cả field đều nullable vì một file .dll bất kỳ có thể KHÔNG export
  // các symbol whisper_* (vd: build thiếu -DWHISPER_SHARED). Loader sẽ kiểm
  // tra các hàm cốt lõi và ném lỗi có chẩn đoán rõ ràng thay vì crash ngầm.
  final _WhisperContextDefaultParamsD? whisperContextDefaultParams;
  final _WhisperInitFromFileWithParamsD? whisperInitFromFileWithParams;
  final _WhisperInitFromFileD? whisperInitFromFile;

  final _WhisperFreeD? whisperFree;
  final _WhisperFullDefaultParamsD? whisperFullDefaultParams;
  final _WhisperFullD? whisperFull;
  final _WhisperFullNSegsD? whisperFullNSegments;
  final _WhisperGetSegTextD? whisperFullGetSegmentText;
  final _WhisperGetSegT0D? whisperFullGetSegmentT0;
  final _WhisperGetSegT1D? whisperFullGetSegmentT1;
  final _WhisperFullNTokensD? whisperFullNTokens;
  final _WhisperGetTokenDataD? whisperFullGetTokenData;
  final _WhisperGetTokenTextD? whisperFullGetTokenText;

  /// Lookup một symbol nhưng KHÔNG ném lỗi nếu thiếu → trả về null.
  /// Dùng try/catch quanh [ffi.DynamicLibrary.lookupFunction] (giống cách
  /// [ffi.DynamicLibrary.open] có thể ném lỗi khi symbol không tồn tại).
  static T? _safe<T>(T Function() block) {
    try {
      return block();
    } catch (_) {
      return null;
    }
  }

  static _WhisperContextDefaultParamsD? _lookupContextDefaultParams(
          ffi.DynamicLibrary dylib) =>
      _safe(() => dylib
          .lookupFunction<_WhisperContextDefaultParamsN,
              _WhisperContextDefaultParamsD>('whisper_context_default_params'));

  static _WhisperInitFromFileWithParamsD? _lookupInitFromFileWithParams(
          ffi.DynamicLibrary dylib) =>
      _safe(() => dylib
          .lookupFunction<_WhisperInitFromFileWithParamsN,
              _WhisperInitFromFileWithParamsD>(
              'whisper_init_from_file_with_params'));

  static _WhisperInitFromFileD? _lookupInitFromFile(ffi.DynamicLibrary dylib) =>
      _safe(() => dylib.lookupFunction<_WhisperInitFromFileN, _WhisperInitFromFileD>(
          'whisper_init_from_file'));

  static _WhisperFreeD? _lookupFree(ffi.DynamicLibrary dylib) =>
      _safe(() => dylib.lookupFunction<_WhisperFreeN, _WhisperFreeD>(
          'whisper_free'));

  static _WhisperFullDefaultParamsD? _lookupFullDefaultParams(
          ffi.DynamicLibrary dylib) =>
      _safe(() => dylib.lookupFunction<_WhisperFullDefaultParamsN,
          _WhisperFullDefaultParamsD>('whisper_full_default_params'));

  static _WhisperFullD? _lookupFull(ffi.DynamicLibrary dylib) =>
      _safe(() => dylib.lookupFunction<_WhisperFullN, _WhisperFullD>(
          'whisper_full'));

  static _WhisperFullNSegsD? _lookupFullNSegments(ffi.DynamicLibrary dylib) =>
      _safe(() => dylib.lookupFunction<_WhisperFullNSegsN, _WhisperFullNSegsD>(
          'whisper_full_n_segments'));

  static _WhisperGetSegTextD? _lookupGetSegText(ffi.DynamicLibrary dylib) =>
      _safe(() => dylib.lookupFunction<_WhisperGetSegTextN, _WhisperGetSegTextD>(
          'whisper_full_get_segment_text'));

  static _WhisperGetSegT0D? _lookupGetSegT0(ffi.DynamicLibrary dylib) =>
      _safe(() => dylib.lookupFunction<_WhisperGetSegT0N, _WhisperGetSegT0D>(
          'whisper_full_get_segment_t0'));

  static _WhisperGetSegT1D? _lookupGetSegT1(ffi.DynamicLibrary dylib) =>
      _safe(() => dylib.lookupFunction<_WhisperGetSegT1N, _WhisperGetSegT1D>(
          'whisper_full_get_segment_t1'));

  static _WhisperFullNTokensD? _lookupFullNTokens(ffi.DynamicLibrary dylib) =>
      _safe(() => dylib.lookupFunction<_WhisperFullNTokensN, _WhisperFullNTokensD>(
          'whisper_full_n_tokens'));

  static _WhisperGetTokenDataD? _lookupGetTokenData(ffi.DynamicLibrary dylib) =>
      _safe(() => dylib.lookupFunction<_WhisperGetTokenDataN, _WhisperGetTokenDataD>(
          'whisper_full_get_token_data'));

  static _WhisperGetTokenTextD? _lookupGetTokenText(ffi.DynamicLibrary dylib) =>
      _safe(() => dylib.lookupFunction<_WhisperGetTokenTextN, _WhisperGetTokenTextD>(
          'whisper_full_get_token_text'));

  _WhisperLib(ffi.DynamicLibrary dylib)
      : whisperContextDefaultParams = _lookupContextDefaultParams(dylib),
        whisperInitFromFileWithParams = _lookupInitFromFileWithParams(dylib),
        whisperInitFromFile = _lookupInitFromFile(dylib),
        whisperFree = _lookupFree(dylib),
        whisperFullDefaultParams = _lookupFullDefaultParams(dylib),
        whisperFull = _lookupFull(dylib),
        whisperFullNSegments = _lookupFullNSegments(dylib),
        whisperFullGetSegmentText = _lookupGetSegText(dylib),
        whisperFullGetSegmentT0 = _lookupGetSegT0(dylib),
        whisperFullGetSegmentT1 = _lookupGetSegT1(dylib),
        whisperFullNTokens = _lookupFullNTokens(dylib),
        whisperFullGetTokenData = _lookupGetTokenData(dylib),
        whisperFullGetTokenText = _lookupGetTokenText(dylib);
}

class SttEngineWhisper {
  /// Đường chạy Whisper cho Mobile (Android/iOS) qua plugin
  /// [whisper_flutter_new]. Plugin này bundle sẵn native lib cho mobile và
  /// PHẢI chạy trên Main Thread (dùng MethodChannel) — không nằm trong Isolate.
  ///
  /// Đây là "known-good path" đã từng hoạt động trên Android trước refactor
  /// v11 (xem commit gốc trong packages/vipsound_stt). Refactor đã thay nó
  /// bằng FFI-in-isolate chỉ chạy trên desktop, làm Android mất đường
  /// transcription từ file. Path này khôi phục lại cho mobile.
  ///
  /// UPDATE v6: Thu test Android sang FFI isolate de tiet kiem RAM nhung FFI
  /// libwhisper.so khong tim thay tren Android -> fallback CLI gay loi
  /// "Khong tim thay whisper binary: whisper-cli.exe" tren Android.
  /// => Quay lai MethodChannel cho Android, giu cac fix OOM: 15s chunk, tiny fallback, pause player, skip waveform reload.
  static bool get isMobilePluginSupported =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS || Platform.isMacOS);

  // ── CHỐNG RACE REQUEST NATIVE — fix crash SIGSEGV "request+740" ──────────
  //
  // Mỗi whisper.transcribe() = plugin chạy Isolate.run() gọi C++ request()
  // → whisper_init_from_file(MODEL) + whisper_full + whisper_free. Code C++
  // của plugin KHÔNG check NULL sau whisper_init_from_file: nếu init fail
  // (OOM RAM — thường khi HAI init chạy song song vì user cancel LRC rồi
  // bấm tạo lại ngay; hoặc model file mất giữa job) thì whisper_full(NULL)
  // → SIGSEGV SEGV_MAPERR addr ~0x180, crash TOÀN BỘ process. Dart
  // try/catch KHÔNG bắt được signal native — chỉ có thể phòng ngừa.
  //
  // Guard: mọi request transcribe phải ĐỢI request native trước đó kết thúc
  // THẬT SỰ — kể cả request "bị bỏ rơi" khi cancel (future của nó vẫn tiếp
  // tục chạy trong isolate của plugin dù app đã dừng await). Kết quả:
  // không bao giờ có 2 whisper_init_from_file chạy song song.
  // Lưu ý: giữ Completer (không Future) để check được isCompleted —
  // Future KHÔNG có getter isCompleted (chỉ Completer mới có).
  static Completer<void>? _nativeInflight;

  static Future<T> _withExclusiveNative<T>(Future<T> Function() start) async {
    final prev = _nativeInflight;
    final done = Completer<void>();
    _nativeInflight = done;
    try {
      if (prev != null && !prev.isCompleted) {
        debugPrint(
          '[Whisper] Request native trước đó chưa xong (bị bỏ dở khi cancel?) '
          '— đợi kết thúc trước để tránh 2 whisper_init_from_file song song '
          '(nguyên nhân OOM → init NULL → SIGSEGV)',
        );
        // 10 phút: chunk 15s trên máy yếu + model base cũng khó quá mức này.
        // Timeout vẫn cho chạy tiếp — hung request nghĩa là process đã gần chết.
        await prev.future.timeout(const Duration(minutes: 10), onTimeout: () {});
      }
      return await start();
    } finally {
      if (!done.isCompleted) done.complete();
      if (identical(_nativeInflight, done)) {
        _nativeInflight = null;
      }
    }
  }

  /// Đảm bảo file model mà plugin sẽ load — plugin HARD CODE
  /// `<modelDir>/ggml-<model>.bin` (WhisperModel.getPath) — trùng với model
  /// app đã verify.
  ///
  /// TẠI SAO CẦN (STT-CRASH-001, crash 2 — single request):
  /// C++ của plugin KHÔNG check NULL sau whisper_init_from_file. Nếu file
  /// plugin load bị thiếu/hỏng/sai bản thì init trả NULL → whisper_full(NULL)
  /// → SIGSEGV SEGV_MAPERR 0x180. Tình huống thực tế trên máy user:
  /// model manager verify `ggml-tiny-q5_1.bin` (32MB) nhưng plugin load
  /// `ggml-tiny.bin` — file CŨ từ phiên bản app trước (user chỉ build lại,
  /// không xóa app) có thể bị truncate/sai định dạng → init fail → crash
  /// ngay chunk đầu, không cần race.
  ///
  /// Copy model đã verify (hoặc candidate hợp lệ lớn nhất) sang tên file
  /// của plugin. Lặp lại mỗi lần transcribe — copySync no-op nếu size khớp.
  static void ensurePluginModelFile({
    required String modelDir,
    required WhisperModelLevel level,
    String? verifiedModelPath,
  }) {
    try {
      // Model `.en` được "dịch" sang tên plugin trong thư mục alias riêng.
      final targetDir = pluginModelDir(modelDir, level);
      final pluginName = 'ggml-${_mapToPluginModel(level).modelName}.bin';
      final pluginFile = File(path.join(targetDir, pluginName));

      File? preferred;
      if (verifiedModelPath != null && verifiedModelPath.isNotEmpty) {
        final v = File(verifiedModelPath);
        if (v.existsSync() && v.lengthSync() > 1000000) preferred = v;
      }
      if (preferred == null) {
        // Fallback: quét candidates (f32 trước, rồi quantized variants),
        // chọn file hợp lệ đầu tiên.
        final base = 'ggml-${_mapToPluginModel(level).modelName}';
        // Model `.en` có tên file khác tên plugin (`ggml-tiny.en.bin` vs
        // `ggml-tiny.bin`) — quét đúng tên của level, nếu không sẽ "nhặt"
        // nhầm file đa ngữ cùng kích thước trong thư mục model.
        final candidates = <String>[
          if (level.isEnglishOnly) ...level.candidateFileNames else pluginName,
          ...['q5_1', 'q4_0', 'q5_0', 'q8_0'].map(
            (q) => level.isEnglishOnly ? '$base.en-$q.bin' : '$base-$q.bin',
          ),
        ];
        for (final name in candidates) {
          final f = File(path.join(modelDir, name));
          if (f.existsSync() && f.lengthSync() > 1000000) {
            preferred = f;
            break;
          }
        }
      }
      if (preferred == null) return;

      if (pluginFile.existsSync()) {
        if (pluginFile.lengthSync() == preferred.lengthSync()) return;
        debugPrint(
          '[Whisper] ⚠️ File plugin $pluginName '
          '(size=${pluginFile.lengthSync()}) khác model đã verify '
          '(${preferred.path}, size=${preferred.lengthSync()}) — copy đè để '
          'tránh whisper_init_from_file trả NULL (SIGSEGV)',
        );
      } else {
        debugPrint(
            '[Whisper] File plugin $pluginName thiếu — copy từ ${preferred.path}');
      }
      // Symlink khi hệ thống cho phép (tiết kiệm dung lượng cho model .en
      // nặng), fallback copy — plugin chỉ cần đọc được file tại path này.
      var linked = false;
      try {
        if (pluginFile.existsSync()) pluginFile.deleteSync();
        Link(pluginFile.path).createSync(preferred.path);
        linked = true;
      } catch (_) {
        linked = false;
      }
      if (!linked) preferred.copySync(pluginFile.path);
      debugPrint(
          '[Whisper] ✅ Model cho plugin: ${pluginFile.path} '
          '(size=${pluginFile.lengthSync()}, link=$linked)');
    } catch (e) {
      debugPrint('[Whisper] ⚠️ Không align được model cho plugin: $e');
    }
  }

  /// Transcribe file trên Mobile (Main Thread) bằng plugin whisper_flutter_new.
  static Future<SttResult> transcribeMobile({
    required String audioPath,
    required String modelDir,
    required WhisperModelLevel level,
    required String language,
    required bool wordTimestamps,
    required String audioFingerprint,
  }) async {
    final sw = Stopwatch()..start();
    // Mã ngôn ngữ đã chuẩn hóa riêng cho Whisper ('hi-IN' → 'hi',
    // 'pi'/mã lạ → 'auto'). whisper.cpp từ chối mã ngoài danh sách.
    final whisperLang = WhisperLanguage.code(language);

    // Plugin yêu cầu WAV 16kHz mono.
    final wavPath =
        await AudioConverter.convertToWhisperCompatible(audioPath) ?? audioPath;

    final whisper = Whisper(
      model: _mapToPluginModel(level),
      modelDir: pluginModelDir(modelDir, level),
    );

    debugPrint('🎙️ Whisper (mobile plugin) đang transcribe: $wavPath');
    // Serialize request native (chống 2 whisper_init song song → xem
    // _withExclusiveNative).
    final transcribeResult = await _withExclusiveNative(
      () => whisper.transcribe(
        transcribeRequest: TranscribeRequest(
          audio: wavPath,
          isTranslate: false,
          isNoTimestamps: false,
          splitOnWord: wordTimestamps,
          diarize: false,
          // ★ whisper.cpp chỉ nhận 99 mã của nó hoặc "auto" — 'hi-IN'/'pi'
          //   sẽ báo "unknown language" và giết cả job.
          language: whisperLang,
        ),
      ),
    );

    if (wavPath != audioPath) {
      await AudioConverter.cleanupConvertedFile(wavPath);
    }

    final result = _parsePluginResult(
      transcribeResult,
      audioFingerprint: audioFingerprint,
      language: language,
      processingTime: sw.elapsed,
    );
    sw.stop();
    return result;
  }

  static Future<SttResult> transcribeMobileChunked({
    required String audioPath,
    required String modelDir,
    required WhisperModelLevel level,
    required String language,
    required bool wordTimestamps,
    required String audioFingerprint,
    int chunkDurationSeconds = 30,
    int maxChunks = 0,
    SttSegmentGrouping grouping = SttSegmentGrouping.sentence,
    void Function(int chunkIndex, int chunkCount, SttResult partial)? onChunkDone,
    bool Function()? shouldCancel,
    // allowModelDowngrade = false khi người dùng đã chọn model cụ thể (chip
    // BASE/SMALL… trong UI) → KHÔNG tự hạ về tiny nữa. Trước đây mọi file
    // >60s đều bị ép tiny bất kể lựa chọn → Hindi ra chữ Latin.
    bool allowModelDowngrade = true,
  }) async {
    final sw = Stopwatch()..start();
    final chunkSw = Stopwatch();
    // whisper.cpp chỉ nhận 99 mã của nó hoặc "auto" (xem WhisperLanguage).
    final whisperLang = WhisperLanguage.code(language);
    if (whisperLang != language) {
      debugPrint('[Whisper] Ngôn ngữ "$language" → whisper code "$whisperLang"');
    }

    String wavPath;
    String baseName;
    bool isFullConverted = false;
    int? originalDurationMs;

    try {
      originalDurationMs = await AudioConverter.probeDurationMs(audioPath);
    } catch (_) {
      originalDurationMs = null;
    }

    // FIX OOM v2: ha nguong long-file xuong 60s (truoc 5phut) de tranh crash 3phut+base model tren low-RAM device
    // File dai 60s+ se KHONG convert full WAV 16k mono truoc, ma cat truc tiep tu file goc va resample tung chunk
    final isLongFile = originalDurationMs != null && originalDurationMs > 60 * 1000; // >60s
    var effectiveChunkDuration = chunkDurationSeconds;

    // Quay lai 15s cho nhanh sau khi xoa app cu fix OOM 38s - truoc ep 10s gay cham
    if (originalDurationMs != null && originalDurationMs > 60 * 1000) {
      effectiveChunkDuration = effectiveChunkDuration > 15 ? 15 : effectiveChunkDuration;
    }
    // Tren Android, ep chunk max 15s cho moi file de can bang toc do/RAM
    try {
      if (Platform.isAndroid) {
        if (effectiveChunkDuration > 15) {
          debugPrint('[Whisper] Android ep chunk 15s (goc $effectiveChunkDuration)s - quay lai 15s sau khi xoa app cu fix OOM');
          effectiveChunkDuration = 15;
        }
      }
    } catch (_) {}

    // Chi fallback tiny khi file dai >60s, khong ep cho moi file Android nua (user xoa app cu da chay duoc 38s)
    // ★ allowModelDowngrade=false (user chon model tay) → GIU model do:
    //   script ngoài Latin (Devanagari/Hán/Hangul/Thái…) cần ≥ base mới ra
    //   đúng chữ, tiny thường "Latin-hóa" kết quả.
    var effectiveLevel = level;
    final shouldForceTiny = () {
      if (!allowModelDowngrade) return false;
      if (level == WhisperModelLevel.tiny) return false;
      return originalDurationMs != null && originalDurationMs > 60 * 1000;
    }();
    if (shouldForceTiny) {
      try {
        final tinyNames = WhisperModelLevel.tiny.candidateFileNames; // ['ggml-tiny.bin']
        var tinyExists = false;
        for (final n in tinyNames) {
          if (File(path.join(modelDir, n)).existsSync()) {
            tinyExists = true;
            break;
          }
        }
        if (tinyExists) {
          debugPrint('[Whisper] File dai ${originalDurationMs! ~/ 1000}s + model $level -> tu dong fallback tiny de tranh OOM');
          effectiveLevel = WhisperModelLevel.tiny;
        } else {
          debugPrint('[Whisper] File dai ${originalDurationMs! ~/ 1000}s + model $level nhung khong co tiny, van dung $level nhung giam chunk $effectiveChunkDuration s');
        }
      } catch (_) {}
    }

    if (isLongFile) {
      debugPrint('[Whisper] File dai ${originalDurationMs ~/ 1000}s >60s, CAT TRUC TIEP TU FILE GOC (skip full WAV) chunk=${effectiveChunkDuration}s level=$effectiveLevel');
      wavPath = audioPath;
      baseName = path.basenameWithoutExtension(audioPath);
      isFullConverted = false;
    } else {
      debugPrint('[Whisper] File ngan ${originalDurationMs ?? 0}ms, convert sang WAV 16k mono... chunk=${effectiveChunkDuration}s');
      final converted = await AudioConverter.convertToWhisperCompatible(audioPath);
      wavPath = converted ?? audioPath;
      baseName = path.basenameWithoutExtension(wavPath);
      isFullConverted = converted != null && converted != audioPath;
    }

    // Tinh so chunk - dung effectiveChunkDuration
    final totalChunks = await AudioConverter.getChunkCount(wavPath, chunkDurationSeconds: effectiveChunkDuration);
    final effectiveTotal = (maxChunks > 0 && totalChunks > maxChunks) ? maxChunks : totalChunks;

    debugPrint('[Whisper] File dai ~${totalChunks * effectiveChunkDuration}s, chia $effectiveTotal chunks x ${effectiveChunkDuration}s - isLongFile=$isLongFile level=$effectiveLevel origLevel=$level');

    // Model hạ cấp (effectiveLevel) có thể khác model user chọn → align lại
    // file plugin cho ĐÚNG level sẽ nạp (idempotent, chỉ stat khi đã khớp).
    ensurePluginModelFile(modelDir: modelDir, level: effectiveLevel);
    // Thư mục plugin thật sự đọc (model `.en` nằm trong plugin_alias/…).
    final pluginDir = pluginModelDir(modelDir, effectiveLevel);
    final whisper = Whisper(
      model: _mapToPluginModel(effectiveLevel),
      modelDir: pluginDir,
    );

    final allSegments = <SttSegment>[];
    final allWords = <SttWord>[];
    final chunkTimes = <int>[]; // luu thoi gian xu ly tung chunk de tinh ETA
    // PSRC-198: sổ chunk của job này — một chunk hỏng không được giết cả job
    // (xem utils/src/whisper_chunk_guard.dart).
    final chunkBudget = WhisperChunkFailureBudget();
    // Track only files returned by this job; a directory-wide basename sweep
    // can delete an input WAV or another job's files with a similar name.
    final jobChunks = <String>{};

    try {
      for (var i = 0; i < effectiveTotal; i++) {
        if (shouldCancel?.call() ?? false) {
          debugPrint('⏹️ Whisper bi huy tai chunk $i/$effectiveTotal');
          break;
        }

        // PSRC-198: mốc thời gian của chunk là HÀM của chỉ số chunk, không
        // cộng dồn theo từng nhánh — chunk bị bỏ qua/lỗi ở bất kỳ nhánh nào
        // cũng không làm lệch mốc của các chunk sau.
        final chunkMsOffset = i * effectiveChunkDuration * 1000;

        chunkSw.reset();
        chunkSw.start();

        // LAZY: cat 1 chunk tai day, khong cat san truoc
        debugPrint('[Whisper] Dang cat chunk $i/$effectiveTotal... isLongFile=$isLongFile dur=${effectiveChunkDuration}s level=$effectiveLevel');
        final chunkPath = await AudioConverter.cutSingleChunk(
          inputWavPath: wavPath,
          chunkIndex: i,
          chunkDurationSeconds: effectiveChunkDuration,
          customBaseName: baseName,
        );

        if (chunkPath == null) {
          debugPrint('[Whisper] Khong cat duoc chunk $i, bo qua');
          chunkBudget.recordSkipped();
          continue;
        }

        jobChunks.add(chunkPath);

        // ── Pre-flight TRƯỚC khi vào C++ (fix crash SIGSEGV) ──────────────
        // (a) Chunk WAV hỏng / RỖNG / quá ngắn → bỏ qua chunk thay vì ném
        //     xuống native.
        //     PSRC-198: chốt cũ chỉ so `size < 44`. FFmpeg cắt chunk ĐUÔI nằm
        //     tại/sau điểm hết file vẫn "thành công" và ghi WAV 78 byte chỉ
        //     có header (0 mẫu) ⇒ lọt chốt ⇒ với ngôn ngữ `auto` whisper.cpp
        //     trả "failed to process audio" và CẢ JOB hỏng ở chunk cuối.
        //     Giờ đọc header để biết số mẫu thật.
        final chunkVerdict = await inspectChunkFile(chunkPath);
        if (!chunkVerdict.shouldTranscribe) {
          debugPrint(
            '[Whisper] Chunk $i/$effectiveTotal khong co gi de nhan dien '
            '(${chunkVerdict.name}) — bo qua, KHONG dua xuong native',
          );
          chunkBudget.recordSkipped();
          try {
            await AudioConverter.cleanupChunkFile(chunkPath);
            jobChunks.remove(chunkPath);
          } catch (_) {
            // The outer finally retries any owned chunk that could not be removed.
          }
          continue;
        }
        // (b) Model file bi mat/hong GIUA job (Android thuong xoa file app
        //     khi thieu storage; user co the xoa model trong Settings trong
        //     khi job dai van chay) → C++ whisper_init_from_file se tra NULL
        //     va plugin KHONG check NULL → whisper_full(NULL) → SIGSEGV.
        //     Fail sớm bên Dart với lỗi rõ ràng.
        final modelBin = File(
          path.join(
            pluginDir,
            'ggml-${_mapToPluginModel(effectiveLevel).modelName}.bin',
          ),
        );
        final modelBytes = modelBin.existsSync() ? modelBin.lengthSync() : 0;
        if (modelBytes <= 1000000) {
          throw StateError(
            'Model Whisper bi mat/hong GIUA job: ${modelBin.path} '
            '(size=$modelBytes). Tai lai model (Settings → STT Model) '
            'rồi tạo lời lại.',
          );
        }

        debugPrint('🎙️ Chunk $i/$effectiveTotal: $chunkPath (bat dau transcribe)');

        try {
          // Serialize request native — KHÔNG BAO GIỜ 2 whisper_init_from_file
          // chạy song song (xem _withExclusiveNative).
          final chunkResult = await _withExclusiveNative(
            () => whisper.transcribe(
              transcribeRequest: TranscribeRequest(
                audio: chunkPath,
                isTranslate: false,
                isNoTimestamps: false,
                splitOnWord: wordTimestamps,
                diarize: false,
                language: whisperLang,
              ),
            ),
          );

          final parsed = _parsePluginResult(
            chunkResult,
            audioFingerprint: audioFingerprint,
            language: language,
            processingTime: Duration.zero,
            grouping: grouping,
          );

          for (final seg in parsed.segments) {
            final shifted = seg.shiftByMs(
              chunkMsOffset,
              audioFingerprint: audioFingerprint,
            );
            allSegments.add(shifted);
            allWords.addAll(shifted.words);
          }

          chunkBudget.recordTranscribed();
          chunkSw.stop();
          chunkTimes.add(chunkSw.elapsedMilliseconds);

          // Tinh ETA
          final avgTime = chunkTimes.isEmpty ? 0 : chunkTimes.reduce((a, b) => a + b) ~/ chunkTimes.length;
          final remaining = effectiveTotal - i - 1;
          final etaMs = avgTime * remaining;
          final etaMin = (etaMs / 60000).ceil();
          final percent = ((i + 1) / effectiveTotal * 100).toStringAsFixed(1);

          debugPrint('[Whisper] Chunk $i xong ${chunkSw.elapsedMilliseconds}ms - $percent% - ETA: ${etaMin}phut - Tong ${allSegments.length} segments');

          // Goi callback voi progress kem ETA de UI hien
          onChunkDone?.call(i, effectiveTotal, _buildChunkPartial(
            segments: List<SttSegment>.from(allSegments),
            audioFingerprint: audioFingerprint,
            language: language,
          ));

        } catch (e, st) {
          // PSRC-198: trước đây KHÔNG có nhánh catch ⇒ một chunk native báo
          // lỗi (điển hình: chunk đuôi → "failed to process audio") ném
          // thẳng ra ngoài vòng lặp, vứt mọi chunk đã nhận diện xong. Giờ bỏ
          // qua chunk đó và chạy tiếp; lỗi lặp lại quá ngưỡng thì dừng bằng
          // lỗi đầu tiên (mỗi lần lỗi plugin rò một whisper_context).
          final mayContinue = chunkBudget.recordNativeFailure(e, st);
          final nextStep = mayContinue
              ? 'bo qua chunk nay, chay tiep'
              : 'qua nguong ${chunkBudget.maxNativeFailures} chunk loi, dung job';
          debugPrint(
            '[Whisper] ⚠️ Chunk $i/$effectiveTotal loi native: $e — $nextStep',
          );
          if (!mayContinue) chunkBudget.throwFirstError();
        } finally {
          // Release the owned directory and its bookkeeping, not just the WAV.
          // On failure retain the path so the outer finally can retry.
          try {
            await AudioConverter.cleanupChunkFile(chunkPath);
            jobChunks.remove(chunkPath);
          } catch (e) {
            debugPrint('[Whisper] Khong xoa duoc chunk $chunkPath: $e');
          }

          // Nhường event loop + delay de GC thu hoi native memory (Scudo) - tang len de fix 38s OOM
          await Future<void>.delayed(const Duration(milliseconds: 500));
        }

        // Moi 3 chunk, delay dai hon de he thong thu hoi RAM native - tang tu 500ms len 1000ms
        if (i % 3 == 2) {
          debugPrint('[Whisper] Nghi 1000ms de giai phong RAM native sau 3 chunks... fix 38s OOM');
          await Future<void>.delayed(const Duration(milliseconds: 1000));
        }
      }
    } finally {
      // Don file convert tam - chi neu co convert full truoc do
      if (isFullConverted) {
        await AudioConverter.cleanupConvertedFile(wavPath);
      }
      // Retry cleanup only for chunk paths created by this transcription.
      for (final chunkPath in jobChunks) {
        try {
          await AudioConverter.cleanupChunkFile(chunkPath);
        } catch (e) {
          debugPrint('[Whisper] Khong xoa duoc chunk $chunkPath: $e');
        }
      }
    }

    // PSRC-198: không chunk nào ra chữ mà CÓ chunk native báo lỗi ⇒ đó là
    // lỗi thật của job (không trả "thành công rỗng").
    chunkBudget.throwIfNothingTranscribed();

    sw.stop();
    debugPrint(
      '[Whisper] Hoan thanh ${allSegments.length} segments trong '
      '${sw.elapsed.inSeconds}s (chunk: ${chunkBudget.transcribed} xong, '
      '${chunkBudget.skipped} bo qua, ${chunkBudget.nativeFailures} loi)',
    );

    return SttResult(
      fullText: allSegments.map((s) => s.text).join(' ').trim(),
      segments: allSegments,
      engineUsed: SttEngineType.whisper,
      language: language,
      processingTime: sw.elapsed,
      audioFingerprint: audioFingerprint,
      hasWordTimestamps: allWords.isNotEmpty,
    );
  }

  /// PSRC-198 — soi một chunk WAV TRƯỚC khi đưa xuống whisper.cpp.
  ///
  /// Chỉ đọc vài KB đầu file (header). Không soi được (lỗi I/O) ⇒ trả
  /// [WhisperChunkVerdict.transcribe]: để native tự quyết, lỗi của nó đi qua
  /// [WhisperChunkFailureBudget] chứ không giết cả job.
  static Future<WhisperChunkVerdict> inspectChunkFile(String chunkPath) async {
    try {
      final file = File(chunkPath);
      if (!await file.exists()) return WhisperChunkVerdict.skipCorrupt;
      final length = await file.length();
      if (length < 44) return WhisperChunkVerdict.skipCorrupt;
      final raf = await file.open();
      try {
        final want = length < kWhisperChunkHeaderProbeBytes
            ? length
            : kWhisperChunkHeaderProbeBytes;
        final head = await raf.read(want);
        return assessWhisperChunk(head: head, fileLength: length);
      } finally {
        await raf.close();
      }
    } catch (e) {
      debugPrint('[Whisper] Khong soi duoc chunk $chunkPath: $e');
      return WhisperChunkVerdict.transcribe;
    }
  }

  /// Gom các segment đã có thành một SttResult tạm (cho progress/stream).
  static SttResult _buildChunkPartial({
    required List<SttSegment> segments,
    required String audioFingerprint,
    required String language,
  }) {
    return SttResult(
      fullText: segments.map((s) => s.text).join(' ').trim(),
      segments: segments,
      engineUsed: SttEngineType.whisper,
      language: language,
      processingTime: Duration.zero,
      audioFingerprint: audioFingerprint,
      hasWordTimestamps: segments.any((s) => s.words.isNotEmpty),
    );
  }

  /// Parse kết quả plugin → SttResult.
  ///
  /// Plugin trả về segments ở mức TỪ (do `splitOnWord: true`). Ta gom từ
  /// thành các đoạn (câu) theo khoảng lặng — đúng như code cũ — để:
  ///  - LRC có dòng theo ĐOẠN (không phải từng chữ);
  ///  - VẪN giữ word-timestamps trong mỗi segment để hỗ trợ highlight
  ///    kiểu karaoke nếu cần.
  static SttResult _parsePluginResult(
    dynamic output, {
    required String audioFingerprint,
    required String language,
    required Duration processingTime,
    SttSegmentGrouping grouping = SttSegmentGrouping.sentence,
  }) {
    try {
      if (output == null) {
        return SttResult.empty(SttEngineType.whisper);
      }
      final response = output as WhisperTranscribeResponse;
      final rawSegments = response.segments ?? const [];

      if (rawSegments.isEmpty) {
        return SttResult.empty(SttEngineType.whisper);
      }

      // Bước 1: thu thập tất cả word với timestamp.
      final words = <SttWord>[];
      for (final seg in rawSegments) {
        final text = seg.text.trim();
        if (text.isEmpty) continue;
        if (_isNoise(text)) continue;

        words.add(SttWord(
          word: text,
          startSeconds: seg.fromTs.inMilliseconds / 1000.0,
          endSeconds: seg.toTs.inMilliseconds / 1000.0,
          confidence: 1.0,
        ));
      }

      if (words.isEmpty) {
        return SttResult.empty(SttEngineType.whisper);
      }

      // Bước 2: gom từ thành đoạn theo câu hoặc cụm (grouping).
      final segments = _groupWordsIntoSegments(
        words,
        audioFingerprint: audioFingerprint,
        grouping: grouping,
      );

      return SttResult(
        fullText: segments.map((s) => s.text).join(' ').trim(),
        segments: segments,
        engineUsed: SttEngineType.whisper,
        language: language,
        processingTime: processingTime,
        audioFingerprint: audioFingerprint,
        hasWordTimestamps:
            segments.any((s) => s.words.isNotEmpty),

      );
    } catch (e) {
      debugPrint('❌ Whisper mobile parse error: $e');
      return SttResult.empty(SttEngineType.whisper);
    }
  }

  /// Gom danh sách word thành các SttSegment (câu hoặc cụm).
  ///
  ///  - sentence: cắt khi gặp cuối câu (dấu `. ! ? …`) — dòng dài, ít dòng.
  ///  - phrase  : cắt theo khoảng lặng >0.7s — dòng ngắn, nhiều dòng.
  /// Cả hai đều cắt ở cuối list. Mỗi segment giữ `words` để hỗ trợ karaoke.
  static List<SttSegment> _groupWordsIntoSegments(
    List<SttWord> words, {
    required String audioFingerprint,
    SttSegmentGrouping grouping = SttSegmentGrouping.sentence,
  }) {
    final segments = <SttSegment>[];
    List<SttWord> current = [];

    for (var i = 0; i < words.length; i++) {
      current.add(words[i]);

      var breakHere = false;
      if (i < words.length - 1) {
        if (grouping == SttSegmentGrouping.phrase) {
          final gap = words[i + 1].startSeconds - words[i].endSeconds;
          if (gap > 0.7) breakHere = true;
        } else {
          // sentence: tách khi từ hiện tại kết thúc bằng dấu câu.
          if (_endsSentence(words[i].word)) breakHere = true;
        }
      }
      if (i == words.length - 1) breakHere = true;

      if (breakHere) {
        final startMs = (current.first.startSeconds * 1000).round();
        final text = current.map((w) => w.word).join(' ');
        segments.add(SttSegment(
          id: segments.length,
          uid: ContentId.segmentUid(
            audioFingerprint: audioFingerprint,
            startMs: startMs,
            text: text,
          ),
          startSeconds: current.first.startSeconds,
          endSeconds: current.last.endSeconds,
          text: text,
          words: List<SttWord>.from(current),
          avgConfidence: 1.0,
        ));
        current.clear();
      }
    }

    return segments;
  }

  /// Kiểm tra một từ có kết thúc bằng dấu câu (kết thúc câu) hay không.
  static bool _endsSentence(String word) {
    if (word.isEmpty) return false;
    return RegExp(r'[.!?…]$').hasMatch(word.trim());
  }

  static bool _isNoise(String text) {
    final upper = text.toUpperCase();
    return upper.contains('[MUSIC]') ||
        upper.contains('[NOISE]') ||
        upper.contains('[LAUGHTER]');
  }

  static WhisperModel _mapToPluginModel(WhisperModelLevel level) {
    switch (level) {
      case WhisperModelLevel.tiny:
      // WHISPER-VARIANT-001: plugin `whisper_flutter_new` KHÔNG có enum cho
      // model `.en` (chỉ tiny/base/small/medium/large-v1/large-v2). ggml `.en`
      // có cùng kiến trúc với bản đa ngữ cùng kích thước ⇒ nạp bằng đúng enum
      // kích thước đó từ thư mục alias riêng (xem [pluginModelDir]).
      case WhisperModelLevel.tinyEn:
        return WhisperModel.tiny;
      case WhisperModelLevel.base:
      case WhisperModelLevel.baseEn:
        return WhisperModel.base;
      case WhisperModelLevel.small:
      case WhisperModelLevel.smallEn:
        return WhisperModel.small;
      case WhisperModelLevel.medium:
      case WhisperModelLevel.mediumEn:
        return WhisperModel.medium;
      case WhisperModelLevel.large:
        return WhisperModel.largeV2;
    }
  }

  /// Thư mục model mà plugin sẽ đọc.
  ///
  /// - Model đa ngữ: chính `<modelDir>` (như cũ).
  /// - Model `.en`: `<modelDir>/plugin_alias/<level>/` chứa bản sao tên
  ///   `ggml-<kích thước>.bin` — tránh đè file đa ngữ cùng tên và tránh
  ///   plugin tự tải bản đa ngữ khi thiếu file.
  static String pluginModelDir(String modelDir, WhisperModelLevel level) {
    final subdir = level.pluginAliasSubdir;
    if (subdir.isEmpty) return modelDir;
    final dir = Directory(path.join(modelDir, subdir));
    try {
      if (!dir.existsSync()) dir.createSync(recursive: true);
    } catch (e) {
      debugPrint('[Whisper] ⚠️ Không tạo được thư mục alias: $e');
    }
    return dir.path;
  }

  Future<SttResult> transcribe(
    String audioPath, {
    required WhisperModelLevel level,
    required String language,
    required bool wordTimestamps,
    required String modelPath,
    String audioFingerprint = '',
  }) {
    return _transcribeCore(
      audioPath: audioPath,
      modelPath: modelPath,
      language: language,
      wordTimestamps: wordTimestamps,
      audioFingerprint: audioFingerprint,
    );
  }

  void dispose() {}

  static Future<SttIsolateResult> runInIsolate(
    SttIsolatePayload payload,
  ) async {
    final sw = Stopwatch()..start();
    try {
      final result = await _transcribeCore(
        audioPath: payload.audioPath,
        modelPath: payload.modelPath,
        language: payload.language,
        wordTimestamps: payload.wordTimestamps,
        audioFingerprint: payload.audioFingerprint,
      );
      sw.stop();
      return SttIsolateResult(
        success: true,
        fullText: result.fullText,
        engineUsed: result.engineUsed.name,
        language: result.language,
        processingTimeMs: sw.elapsedMilliseconds,
        hasWordTimestamps: result.hasWordTimestamps,
        audioFingerprint: result.audioFingerprint,
        segmentsJson: result.segments.map((s) => s.toJson()).toList(),
      );
    } catch (e) {
      return SttIsolateResult.failure('Lỗi: $e');
    }
  }

  static Future<SttResult> _transcribeCore({
    required String audioPath,
    required String modelPath,
    required String language,
    required bool wordTimestamps,
    required String audioFingerprint,
  }) async {
    final sw = Stopwatch()..start();

    // ── Đường 1: FFI trực tiếp (cần whisper.dll build với WHISPER_SHARED) ──
    //
    // WHISPER-CLI-WIN-001: chỉ thử FFI khi có hàm đọc WAV → PCM thật. Trước
    // đây bộ đọc PCM là stub trả `[]`, nên đường FFI chạy
    // `whisper_full` với 0 mẫu rồi mới rơi xuống CLI — vừa chậm vừa che mất
    // lỗi thật. Không có PCM loader thì đi CLI ngay (đường đã được kiểm).
    final lib = whisperPcmLoader == null ? null : _tryLoadWhisperLib();
    if (lib != null) {
      try {
        final pcmSamples = await whisperPcmLoader!(audioPath);
        if (pcmSamples.isEmpty) {
          throw StateError('Không đọc được mẫu PCM từ audio.');
        }
        final ctxPtr = _initWhisperContext(lib, modelPath);
        try {
          final returnCode = _buildAndRunWhisper(
            lib: lib,
            ctx: ctxPtr,
            language: language,
            wordTimestamps: wordTimestamps,
            pcmSamples: Float32List.fromList(pcmSamples),
          );
          if (returnCode != 0)
            throw Exception('whisper_full() thất bại: $returnCode');
          final segments = _parseWhisperSegments(
              lib: lib,
              ctx: ctxPtr,
              fingerprint: audioFingerprint,
              wordTimestamps: wordTimestamps);
          sw.stop();
          return SttResult(
            fullText: segments.map((s) => s.text).join(' ').trim(),
            segments: segments,
            engineUsed: SttEngineType.whisper,
            language: language,
            processingTime: sw.elapsed,
            audioFingerprint: audioFingerprint,
            hasWordTimestamps:
                wordTimestamps && segments.any((s) => s.words.isNotEmpty),
          );
        } finally {
          _freeWhisperContext(lib, ctxPtr);
        }
      } catch (e) {
        debugPrint('⚠️ Whisper FFI thất bại, chuyển sang CLI: $e');
      }
    }

    // ── Đường 2: CLI whisper-cli.exe (bộ chạy whisper.cpp, app tự cài được) ──
    return _transcribeViaCli(
      audioPath: audioPath,
      modelPath: modelPath,
      language: language,
      wordTimestamps: wordTimestamps,
      audioFingerprint: audioFingerprint,
    );
  }

  /// Chạy CLI whisper.cpp (`whisper-cli.exe`, hoặc `whisper.exe` bản cũ) rồi
  /// parse file SRT.
  ///
  /// WHISPER-CLI-WIN-001 (audit 1.29.0-Beta) — hai lỗi người dùng gặp trên
  /// Windows và cách chữa tận gốc ở đây:
  ///
  ///  1) `Bad state: Khong tim thay whisper binary: whisper-cli.exe`
  ///     ⇒ việc tìm binary chuyển sang [WhisperCliLocator]: bộ chạy app tự
  ///       cài (documents/whisper_runtime), env `WHISPER_PATH`, cạnh .exe,
  ///       `windows/libs` (chạy từ source), PATH, vị trí cài phổ biến.
  ///       Câu báo lỗi nói rõ ĐÃ TÌM Ở ĐÂU + 3 cách chữa.
  ///
  ///  2) `whisper.exe thất bại (exit -1073741515)` với STDOUT/STDERR RỖNG
  ///     ⇒ `0xC0000135 STATUS_DLL_NOT_FOUND`. "4 file" mà người dùng hay chép
  ///       thiếu `whisper.dll`; loader Windows chạy trước `main()` nên không
  ///       có log nào. Nay trước khi chạy, app đọc **import table của PE** để
  ///       biết thiếu DLL nào và báo đúng tên file — xem
  ///       `utils/src/whisper_cli_runtime.dart`.
  static Future<SttResult> _transcribeViaCli({
    required String audioPath,
    required String modelPath,
    required String language,
    required bool wordTimestamps,
    required String audioFingerprint,
  }) async {
    final sw = Stopwatch()..start();

    // ── Kiểm tra model TRƯỚC (lỗi hay gặp, câu báo rõ ràng) ────────────────
    final modelFile = File(modelPath);
    if (!modelFile.existsSync()) {
      throw StateError(
        'Model Whisper không tồn tại: $modelPath\n'
        'Hãy tải model trong Settings > STT Model hoặc kiểm tra đường dẫn.',
      );
    }
    if (modelFile.lengthSync() < 1000000) {
      throw StateError(
        'File model Whisper quá nhỏ (${modelFile.lengthSync()} byte): $modelPath\n'
        'File có thể bị tải dở/hỏng — hãy tải lại model.',
      );
    }

    // ── Tìm binary + soi DLL phụ thuộc ─────────────────────────────────────
    final location = WhisperCliLocator.resolve();
    if (!location.found) {
      throw StateError(
        describeMissingBinary(
          searched: location.searched,
          suggestedDir: WhisperCliLocator.suggestedDirectory(),
        ),
      );
    }

    final probe = location.probe;
    if (probe != null && !probe.scanned) {
      debugPrint(
        '[WhisperCLI] ⚠️ Không đọc được import table của ${location.binaryPath} '
        '(file hỏng?) — vẫn thử chạy.',
      );
    }
    // Không chặn ở đây: DLL có thể nằm trong thư mục đã thêm vào PATH. Chỉ
    // ghi log để nếu tiến trình chết với 0xC0000135 thì câu báo lỗi bên dưới
    // đã có sẵn chẩn đoán.
    if (probe != null && probe.scanned && !probe.isRunnable) {
      debugPrint('[WhisperCLI] ⚠️ Thiếu DLL theo import table: ${probe.summary}');
    }

    // ── Convert sang WAV 16 kHz mono (whisper.cpp yêu cầu) ────────────────
    String? wavPath;
    try {
      wavPath = await AudioConverter.convertToWhisperCompatible(audioPath) ?? audioPath;
    } catch (e) {
      throw StateError('Lỗi convert audio sang WAV 16k: $e');
    }
    if (!File(wavPath).existsSync()) {
      throw StateError('File WAV tạm không tồn tại sau convert: $wavPath');
    }

    final outBase = path.join(
      Directory.systemTemp.path,
      'in2up_whisper_${DateTime.now().millisecondsSinceEpoch}',
    );

    final args = buildWhisperCliArgs(
      modelPath: modelPath,
      wavPath: wavPath,
      // WhisperLanguage đã chuẩn hóa: 1 trong 99 mã hoặc 'auto'.
      language: WhisperLanguage.code(language),
      outBase: outBase,
    );

    debugPrint('[Whisper CLI] ${location.binaryPath} ${args.join(' ')}');

    final result = await _runWhisperCliProcess(
      location: location,
      args: args,
    );

    final stdoutStr = result.stdout?.toString() ?? '';
    final stderrStr = result.stderr?.toString() ?? '';

    if (result.exitCode != 0) {
      if (wavPath != audioPath) {
        try {
          await AudioConverter.cleanupConvertedFile(wavPath);
        } catch (_) {}
      }
      // 0xC0000135 / 0xC000007B: loader Windows chết TRƯỚC chương trình ⇒
      // stderr rỗng. Báo đúng file thiếu thay vì "exit -1073741515".
      if (Platform.isWindows && isNativeLoadFailure(result.exitCode)) {
        throw StateError(
          describeDllLoadFailure(
            probe: probe,
            binaryDir: location.binaryDir,
            exitCode: result.exitCode,
            machineMissing: WhisperCliLocator.missingMachineDlls(probe),
          ),
        );
      }
      throw StateError(
        'whisper-cli thất bại (${Platform.isWindows ? describeWindowsExitCode(result.exitCode) : 'exit ${result.exitCode}'}):\n'
        'BINARY: ${location.binaryPath}\n'
        'ARGS: ${args.join(' ')}\n'
        'STDOUT: ${stdoutStr.trim().isEmpty ? '(rỗng)' : stdoutStr.trim()}\n'
        'STDERR: ${stderrStr.trim().isEmpty ? '(rỗng)' : stderrStr.trim()}\n'
        'Model: $modelPath (exists: true)\n'
        'WAV: $wavPath (exists: ${File(wavPath).existsSync()}, '
        'size: ${File(wavPath).existsSync() ? File(wavPath).lengthSync() : 0})\n'
        '${probe == null ? '' : 'Soi DLL: ${probe.summary}'}',
      );
    }

    // ── Đọc SRT (whisper.cpp có vài cách đặt tên đuôi) ────────────────────
    File? srtFile;
    for (final candidate in alternateSrtPaths(outBase, wavPath)) {
      final f = File(candidate);
      if (await f.exists()) {
        srtFile = f;
        break;
      }
    }
    if (srtFile == null) {
      if (wavPath != audioPath) {
        try {
          await AudioConverter.cleanupConvertedFile(wavPath);
        } catch (_) {}
      }
      throw StateError(
        'whisper-cli không tạo file SRT (${srtPathFor(outBase)}).\n'
        'STDOUT: ${stdoutStr.trim().isEmpty ? '(rỗng)' : stdoutStr.trim()}\n'
        'STDERR: ${stderrStr.trim().isEmpty ? '(rỗng)' : stderrStr.trim()}',
      );
    }

    final segments =
        _parseSrt(await srtFile.readAsString(), audioFingerprint: audioFingerprint);
    try {
      await srtFile.delete();
    } catch (_) {}
    if (wavPath != audioPath) {
      try {
        await AudioConverter.cleanupConvertedFile(wavPath);
      } catch (_) {}
    }

    sw.stop();
    return SttResult(
      fullText: segments.map((s) => s.text).join(' ').trim(),
      segments: segments,
      engineUsed: SttEngineType.whisper,
      language: language,
      processingTime: sw.elapsed,
      audioFingerprint: audioFingerprint,
      hasWordTimestamps: false,
    );
  }

  /// Chạy tiến trình whisper-cli với `PATH` đã gộp thư mục DLL (bộ chạy do app
  /// cài có DLL nằm ngoài thư mục .exe trên một số bản đóng gói).
  static Future<ProcessResult> _runWhisperCliProcess({
    required WhisperCliLocation location,
    required List<String> args,
  }) async {
    try {
      return await Process.run(
        location.binaryPath,
        args,
        stdoutEncoding: systemEncoding,
        stderrEncoding: systemEncoding,
        environment: Platform.isWindows ? location.childEnvironment : null,
        includeParentEnvironment: true,
      );
    } on ProcessException catch (e) {
      throw StateError(
        'Không chạy được ${location.binaryPath}: ${e.message}\n'
        'Chi tiết: $e\n'
        '${describeDllLoadFailure(probe: location.probe, binaryDir: location.binaryDir, exitCode: kStatusDllNotFound, machineMissing: WhisperCliLocator.missingMachineDlls(location.probe))}',
      );
    }
  }

  /// Parse nội dung SRT → List<SttSegment>.
  static List<SttSegment> _parseSrt(
    String srt, {
    required String audioFingerprint,
  }) {
    final segments = <SttSegment>[];
    final blocks = srt.trim().split(RegExp(r'\n\s*\n'));

    var id = 0;
    for (final block in blocks) {
      final lines = block
          .split('\n')
          .map((l) => l.trim())
          .where((l) => l.isNotEmpty)
          .toList();
      if (lines.length < 2) continue;

      // Dòng [HH:MM:SS,mmm --> HH:MM:SS,mmm]
      final timeMatch = RegExp(
              r'(\d+):(\d{2}):(\d{2}),(\d{3})\s*-->\s*'
              r'(\d+):(\d{2}):(\d{2}),(\d{3})')
          .firstMatch(lines[1]);
      if (timeMatch == null) continue;

      final text = lines.sublist(2).join(' ').trim();
      if (text.isEmpty) continue;

      final startSec = _srtTimeToSeconds(timeMatch, offset: 1);
      final endSec = _srtTimeToSeconds(timeMatch, offset: 5);
      final startMs = (startSec * 1000).round();

      segments.add(SttSegment(
        id: id++,
        uid: ContentId.segmentUid(
          audioFingerprint: audioFingerprint,
          startMs: startMs,
          text: text,
        ),
        startSeconds: startSec,
        endSeconds: endSec,
        text: text,
        words: const [],
        avgConfidence: 1.0,
      ));
    }
    return segments;
  }

  static double _srtTimeToSeconds(RegExpMatch m, {required int offset}) {
    final h = int.parse(m.group(offset)!);
    final mi = int.parse(m.group(offset + 1)!);
    final s = int.parse(m.group(offset + 2)!);
    final ms = int.parse(m.group(offset + 3)!);
    return (h * 3600) + (mi * 60) + s + (ms / 1000.0);
  }

  static int _buildAndRunWhisper({
    required _WhisperLib lib,
    required ffi.Pointer<WhisperContext> ctx,
    required String language,
    required bool wordTimestamps,
    required Float32List pcmSamples,
  }) {
    final paramsPtr = calloc<WhisperFullParams>();
    final langPinner = _LanguagePinner();
    try {
      final defaults = lib.whisperFullDefaultParams!(0);
      // Copy TOÀN BỘ struct từ defaults (gồm cả các trường mới: callbacks,
      // grammar, VAD...) để layout ABI khớp 100% với C struct.
      paramsPtr.ref = defaults;

      paramsPtr.ref
        ..translate = false
        ..no_context = true
        ..no_timestamps = false
        ..single_segment = false
        ..token_timestamps = wordTimestamps;

      final langCode = WhisperLanguage.code(language);
      paramsPtr.ref.language = langPinner.pin(langCode);

      final nSamples = pcmSamples.length;
      final samplesPtr = calloc<ffi.Float>(nSamples);
      try {
        samplesPtr.asTypedList(nSamples).setAll(0, pcmSamples);
        return lib.whisperFull!(ctx, paramsPtr.ref, samplesPtr, nSamples);
      } finally {
        calloc.free(samplesPtr);
      }
    } finally {
      calloc.free(paramsPtr);
      langPinner.dispose();
    }
  }

  /// Cố gắng nạp thư viện Whisper cho FFI. Trả về `null` nếu không nạp được
  /// hoặc DLL không export C API (khi đó đi đường CLI).
  ///
  /// WHISPER-CLI-WIN-001 (audit 1.29.0-Beta): DLL phải được mở bằng ĐƯỜNG DẪN
  /// TUYỆT ĐỐI. `DynamicLibrary.open('whisper.dll')` chỉ dò theo thư mục app +
  /// PATH của Windows — bộ chạy app tự cài nằm ở `documents/whisper_runtime`
  /// nên trước đây FFI luôn trượt rồi rơi xuống CLI (và CLI lại thiếu DLL).
  /// Nay dùng chung [WhisperCliLocator] để biết thư mục chứa DLL.
  ///
  /// Điều kiện thứ hai: đường FFI cần PCM Float32 trong RAM. Chừng nào
  /// `whisperPcmLoader` còn `null` (bản này chưa nối bộ đọc WAV) thì caller
  /// không gọi hàm này — tránh `whisper_full` với 0 mẫu (exit -3, đúng lỗi
  /// PSRC-198 trước đây).
  static _WhisperLib? _tryLoadWhisperLib() {
    final names = Platform.isWindows
        ? const <String>['whisper.dll', 'libwhisper.dll']
        : const <String>['libwhisper.so', 'libwhisper.dylib'];

    final dirs = <String>[];
    try {
      final location = WhisperCliLocator.resolve();
      if (location.found) dirs.add(location.binaryDir);
      dirs.addAll(location.dllDirs);
    } catch (_) {}

    Object? lastError;
    for (final dir in dirs) {
      for (final name in names) {
        final full = path.join(dir, name);
        if (!File(full).existsSync()) continue;
        final lib = _openWhisperLib(full);
        if (lib != null) return lib;
      }
    }

    for (final name in names) {
      try {
        final dylib = ffi.DynamicLibrary.open(name);
        final lib = _WhisperLib(dylib);
        if (lib.whisperFree != null && lib.whisperFull != null) {
          debugPrint('[Whisper] FFI nạp được $name từ PATH');
          return lib;
        }
      } catch (e) {
        lastError = e;
      }
    }

    debugPrint(
      'ℹ️ Whisper FFI không nạp được thư viện ${names.join(', ')}'
      '${dirs.isEmpty ? '' : ' trong ${dirs.join(', ')}'}'
      '${lastError == null ? '' : ': $lastError'} → dùng CLI.',
    );
    return null;
  }

  static _WhisperLib? _openWhisperLib(String fullPath) {
    try {
      final dylib = ffi.DynamicLibrary.open(fullPath);
      final lib = _WhisperLib(dylib);
      // DLL mở được nhưng thiếu symbol ⇒ build KHÔNG phải WHISPER_SHARED
      // (WHISPER_API rỗng nên không export whisper_*). Chỉ dùng khi có API.
      if (lib.whisperFree == null || lib.whisperFull == null) {
        debugPrint(
          '[Whisper] $fullPath không export whisper_* '
          '(build thiếu -DWHISPER_SHARED) → CLI.',
        );
        return null;
      }
      debugPrint('[Whisper] FFI nạp được DLL: $fullPath');
      return lib;
    } catch (e) {
      debugPrint('[Whisper] FFI mở $fullPath thất bại: $e');
      return null;
    }
  }

  static ffi.Pointer<WhisperContext> _initWhisperContext(
      _WhisperLib lib, String modelPath) {
    final modelPathC = modelPath.toNativeUtf8(allocator: calloc);
    try {
      final pathC = modelPathC.cast<ffi.Char>();

      // Ưu tiên API mới: whisper_init_from_file_with_params. Đây là entry
      // point chính thức trong whisper.h — tránh lỗi "undefined symbol:
      // whisper_init_from_file" khi build mới đã bỏ deprecated symbol.
      if (lib.whisperContextDefaultParams != null &&
          lib.whisperInitFromFileWithParams != null) {
        final cparams = lib.whisperContextDefaultParams!();
        return lib.whisperInitFromFileWithParams!(pathC, cparams);
      }

      // Fallback: API deprecated cho DLL cũ.
      if (lib.whisperInitFromFile != null) {
        return lib.whisperInitFromFile!(pathC);
      }

      throw StateError(
        'Whisper library không export được symbol khởi tạo model nào '
        '(cả whisper_init_from_file_with_params lẫn whisper_init_from_file). '
        'Hãy cập nhật whisper.dll.',
      );
    } finally {
      calloc.free(modelPathC);
    }
  }

  static void _freeWhisperContext(
          _WhisperLib lib, ffi.Pointer<WhisperContext> ctx) =>
      lib.whisperFree!(ctx);

  static List<SttSegment> _parseWhisperSegments({
    required _WhisperLib lib,
    required ffi.Pointer<WhisperContext> ctx,
    required String fingerprint,
    required bool wordTimestamps,
  }) {
    final nSegments = lib.whisperFullNSegments!(ctx);
    final segments = <SttSegment>[];
    for (var i = 0; i < nSegments; i++) {
      final textPtr = lib.whisperFullGetSegmentText!(ctx, i);
      if (textPtr == ffi.nullptr) continue;
      final rawText = textPtr.cast<Utf8>().toDartString().trim();
      segments.add(SttSegment(
          id: i,
          uid: '',
          startSeconds: 0,
          endSeconds: 0,
          text: rawText,
          words: [],
          avgConfidence: 0.9));
    }
    return segments;
  }
}

/// Bộ đọc WAV → PCM Float32 cho đường FFI.
///
/// `null` (mặc định) = CHƯA có bộ đọc ⇒ engine đi thẳng đường CLI của
/// whisper.cpp. Giữ điểm nối này thay vì stub trả `[]`: gọi `whisper_full`
/// với 0 mẫu khiến whisper.cpp trả -3 và người dùng nhận lỗi khó hiểu
/// (WHISPER-CLI-WIN-001 / PSRC-198).
typedef WhisperPcmLoader = Future<List<double>> Function(String wavPath);

/// Điểm nối ĐỔI ĐƯỢC (mặc định `null` = không dùng FFI).
///
/// App bơm bộ đọc WAV thật vào đây; để `null` thì engine đi đường CLI — an
/// toàn hơn hẳn so với stub trả `[]` (xem ghi chú ở `_transcribeCore`).
WhisperPcmLoader? whisperPcmLoader;

/// Đăng ký bộ đọc PCM (dùng trong test và khi app đã có bộ giải mã WAV).
void registerWhisperPcmLoader(WhisperPcmLoader? loader) =>
    whisperPcmLoader = loader;

