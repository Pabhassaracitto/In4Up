// CABIN-SESSION-RESET-001 (THƯ-48) — Cabin bắt đầu phiên mới không lẫn chữ
// phiên cũ.
//
// Máy không có Flutter SDK ⇒ không chạy được device QA (mic/STT Android). Theo
// thông lệ của repo (xem cabin_audio_completeness_test.dart,
// cabin_direction_snapshot_test.dart) bộ test gồm 3 tầng:
//   1. logic THUẦN (CabinSessionGate, CabinNewSessionFlow, CabinSharedTask) —
//      hành vi thật, chạy thật, không cần thiết bị;
//   2. INTEGRATION thật với `CabinSessionRecorder` + `CabinSessionStore` qua
//      `debugRootOverride` (thư mục temp) — chứng minh journal phiên A không bị
//      record/trễ ghi vào;
//   3. SOURCE-SCAN pin thứ tự guard trong service/UI — KHÔNG thay được nghiệm
//      thu trên máy thật.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/cabin/models/cabin_session.dart';
import 'package:in4up/features/cabin/services/cabin_new_session_flow.dart';
import 'package:in4up/features/cabin/services/cabin_session_gate.dart';
import 'package:in4up/features/cabin/services/cabin_session_recorder.dart';
import 'package:in4up/features/cabin/services/cabin_session_store.dart';

const _servicePath = 'lib/features/cabin/services/stts_cabin_service.dart';
const _screenPath = 'lib/features/cabin/screens/live_cabin_screen.dart';
const _sheetPath = 'lib/features/cabin/widgets/cabin_save_sheet.dart';
const _flowPath =
    'lib/features/cabin/services/cabin_new_session_flow.dart';

String get _service => File(_servicePath).readAsStringSync();
String get _screen => File(_screenPath).readAsStringSync();
String get _sheet => File(_sheetPath).readAsStringSync();
String get _flow => File(_flowPath).readAsStringSync();

