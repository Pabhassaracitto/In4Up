import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import 'package:in4up/features/cabin/models/cabin_session.dart';
import 'package:in4up/features/cabin/services/cabin_session_store.dart';
import 'package:in4up/features/cabin/services/cabin_wav_writer.dart';

/// CABIN-SAVE-001 — ghi một phiên Cabin đang chạy: WAV (tee từ luồng PCM mà
/// Zipformer đang dùng — KHÔNG mở micro lần 2) + journal câu đã chốt.
///
/// Mọi thứ ghi dần xuống đĩa để app bị tắt ngang vẫn khôi phục được
/// ([CabinSessionStore.recoverInterrupted]).
class CabinSessionRecorder {
  CabinSessionRecorder._(this._session, this._wav, this._journal) {
    _wav?.onFailure = _markStorageFailure;
    final journal = _journal;
    if (journal != null) unawaited(journal.done.then<void>((_) {},
        onError: (Object _, StackTrace __) {
          _journalFailed = true;
          _markStorageFailure();
        }));
  }

  CabinSession _session;
  CabinWavWriter? _wav;
  IOSink? _journal;
  Future<void> _journalWork = Future<void>.value();
  final Stopwatch _clock = Stopwatch();
  final List<CabinTranscriptEntry> _entries = [];
  Timer? _flushTimer;
  bool _finished = false;
  bool _journalFailed = false;
  void Function()? _onStorageFailure;

  bool get storageIncomplete => _session.storageIncomplete;
  set onStorageFailure(void Function()? callback) {
    _onStorageFailure = callback;
    if (storageIncomplete) callback?.call();
  }

  void _markStorageFailure() {
    if (storageIncomplete) return;
    _session = _session.copyWith(storageIncomplete: true);
    _onStorageFailure?.call();
  }

  CabinSession get session => _session;
  bool get hasAudio => _wav != null && !_wav!.failed;
  List<CabinTranscriptEntry> get entries => List.unmodifiable(_entries);

  /// Vị trí hiện tại trong phiên. Có audio ⇒ tính theo số byte đã ghi (khớp
  /// tuyệt đối với file WAV, tự "dừng" khi pause vì mic tắt); không audio ⇒
  /// đồng hồ có pause.
  Duration get elapsed => _wav?.duration ?? _clock.elapsed;

  static Future<CabinSessionRecorder> begin({
    required String sourceLang,
    required String targetLang,
    required String engine,
    required bool recordAudio,
    CabinTextMode textMode = CabinTextMode.bilingual,
    Future<CabinWavWriter> Function(String path)? openAudio,
    IOSink Function(String path)? openJournal,
  }) async {
    final store = CabinSessionStore.instance;
    final now = DateTime.now();
    final dir = await store.createSessionDir(now);
    final id = dir.path.split(RegExp(r'[\\/]')).last;
    var session = CabinSession(
      id: id,
      dirPath: dir.path,
      title: _defaultTitle(now, sourceLang, targetLang),
      createdAt: now,
      sourceLang: sourceLang,
      targetLang: targetLang,
      engine: engine,
      status: CabinSessionStatus.recording,
      hasAudio: recordAudio,
      textMode: textMode,
    );
    CabinWavWriter? wav;
    if (recordAudio) {
      try {
        wav = await (openAudio ?? CabinWavWriter.open)(session.audioPath);
      } catch (e) {
        debugPrint('⚠️ CabinSessionRecorder: cannot open audio storage');
        session = session.copyWith(hasAudio: false, storageIncomplete: true);
      }
    }
    IOSink? journal;
    try {
      journal = openJournal?.call(session.journalPath) ??
          File(session.journalPath).openWrite(mode: FileMode.append);
      final r = CabinSessionRecorder._(session, wav, journal);
      await journal.flush();
      if (r._journalFailed) throw const FileSystemException('Cannot open Cabin journal');
      await store.writeMeta(r._session);
      r._flushTimer = Timer.periodic(const Duration(seconds: 5), (_) {
        unawaited(r._wav?.flush());
        r._enqueueJournal(() async => r._journal?.flush());
      });
      return r;
    } catch (_) {
      try { await wav?.close(); } catch (_) {}
      try { await journal?.close(); } catch (_) {}
      // Keep any partial files for recovery/explicit disposal, never sweep
      // unrelated sessions while handling a low-storage failure.
      rethrow;
    }
  }

  static String _defaultTitle(DateTime t, String src, String tgt) {
    String two(int v) => v.toString().padLeft(2, '0');
    return 'Cabin ${src.toUpperCase()}→${tgt.toUpperCase()} '
        '${two(t.day)}/${two(t.month)} ${two(t.hour)}:${two(t.minute)}';
  }

  /// Tee luồng PCM: mỗi chunk được ghi vào WAV rồi chuyển nguyên cho ASR.
  Stream<Uint8List> tapPcm(Stream<Uint8List> pcm) {
    final wav = _wav;
    if (wav == null) return pcm;
    return pcm.map((chunk) {
      if (!_finished) wav.add(chunk);
      return chunk;
    });
  }

  void resumeClock() {
    if (!_finished) _clock.start();
  }

  void pauseClock() => _clock.stop();

  void addEntry(CabinTranscriptEntry e) {
    if (_finished) return;
    _entries.add(e);
    _enqueueJournal(() async => _journal?.writeln(jsonEncode(e.toJson())));
  }

  // IOSink rejects writes while an asynchronous flush is in progress. Serialize
  // writes and flushes so rapid edits and the periodic flush cannot race.
  void _enqueueJournal(Future<void> Function() action) {
    _journalWork = _journalWork.then((_) async {
      if (!_journalFailed) await action();
    }).catchError((Object _) {
      _journalFailed = true;
      _markStorageFailure();
    });
  }

  /// Record the mutation in the same append-only journal as recognized text.
  bool mutateEntry(String id, {String? sourceText, String? translatedText, bool delete = false}) {
    if (_finished) return false;
    final index = _entries.indexWhere((entry) => entry.id == id);
    if (index < 0) return false;
    final old = _entries[index];
    if (delete) {
      _entries.removeAt(index);
    } else {
      _entries[index] = CabinTranscriptEntry(
        id: old.id,
        offset: old.offset,
        endOffset: old.endOffset,
        sourceLang: old.sourceLang,
        targetLang: old.targetLang,
        sourceText: sourceText ?? old.sourceText,
        translatedText: translatedText ?? old.translatedText,
      );
    }
    final event = jsonEncode({
      'op': delete ? 'delete' : 'edit',
      'id': id,
      if (!delete) 'src': sourceText,
      if (!delete) 'tgt': translatedText,
    });
    _enqueueJournal(() async {
      _journal?.writeln(event);
      await _journal?.flush();
    });
    return true;
  }

  /// Kết thúc ghi: đóng WAV (vá header), đóng journal, viết LRC/TXT tạm theo
  /// chế độ mặc định, chuyển trạng thái `unsaved` (chờ user quyết định).
  /// Phiên rỗng bị xoá luôn và trả về `null`.
  Future<CabinSession?> finish() async {
    if (_finished) return null;
    _finished = true;
    _flushTimer?.cancel();
    _clock.stop();
    try {
      await _wav?.close();
    } catch (_) { _markStorageFailure(); }
    final duration = elapsed; // WAV close repairs from actual disk length.
    try {
      await _journalWork;
      if (!_journalFailed) await _journal?.flush();
    } catch (_) { _markStorageFailure(); }
    finally {
      try { await _journal?.close(); } catch (_) { _markStorageFailure(); }
    }
    _journal = null;

    final store = CabinSessionStore.instance;
    _session = _session.copyWith(
      status: CabinSessionStatus.unsaved,
      duration: duration,
      entryCount: _entries.length,
    );
    if (_session.isEmpty && !storageIncomplete) {
      try {
        await store.delete(_session);
        return null;
      } catch (e) {
        // Keep a discoverable unsaved session instead of claiming cleanup
        // succeeded when its files could not be removed.
        debugPrint('⚠️ CabinSessionRecorder delete: $e');
        try { await store.writeMeta(_session); } catch (_) {}
        return _session;
      }
    }
    try {
      await store.writeTranscripts(_session, _entries, _session.textMode);
      await store.writeMeta(_session);
    } catch (e) {
      _markStorageFailure();
      try { await store.writeMeta(_session); } catch (_) {}
      debugPrint('⚠️ CabinSessionRecorder: storage incomplete');
    }
    return _session;
  }
}