/// Cắt thân một hàm để pin thứ tự lời gọi bên trong.
String _body(String source, String startMarker, String endMarker) {
  final start = source.indexOf(startMarker);
  expect(start, greaterThanOrEqualTo(0), reason: 'not found: $startMarker');
  final end = source.indexOf(endMarker, start);
  expect(end, greaterThan(start), reason: 'not found: $endMarker');
  return source.substring(start, end);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CabinSessionGate — phân định phiên (logic thuần)', () {
    test('phiên mới thật sự ⇒ báo dọn màn hình và tăng số phiên', () {
      final gate = CabinSessionGate();
      expect(gate.generation, 0);
      expect(gate.beginSession(resuming: false), isTrue);
      expect(gate.generation, 1);
    });

    test('tiếp tục sau tạm dừng ⇒ GIỮ số phiên, không dọn chữ', () {
      final gate = CabinSessionGate();
      gate.beginSession(resuming: false); // phiên A
      final before = gate.generation;
      expect(gate.beginSession(resuming: true), isFalse); // pause → resume
      expect(gate.generation, before);
    });

    test('callback phiên A bị từ chối sau khi mở phiên B', () {
      final gate = CabinSessionGate();
      gate.beginSession(resuming: false); // A
      final generationA = gate.generation;
      expect(gate.isCurrent(generationA), isTrue);

      gate.endSession(); // Stop (sau flush + drain)
      gate.beginSession(resuming: false); // B

      expect(gate.generation, isNot(generationA));
      expect(gate.isCurrent(generationA), isFalse,
          reason: 'bản dịch/timer của A phải tự hủy, không chen vào B');
    });

    test('stop rồi resume không tạo phiên mới (recorder còn mở)', () {
      final gate = CabinSessionGate();
      gate.beginSession(resuming: false); // A
      final generationA = gate.generation;
      gate.beginSession(resuming: true); // pause → resume, cùng phiên
      expect(gate.isCurrent(generationA), isTrue);
    });
  });

  group('CabinNewSessionFlow — hợp đồng dọn màn hình (HUB mục 1+2)', () {
    const backed = true;
    const unbacked = false;

    test('Hủy ⇒ abort, không dừng không xóa', () {
      expect(
        CabinNewSessionFlow.decide(
          choice: CabinNewSessionChoice.cancel,
          hasVisibleContent: true,
          outcome: CabinSaveOutcome.saved,
          captionsBackedOnDisk: backed,
        ),
        CabinNewSessionAction.abort,
      );
    });

    test('màn hình trống ⇒ proceed thẳng (không hỏi, không mất gì)', () {
      for (final outcome in CabinSaveOutcome.values) {
        expect(
          CabinNewSessionFlow.decide(
            choice: CabinNewSessionChoice.startNow,
            hasVisibleContent: false,
            outcome: outcome,
            captionsBackedOnDisk: unbacked,
          ),
          CabinNewSessionAction.proceed,
          reason: '$outcome',
        );
      }
    });

    test('lưu THẤT BẠI ⇒ keepContent: không xóa, không start, còn lưu lại được', () {
      for (final choice in [
        CabinNewSessionChoice.startNow,
        CabinNewSessionChoice.saveFirst,
      ]) {
        expect(
          CabinNewSessionFlow.decide(
            choice: choice,
            hasVisibleContent: true,
            outcome: CabinSaveOutcome.failed,
            captionsBackedOnDisk: backed,
          ),
          CabinNewSessionAction.keepContent,
          reason: '$choice',
        );
      }
    });

    test('sheet đóng mà chưa lưu + bấm "Lưu trước" ⇒ keepContent', () {
      expect(
        CabinNewSessionFlow.decide(
          choice: CabinNewSessionChoice.saveFirst,
          hasVisibleContent: true,
          outcome: CabinSaveOutcome.keptUnsaved,
          captionsBackedOnDisk: backed,
        ),
        CabinNewSessionAction.keepContent,
      );
      // Nhưng "Bắt đầu ngay" thì được: phiên vẫn còn trên đĩa (Thư viện).
      expect(
        CabinNewSessionFlow.decide(
          choice: CabinNewSessionChoice.startNow,
          hasVisibleContent: true,
          outcome: CabinSaveOutcome.keptUnsaved,
          captionsBackedOnDisk: backed,
        ),
        CabinNewSessionAction.proceed,
      );
    });

    test('đã lưu / vừa Bỏ phiên (ý người dùng) ⇒ proceed', () {
      for (final outcome in [
        CabinSaveOutcome.saved,
        CabinSaveOutcome.discarded,
      ]) {
        for (final choice in CabinNewSessionChoice.values) {
          if (choice == CabinNewSessionChoice.cancel) continue;
          expect(
            CabinNewSessionFlow.decide(
              choice: choice,
              hasVisibleContent: true,
              outcome: outcome,
              captionsBackedOnDisk: backed,
            ),
            CabinNewSessionAction.proceed,
            reason: '$choice/$outcome',
          );
        }
      }
    });

    test('KHÔNG có bản lưu và caption chưa ra đĩa ⇒ giữ chữ (hứa hộ = lỗi)', () {
      expect(
        CabinNewSessionFlow.decide(
          choice: CabinNewSessionChoice.startNow,
          hasVisibleContent: true,
          outcome: CabinSaveOutcome.none,
          captionsBackedOnDisk: unbacked,
        ),
        CabinNewSessionAction.keepContent,
        reason: 'đây là trường hợp storage fail/chỉ text: dọn là mất bản duy nhất',
      );
      // Cùng hoàn cảnh nhưng service xác nhận journal đã có ⇒ an toàn.
      expect(
        CabinNewSessionFlow.decide(
          choice: CabinNewSessionChoice.startNow,
          hasVisibleContent: true,
          outcome: CabinSaveOutcome.none,
          captionsBackedOnDisk: backed,
        ),
        CabinNewSessionAction.proceed,
      );
    });
  });

  group('CabinSharedTask — bấm đúp & gọi đồng thời (HUB mục 1+3)', () {
    test('hai lần bấm «Phiên mới» chỉ chạy MỘT luồng, cùng kết quả', () async {
      var runs = 0;
      final gate = CompleterHandoff();
      final task = CabinSharedTask<bool>();
      Future<bool> work() async {
        runs++;
        await gate.done;
        return true;
      }

      final first = task.runOnce(work);
      final second = task.runOnce(work);
      expect(task.isRunning, isTrue);
      expect(runs, 1, reason: 'double tap phải nhập chung, không chạy hai lần');
      // Pin chính hợp đồng khởi động đồng bộ (đây là chỗ round 2 trượt CI).
      expect(_flow, contains('operation = body();'));
      expect(_flow, isNot(contains('Future<T>(() async {')));
      gate.release();
      expect(await first, isTrue);
      expect(await second, isTrue);
      expect(runs, 1);
      expect(task.isRunning, isFalse);
    });

    test('sau khi xong thì lượt bấm sau chạy thật (không khóa vĩnh viễn)', () async {
      var runs = 0;
      final task = CabinSharedTask<int>();
      expect(await task.runOnce(() async => ++runs), 1);
      expect(task.isRunning, isFalse);
      expect(await task.runOnce(() async => ++runs), 2);
    });

    test('lỗi báo cho MỌI caller và luồng sau vẫn chạy được', () async {
      final task = CabinSharedTask<int>();
      final one = task.runOnce(() async => throw StateError('disk'));
      final two = task.runOnce(() async => 99);
      await expectLater(one, throwsStateError);
      await expectLater(two, throwsStateError);
      expect(task.isRunning, isFalse,
          reason: 'future lỗi mà còn kẹt ⇒ nút «Phiên mới» chết hẳn');
      expect(await task.runOnce(() async => 7), 7);
    });
  });

  group('Journal thật — bản dịch trễ không ghi sang phiên khác (HUB mục 3)', () {
    late Directory root;
    late CabinSessionStore store;

    setUp(() {
      root = Directory.systemTemp.createTempSync('cabin_session_reset_');
      store = CabinSessionStore.instance..debugRootOverride = root.path;
    });
    tearDown(() {
      store.debugRootOverride = null;
      if (root.existsSync()) root.deleteSync(recursive: true);
    });

    test('recorder đã finish() từ chối entry trễ ⇒ journal A không đổi', () async {
      final a = await CabinSessionRecorder.begin(
        sourceLang: 'vi',
        targetLang: 'en',
        engine: 'test',
        recordAudio: false,
      );
      a.addEntry(const CabinTranscriptEntry(
        id: 'a1', offset: Duration.zero, sourceText: 'câu một',
        translatedText: 'first', sourceLang: 'vi', targetLang: 'en',
      ));
      final sessionA = (await a.finish())!;
      final journal = File(sessionA.journalPath);
      final bytesBefore = await journal.readAsBytes();

      // Đây đúng là "callback trễ": câu của A về sau khi A đã đóng.
      a.addEntry(const CabinTranscriptEntry(
        id: 'a2', offset: Duration(seconds: 3), sourceText: 'muộn',
        translatedText: 'late', sourceLang: 'vi', targetLang: 'en',
      ));
      expect(await journal.readAsBytes(), bytesBefore,
          reason: 'journal của phiên đã đóng không được lớn thêm');
      expect((await store.loadEntries(sessionA)).map((e) => e.id), ['a1']);
    });

    test('A→B: entry của B nằm ở file của B, file A nguyên vẹn', () async {
      final gate = CabinSessionGate();
      gate.beginSession(resuming: false); // A
      final genA = gate.generation;

      final a = await CabinSessionRecorder.begin(
        sourceLang: 'vi', targetLang: 'en', engine: 'test', recordAudio: false,
      );
      a.addEntry(const CabinTranscriptEntry(
        id: 'a1', offset: Duration.zero, sourceText: 'phiên a',
        translatedText: 'session a', sourceLang: 'vi', targetLang: 'en',
      ));
      final sessionA = (await a.finish())!;
      gate.endSession(); // Stop (sau flush + drain)
      gate.beginSession(resuming: false); // B
      final b = await CabinSessionRecorder.begin(
        sourceLang: 'vi', targetLang: 'en', engine: 'test', recordAudio: false,
      );
      expect(gate.isCurrent(genA), isFalse,
          reason: 'callback cũ phải bị chặn trước khi ghi vào recorder nào đó');

      // Callback MUỐN ghi vào A sau khi A đã đóng (guard service chặn, và tầng
      // lưu trữ cũng phải tự chặn — test này chứng minh cả hai lớp).
      a.addEntry(const CabinTranscriptEntry(
        id: 'a2', offset: Duration(seconds: 5), sourceText: 'trễ',
        translatedText: 'late', sourceLang: 'vi', targetLang: 'en',
      ));
      b.addEntry(const CabinTranscriptEntry(
        id: 'b1', offset: Duration.zero, sourceText: 'phiên b',
        translatedText: 'session b', sourceLang: 'vi', targetLang: 'en',
      ));
      final sessionB = (await b.finish())!;

      expect((await store.loadEntries(sessionA)).map((e) => e.id), ['a1']);
      expect((await store.loadEntries(sessionB)).map((e) => e.id), ['b1']);
      expect(sessionB.id, isNot(sessionA.id));
    });
  });

  group('SttsCabinService — ranh giới phiên (source-scan)', () {
    test('start mới chỉ dọn SAU khi phiên chắc chắn mở được', () {
      final early = _body(_service, 'Future<bool> _startCabin({',
          '// 1. Check microphone permission');
      expect(early, contains('_sessions.beginSession(resuming: _recorder != null)'),
          reason: 'resume = recorder còn mở ⇒ không được xóa chữ');
      expect(early, isNot(contains('_resetVisibleCaptions();')),
          reason: 'HUB mục 2: thiếu quyền / start lỗi ⇒ phải còn nguyên nội dung');

      final late = _body(_service, '    await _ensureSession();',
          '// 2. Chạy theo engine được chọn');
      expect(late, contains('if (freshSession) _resetVisibleCaptions();'));
      expect(late.indexOf('if (!current()) { await _endSession(); return false; }'),
          lessThan(late.indexOf('if (freshSession) _resetVisibleCaptions();')),
          reason: 'dọn sau khi biết phiên mở thành công');
    });

    test('UI dọn màn hình chỉ khi có bằng chứng trên đĩa', () {
      final init = _body(
          _screen,
          'WidgetsBinding.instance.addPostFrameCallback((_) async {',
          '@override\n  void dispose()');
      expect(init, contains('CABIN-SESSION-RESET-001'));
      expect(init, contains('!hadPending && !_service.isListening &&'));
      expect(init, contains('_service.visibleContentBacked'),
          reason: 'không được xóa bản chưa có journal khi quay lại màn');
      expect(init.indexOf('await _checkPendingSession();'),
          lessThan(init.indexOf('_service.clearHistory();')));
    });

    test('getter bằng chứng không hứa bừa', () {
      final getter = _body(_service, '  bool get visibleContentBacked =>', ';');
      expect(getter, contains('!_storageFailed'));
      expect(getter, contains('_history.isNotEmpty'));
      expect(getter, contains('_captionRecorders.containsKey(caption.id)'));
    });

    test('dọn hiển thị không đụng dữ liệu đã lưu', () {
      final body = _body(_service, 'void _resetVisibleCaptions() {', '}');
      expect(body, contains('_history.clear();'));
      expect(body, contains('_captionRecorders.clear();'),
          reason: 'giữ ánh xạ cũ ⇒ sửa caption phiên B ghi ngược vào journal A');
      expect(body, contains('_activeCaption = null;'));
      expect(body, contains('_deduper.reset();'));
      for (final forbidden in ['_recorder', '_pendingSession', 'delete', 'Store']) {
        expect(body, isNot(contains(forbidden)),
            reason: 'không được xóa recorder/phiên/bản ghi âm: $forbidden');
      }
    });

    test('stop đóng phiên SAU khi flush + drain (giữ CABIN-FLUSH-001)', () {
      final body = _body(_service, 'Future<void> stopCabin() async {',
          'Future<void> togglePause()');
      final drain = body.indexOf('await _drainPendingFinalizations();');
      final endSession = body.indexOf('_sessions.endSession();');
      expect(drain, greaterThanOrEqualTo(0));
      expect(endSession, greaterThan(drain),
          reason: 'bump sớm hơn sẽ nuốt câu cuối đang chờ dịch');
      expect(body.indexOf('await _flushActivePartialBeforeClose();'),
          lessThan(drain));
      expect(endSession, lessThan(body.indexOf('_state = CabinState.idle;')));
      expect(body,
          contains('if (partial != null && !partial.isFinal) _activeCaption = null;'),
          reason: 'caption tạm dở dang không được treo sang phiên mới');
      expect(body, isNot(contains('_history.clear()')),
          reason: 'stop không được xóa transcript (chỉ "Phiên mới" mới dọn)');
    });

    test('timer im lặng của phiên cũ tự hủy', () {
      final body = _body(_service, 'void _onLiveSttResult(SttResult sttResult) {',
          '/// CABIN-FLUSH-001');
      expect(body, contains('final int generation = _sessions.generation;'));
      final timer = body.indexOf('_silenceTimer = Timer(');
      expect(body.indexOf('final int generation = _sessions.generation;'),
          lessThan(timer));
      final guard =
          body.indexOf('if (!_sessions.isCurrent(generation)) return;', timer);
      expect(guard, greaterThan(timer),
          reason: 'timer 1.4s có thể nổ sau khi đã sang phiên mới');
      expect(body.indexOf('_trackFinalization(rawText);', guard), greaterThan(guard));
    });

    test('bản dịch về trễ không được ghi vào phiên mới', () {
      final body = _body(_service, 'Future<void> _finalizeCurrentChunk(',
          'String _mapToSttLocale(');
      expect(body, contains('required int generation,'));
      final submit = body.indexOf('await _translator.translateText(');
      final guard = body.indexOf('if (!_sessions.isCurrent(generation)) return;');
      expect(submit, greaterThanOrEqualTo(0));
      expect(guard, greaterThan(submit),
          reason: 'chặn ngay sau khi dịch về, trước mọi ghi đè');
      for (final write in [
        '_history.add(finalizedCaption);',
        '_captionRecorders[captionId] = recorder;',
        '_pushSystemCaption(finalizedCaption);',
      ]) {
        expect(guard, lessThan(body.indexOf(write)), reason: write);
      }
      final ttsDone = body.indexOf('await _tts.waitForCompletion();');
      expect(ttsDone, greaterThanOrEqualTo(0));
      expect(body.indexOf('if (!_sessions.isCurrent(generation)) return;', ttsDone),
          greaterThan(ttsDone),
          reason: 'TTS xong rồi cũng không được đụng _state của phiên mới');
    });

    test('_trackFinalization chụp số phiên trước mọi await', () {
      final body = _body(_service, 'void _trackFinalization(String text) {',
          'Future<void> _finalizeCurrentChunk(');
      final capture = body.indexOf('final int generation = _sessions.generation;');
      expect(capture, greaterThanOrEqualTo(0));
      expect(capture, lessThan(body.indexOf('_finalizeCurrentChunk(')));
      expect(body, contains('generation: generation'));
    });
  });

  group('LiveCabinScreen + save sheet — luồng «Phiên mới» (source-scan)', () {
    test('có nút riêng trên AppBar và cả menu ba chấm', () {
      expect(_screen, contains("tooltip: context.uiText('Phiên mới')"));
      expect(_screen, contains('Icons.note_add_rounded'));
      expect(_screen, contains('unawaited(_confirmStartNewSession())'));
      expect(_screen, contains('_CabinOverflowAction.newSession'));
      expect(_screen, contains("Text(menuContext.uiText('Phiên mới'))"));
    });

    test('coalesced qua CabinSharedTask, không cờ Bool thủ công', () {
      expect(_screen, contains('final CabinSharedTask<bool> _newSessionRun'));
      expect(_screen, contains('final CabinSharedTask<CabinSaveOutcome> _pendingRun'));
      expect(_screen, contains('_newSessionRun.runOnce(() async {'));
      expect(_screen, contains('_pendingRun.runOnce(() async {'));
      expect(_screen, isNot(contains('bool _handlingPending')));
    });

    test('quyết định đi qua flow thuần, bằng chứng đọc từ đĩa', () {
      final body = _body(_screen, 'Future<bool> _confirmStartNewSession()',
          '  Future<CabinSaveOutcome> _saveEvidenceFor(');
      expect(body, contains('final closing = _service.sessionRecorder?.session;'),
          reason: 'chụp định danh phiên TRƯỚC khi dừng');
      expect(body, contains('await _service.stopCabin();'));
      expect(body, contains('choice == CabinNewSessionChoice.saveFirst'));
      expect(body, contains('await _checkPendingSession();'));
      expect(body, contains('CabinNewSessionFlow.decide('));
      expect(body, contains('outcome: await _saveEvidenceFor(closing)'));
      expect(body, contains('if (decision == CabinNewSessionAction.abort) return false;'));
      expect(body, contains('if (decision == CabinNewSessionAction.keepContent) {'));
      expect(body, contains('final started = await _service.startCabin();'));
      expect(body, isNot(contains('_service.clearHistory();')),
          reason: 'service dọn sau khi phiên mở được — UI không xóa trước');
      expect(body, isNot(contains('CabinSessionStore.instance.delete')));
    });

    test('bằng chứng là store.list(), không phải lời hứa', () {
      final body = _body(_screen, 'Future<CabinSaveOutcome> _saveEvidenceFor(',
          '  Future<CabinNewSessionChoice?> _askNewSessionChoice()');
      expect(body, contains('CabinSessionStore.instance.list()'));
      expect(body, contains('CabinSessionStatus.saved'));
      expect(body, contains('CabinSessionStatus.unsaved'));
      expect(body, contains('CabinSaveOutcome.discarded'));
      expect(body, contains('CabinSaveOutcome.none'),
          reason: 'không đọc được đĩa ⇒ coi như chưa có bản lưu');
    });

    test('save sheet trả kết quả thật cho caller (HUB mục 1)', () {
      expect(_sheet, contains('Future<CabinSaveOutcome> handleFinishedCabinSession('));
      expect(_sheet, contains('showAppGlassModalSheet<CabinSaveOutcome>'));
      expect(_sheet, contains('return outcome ?? CabinSaveOutcome.keptUnsaved'),
          reason: 'sheet bị đóng đường khác ⇒ chưa lưu, không được hứa');
      expect(_sheet, contains('CabinSaveOutcome.discarded'));
      expect(_sheet, contains('outcome = saved == null ? CabinSaveOutcome.failed : CabinSaveOutcome.saved'));
    });

    test('dialog không hứa "không có gì bị xóa" một cách mù quáng', () {
      expect(_screen, contains('Bắt đầu phiên mới?'));
      expect(_screen, isNot(contains('không có gì bị xóa')),
          reason: 'câu cũ khẳng định tuyệt đối, HUB mục 2 bác bỏ');
      expect(_screen, contains('hãy chọn "Lưu trước"'));
      expect(_screen, contains("dialogContext.uiText('Hủy')"));
      expect(_screen, contains("dialogContext.uiText('Bắt đầu ngay')"));
      expect(_screen, contains("dialogContext.uiText('Lưu trước')"));
      expect(_screen, contains('Chưa lưu được — giữ nguyên nội dung trên màn hình.'));
    });
  });

  group('i18n — label mới đủ English + 7 locale ưu tiên', () {
    final english = jsonDecode(
            File('tool/legacy_ui_english_overrides.json').readAsStringSync())
        as Map<String, dynamic>;
    final pack = jsonDecode(
        File('tool/priority_native_pack.json').readAsStringSync())
        as Map<String, dynamic>;
    const labels = [
      'Phiên mới',
      'Bắt đầu phiên mới?',
      'Chữ trên màn hình sẽ được dọn. Nội dung đã lưu và bản ghi âm không bị xóa; nếu phiên chưa lưu, hãy chọn "Lưu trước".',
      'Bắt đầu ngay',
      'Lưu trước',
      'Chưa lưu được — giữ nguyên nội dung trên màn hình.',
      'Đã bắt đầu phiên mới',
    ];

    test('mọi label nằm trong màn hình và có bản dịch', () {
      final ui = _screen;
      for (final label in labels) {
        expect(ui, contains(label), reason: label);
        expect(english[label], isA<String>(), reason: label);
        final entry = pack[label];
        expect(entry, isA<Map<String, dynamic>>(), reason: label);
        for (final locale in ['en', 'hi', 'zh', 'zh_TW', 'si', 'my', 'th', 'ja']) {
          final value = (entry as Map<String, dynamic>)[locale];
          expect(value, isA<String>(), reason: '$label: $locale');
          expect((value as String).trim(), isNotEmpty, reason: '$label: $locale');
        }
      }
    });

    test('giá trị English khớp giữa UI, hai catalog và pack sinh', () {
      // Chuỗi English là khoá tra cứu runtime ⇒ phải giống hệt nhau ở mọi tầng,
      // không chỉ "có mặt".
      final generated =
          File('lib/core/language/generated_priority_native_pack.dart')
              .readAsStringSync();
      for (final label in labels) {
        final en = english[label];
        expect(en, isA<String>(), reason: label);
        expect((en as String).trim(), isNotEmpty, reason: label);
        expect((pack[label] as Map<String, dynamic>)['en'], en, reason: label);
        expect(generated, contains("'" + label + "': {\n    'en': '" + en + "'"),
            reason: 'pack sinh thiếu: $label');
      }
    });

    test('catalog không còn key cũ đã bỏ dùng', () {
      const stale = 'Chữ của phiên trước sẽ được dọn khỏi màn hình. Phiên chưa lưu vẫn còn trong "Phiên đã lưu" cùng bản ghi âm — không có gì bị xóa.';
      expect(pack.containsKey(stale), isFalse);
      expect(english.containsKey(stale), isFalse);
    });
  });
}

/// Cầu nối để test kiểm soát đúng lúc operation kết thúc.
class CompleterHandoff {
  final Completer<void> _completer = Completer<void>();
  Future<void> get done => _completer.future;
  void release() {
    if (!_completer.isCompleted) _completer.complete();
  }
}
