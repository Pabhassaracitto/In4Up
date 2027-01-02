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

    test('đã lưu xác nhận ⇒ proceed với mọi lựa chọn trừ Hủy', () {
      for (final choice in CabinNewSessionChoice.values) {
        if (choice == CabinNewSessionChoice.cancel) {
          expect(
            CabinNewSessionFlow.decide(
              choice: choice,
              hasVisibleContent: true,
              outcome: CabinSaveOutcome.saved,
              captionsBackedOnDisk: backed,
            ),
            CabinNewSessionAction.abort,
          );
          continue;
        }
        expect(
          CabinNewSessionFlow.decide(
            choice: choice,
            hasVisibleContent: true,
            outcome: CabinSaveOutcome.saved,
            captionsBackedOnDisk: backed,
          ),
          CabinNewSessionAction.proceed,
          reason: '$choice',
        );
      }
    });

    test('Bỏ phiên có chứng cứ: «Bắt đầu ngay» ⇒ proceed, «Lưu trước» ⇒ giữ chữ',
        () {
      // Round 4 (HUB mục 2): user chọn Lưu trước rồi lại Bỏ trong sheet là hai ý
      // định mâu thuẫn ⇒ chọn đường không mất dữ liệu.
      expect(
        CabinNewSessionFlow.decide(
          choice: CabinNewSessionChoice.startNow,
          hasVisibleContent: true,
          outcome: CabinSaveOutcome.discarded,
          captionsBackedOnDisk: backed,
        ),
        CabinNewSessionAction.proceed,
      );
      for (final backed in [true, false]) {
        expect(
          CabinNewSessionFlow.decide(
            choice: CabinNewSessionChoice.saveFirst,
            hasVisibleContent: true,
            outcome: CabinSaveOutcome.discarded,
            captionsBackedOnDisk: backed,
          ),
          CabinNewSessionAction.keepContent,
          reason: 'captionsBackedOnDisk: $backed',
        );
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

  group('CabinSaveEvidence — Bỏ phải CÓ CHỨNG CỨ theo đúng session '
      '(HUB round 4 mục 2)', () {
    CabinSaveOutcome ev({
      bool closing = true,
      required CabinDiskRecord disk,
      CabinSaveOutcome? proven,
      CabinSaveOutcome flow = CabinSaveOutcome.none,
      bool backed = false,
    }) =>
        CabinSaveEvidence.from(
          hasClosingSession: closing,
          disk: disk,
          provenPerSession: proven,
          flowOutcome: flow,
          captionsBackedOnDisk: backed,
        );

    test('đĩa KHÔNG có record + không có xác nhận Bỏ ⇒ none (bản cũ suy ra '
        'discarded là lỗi mất dữ liệu)', () {
      expect(
        ev(disk: CabinDiskRecord.absent),
        CabinSaveOutcome.none,
        reason: 'thiếu record có thể là chưa kịp ghi / save trả null / listener '
            'chạy sheet cho phiên khác',
      );
      // Và none + chưaBacking ⇒ decide GIỮ nội dung, kể cả «Lưu trước».
      expect(
        CabinNewSessionFlow.decide(
          choice: CabinNewSessionChoice.saveFirst,
          hasVisibleContent: true,
          outcome: ev(disk: CabinDiskRecord.absent),
          captionsBackedOnDisk: false,
        ),
        CabinNewSessionAction.keepContent,
      );
    });

    test('chỉ discarded/failed theo ĐÚNG id mới được tin', () {
      expect(
        ev(disk: CabinDiskRecord.absent, proven: CabinSaveOutcome.discarded),
        CabinSaveOutcome.discarded,
      );
      expect(
        ev(disk: CabinDiskRecord.absent, proven: CabinSaveOutcome.failed),
        CabinSaveOutcome.failed,
      );
      expect(
        ev(disk: CabinDiskRecord.absent, proven: CabinSaveOutcome.keptUnsaved),
        CabinSaveOutcome.none,
        reason: 'keptUnsaved không phải bằng chứng đã Bỏ',
      );
    });

    test('listener cạnh tranh: flow báo discarded cho PHIÊN KHÁC ⇒ không tin', () {
      expect(
        ev(
          disk: CabinDiskRecord.absent,
          proven: null, // _saveOutcomes không có id của phiên này
          flow: CabinSaveOutcome.discarded,
        ),
        CabinSaveOutcome.none,
        reason: 'chỉ fallback failed mới được mượn từ flow, discarded thì không',
      );
      expect(
        ev(disk: CabinDiskRecord.absent, flow: CabinSaveOutcome.failed),
        CabinSaveOutcome.failed,
        reason: 'lưu lỗi ⇒ thiên về giữ nội dung',
      );
    });

    test('không đọc được đĩa ⇒ không có bằng chứng', () {
      expect(
        ev(disk: CabinDiskRecord.unreadable),
        CabinSaveOutcome.none,
      );
      expect(
        ev(disk: CabinDiskRecord.unreadable,
            proven: CabinSaveOutcome.discarded),
        CabinSaveOutcome.discarded,
      );
      expect(
        ev(disk: CabinDiskRecord.notClosed),
        CabinSaveOutcome.none,
      );
    });

    test('record thật trên đĩa thắng', () {
      expect(ev(disk: CabinDiskRecord.saved, proven: CabinSaveOutcome.discarded),
          CabinSaveOutcome.saved);
      expect(ev(disk: CabinDiskRecord.stillUnsaved),
          CabinSaveOutcome.keptUnsaved);
    });

    test('chưa từng mở phiên ⇒ chỉ dọn khi caption đã nằm trên journal', () {
      expect(
          ev(closing: false, disk: CabinDiskRecord.absent, backed: true),
          CabinSaveOutcome.keptUnsaved);
      expect(
          ev(closing: false, disk: CabinDiskRecord.absent, backed: false),
          CabinSaveOutcome.none);
    });
  });

  group('CabinNewSessionRunner — hành vi luồng bằng service fake '
      '(HUB round 4 mục 1)', () {
    test('đang listening + HỦY ⇒ không stop, không lưu, không xin quyền, '
        'không start, state giữ nguyên', () async {
      final fake = _FlowFake(live: true, hasContent: true)
        ..choice = CabinNewSessionChoice.cancel;
      expect(await fake.run(), CabinNewSessionResult.aborted);
      expect(fake.calls, ['ask'],
          reason: 'bấm Hủy mà vẫn stopCabin() là giết phiên đang thu âm — '
              'chính là lỗi HUB chỉ ra ở round 4');
      expect(fake.state, 'listening', reason: 'state fake phải không đổi');
    });

    test('đóng dialog bằng back (null) ⇒ xử lý y hệt Hủy', () async {
      final fake = _FlowFake(live: true, hasContent: true)..choice = null;
      expect(await fake.run(), CabinNewSessionResult.aborted);
      expect(fake.calls, ['ask']);
      expect(fake.state, 'listening');
    });

    test('«Bắt đầu ngay» + đã lưu ⇒ đúng thứ tự stop → bằng chứng → quyền → start',
        () async {
      final fake = _FlowFake(live: true, hasContent: true)
        ..choice = CabinNewSessionChoice.startNow
        ..evidence = CabinSaveOutcome.saved;
      expect(await fake.run(), CabinNewSessionResult.started);
      expect(fake.calls, [
        'ask',
        'stop',
        'evidence:none',
        'permission',
        'start',
        'startedNotice',
      ]);
      expect(fake.state, 'new-session');
    });

    test('«Lưu trước» ⇒ chạy đúng luồng lưu hiện hữu TRƯỚC khi đọc bằng chứng',
        () async {
      final fake = _FlowFake(live: true, hasContent: true)
        ..choice = CabinNewSessionChoice.saveFirst
        ..flow = CabinSaveOutcome.saved
        ..evidence = CabinSaveOutcome.saved;
      expect(await fake.run(), CabinNewSessionResult.started);
      expect(fake.calls, [
        'ask',
        'stop',
        'saveFlow',
        'evidence:saved',
        'permission',
        'start',
        'startedNotice',
      ]);
    });

    test('«Lưu trước» mà đĩa không có record ⇒ giữ chữ, KHÔNG start', () async {
      final fake = _FlowFake(live: true, hasContent: true)
        ..choice = CabinNewSessionChoice.saveFirst
        ..flow = CabinSaveOutcome.none
        ..evidence = CabinSaveOutcome.none
        ..backed = false;
      expect(await fake.run(), CabinNewSessionResult.keptContent);
      expect(fake.calls,
          ['ask', 'stop', 'saveFlow', 'evidence:none', 'keepNotice']);
      expect(fake.calls, isNot(contains('start')),
          reason: 'không được dọn màn hình khi chưa có bản lưu');
    });

    test('Bỏ có chứng cứ + «Bắt đầu ngay» ⇒ start; + «Lưu trước» ⇒ giữ chữ',
        () async {
      final now = _FlowFake(live: true, hasContent: true)
        ..choice = CabinNewSessionChoice.startNow
        ..evidence = CabinSaveOutcome.discarded
        ..backed = true;
      expect(await now.run(), CabinNewSessionResult.started);

      final first = _FlowFake(live: true, hasContent: true)
        ..choice = CabinNewSessionChoice.saveFirst
        ..flow = CabinSaveOutcome.discarded
        ..evidence = CabinSaveOutcome.discarded
        ..backed = true;
      expect(
          await first.run(), CabinNewSessionResult.keptContent,
          reason: 'user chọn Lưu trước ⇒ hai ý định mâu thuẫn, chọn an toàn');
      expect(first.calls,
          ['ask', 'stop', 'saveFlow', 'evidence:discarded', 'keepNotice']);
    });

    test('mất mounted sau khi dừng ⇒ dừng giữa đường, không đọc bằng chứng',
        () async {
      final fake = _FlowFake(live: true, hasContent: true)
        ..choice = CabinNewSessionChoice.startNow
        ..evidence = CabinSaveOutcome.saved
        ..mountedAfterStop = false;
      expect(await fake.run(), CabinNewSessionResult.stoppedHalfway);
      expect(fake.calls, ['ask', 'stop']);
    });

    test('thiếu quyền overlay ⇒ abort, không start', () async {
      final fake = _FlowFake(live: true, hasContent: true)
        ..choice = CabinNewSessionChoice.startNow
        ..evidence = CabinSaveOutcome.saved
        ..permission = false;
      expect(await fake.run(), CabinNewSessionResult.aborted);
      expect(fake.calls, ['ask', 'stop', 'evidence:none', 'permission']);
    });

    test('start thất bại ⇒ startFailed, không báo "đã bắt đầu" (chữ còn nguyên '
        'vì service dọn muộn)', () async {
      final fake = _FlowFake(live: true, hasContent: true)
        ..choice = CabinNewSessionChoice.startNow
        ..evidence = CabinSaveOutcome.saved
        ..startOk = false;
      expect(await fake.run(), CabinNewSessionResult.startFailed);
      expect(fake.calls,
          ['ask', 'stop', 'evidence:none', 'permission', 'start']);
      expect(fake.calls, isNot(contains('startedNotice')));
    });

    test('màn hình trống ⇒ không hỏi dialog, không dừng gì, start thẳng',
        () async {
      final fake = _FlowFake(live: false, hasContent: false)
        ..evidence = CabinSaveOutcome.none;
      expect(await fake.run(), CabinNewSessionResult.started);
      expect(fake.calls, ['evidence:none', 'permission', 'start', 'startedNotice']);
      expect(fake.calls, isNot(contains('ask')),
          reason: 'không có gì để dọn ⇒ không hỏi, không làm phiền');
      expect(fake.calls, isNot(contains('stop')));
    });

    test('lưu lỗi (failed) ⇒ keepContent dù caption đã ra đĩa', () async {
      final fake = _FlowFake(live: true, hasContent: true)
        ..choice = CabinNewSessionChoice.saveFirst
        ..flow = CabinSaveOutcome.failed
        ..evidence = CabinSaveOutcome.failed
        ..backed = true;
      expect(await fake.run(), CabinNewSessionResult.keptContent);
      expect(fake.calls, isNot(contains('start')));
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

  // Round 5 (HUB: "cần bổ sung test tương tác với phần đã nhập, không chỉ kiểm
  // source hoặc analyze"). Ở đây chạy **store + recorder THẬT** của CABIN-SAVE-001
  // / #386 (bảng lưu + journal) đặt cạnh **flow + runner THẬT** của THƯ-48, để
  // chứng minh hợp nhất không ăn mất chức năng cũ:
  //   • trạng thái TRÊN ĐĨA THẬT quyết định ánh xạ (saved / stillUnsaved /
  //     notClosed / absent) — UI không đoán, không tin lời sheet một mình;
  //   • A lưu thật vẫn còn nguyên + đọc lại đúng entry khi B đã bắt đầu;
  //   • record biến mất mà không có bằng chứng ⇒ KHÔNG im lặng xóa chữ.
  group('Round 5 — tương tác với bảng lưu/journal đã nhập (store thật)', () {
    late Directory root;
    late CabinSessionStore store;

    setUp(() {
      root = Directory.systemTemp.createTempSync('cabin_session_reset_real_');
      store = CabinSessionStore.instance..debugRootOverride = root.path;
    });
    tearDown(() {
      store.debugRootOverride = null;
      if (root.existsSync()) root.deleteSync(recursive: true);
    });

    // Cùng chính sách dựng bằng chứng với UI (`_saveEvidenceFor`): hàm thuần
    // `CabinSaveEvidence.from`, đĩa đọc từ `store.list()` thật.
    CabinSaveOutcome evidenceFor(
      CabinDiskRecord disk, {
      CabinSaveOutcome? proven,
      CabinSaveOutcome flow = CabinSaveOutcome.none,
      bool backed = false,
    }) =>
        CabinSaveEvidence.from(
          hasClosingSession: true,
          disk: disk,
          provenPerSession: proven,
          flowOutcome: flow,
          captionsBackedOnDisk: backed,
        );

    CabinNewSessionAction go(CabinNewSessionChoice c, CabinSaveOutcome outcome) =>
        CabinNewSessionFlow.decide(
          choice: c,
          hasVisibleContent: true,
          outcome: outcome,
          captionsBackedOnDisk: false,
        );

    // Một phiên đã finish(): status `unsaved`, meta + transcripts đã ghi đĩa.
    Future<CabinSession> finishOne(String id, String text) async {
      final r = await CabinSessionRecorder.begin(
        sourceLang: 'vi',
        targetLang: 'en',
        engine: 'test',
        recordAudio: false,
      );
      r.addEntry(CabinTranscriptEntry(
        id: id,
        offset: const Duration(seconds: 1),
        sourceText: text,
        translatedText: text,
        sourceLang: 'vi',
        targetLang: 'en',
      ));
      final session = await r.finish();
      expect(session, isNotNull, reason: 'phiên có câu thì finish() phải trả về');
      return session!;
    }

    test('A lưu THẬT qua store ⇒ saved ⇒ proceed; mở B rồi đọc lại A vẫn nguyên', () async {
      final a = await finishOne('a1', 'ban A');
      final persisted =
          await store.save(a, title: 'Phien A', textMode: CabinTextMode.bilingual);
      expect(persisted, isNotNull);

      final disk = CabinSaveEvidence.diskRecordFor(persisted!, await store.list());
      expect(disk, CabinDiskRecord.saved,
          reason: 'đĩa nói saved — nguồn sự thật, không tin lời sheet');
      final outcome = evidenceFor(disk, proven: CabinSaveOutcome.saved);
      expect(outcome, CabinSaveOutcome.saved);
      expect(go(CabinNewSessionChoice.saveFirst, outcome),
          CabinNewSessionAction.proceed);
      expect(go(CabinNewSessionChoice.startNow, outcome),
          CabinNewSessionAction.proceed);

      // Anti-Sara: B mở sau không được ăn mất dữ liệu A.
      final b = await finishOne('b1', 'ban B');
      expect(b.id, isNot(a.id));
      expect((await store.loadEntries(a)).map((e) => e.id), <String>['a1']);
      expect((await store.loadEntries(b)).map((e) => e.id), <String>['b1']);
      expect((await store.list()).map((e) => e.id),
          containsAll(<String>[a.id, b.id]));
    });

    test('A vừa finish(), chưa bấm Lưu ⇒ stillUnsaved ⇒ startNow đi tiếp, saveFirst giữ', () async {
      final a = await finishOne('a1', 'ban A chua luu');
      final disk = CabinSaveEvidence.diskRecordFor(a, await store.list());
      expect(disk, CabinDiskRecord.stillUnsaved,
          reason: 'meta + transcripts bản nháp đã nằm trên đĩa');
      final outcome = evidenceFor(disk);
      expect(outcome, CabinSaveOutcome.keptUnsaved);
      expect(go(CabinNewSessionChoice.startNow, outcome),
          CabinNewSessionAction.proceed,
          reason: 'nội dung đã bền trên Thư viện ⇒ dọn màn hình không mất gì');
      expect(go(CabinNewSessionChoice.saveFirst, outcome),
          CabinNewSessionAction.keepContent,
          reason: 'bấm "Lưu trước" mà chưa lưu xong ⇒ giữ để lưu lại');
    });

    test('sheet BỎ THẬT (store xóa record) ⇒ absent + proven discarded ⇒ proceed sạch', () async {
      final a = await finishOne('a1', 'ban A bi bo');
      final discarded = await store.save(
        a,
        title: 'A',
        textMode: CabinTextMode.bilingual,
        keepAudio: false,
        keepText: false,
      );
      expect(discarded, isNull,
          reason: 'bỏ cả audio + text ⇒ chính store.save xóa record');
      final disk = CabinSaveEvidence.diskRecordFor(a, await store.list());
      expect(disk, CabinDiskRecord.absent);
      final outcome =
          evidenceFor(disk, proven: CabinSaveOutcome.discarded);
      expect(outcome, CabinSaveOutcome.discarded);
      expect(go(CabinNewSessionChoice.startNow, outcome),
          CabinNewSessionAction.proceed,
          reason: 'user bấm Bỏ cho ĐÚNG id này + đĩa sạch ⇒ bắt đầu lại');
      expect(go(CabinNewSessionChoice.saveFirst, outcome),
          CabinNewSessionAction.keepContent,
          reason: 'hai ý định mâu thuẫn (muốn lưu mà lại Bỏ) ⇒ đường an toàn');
    });

    test('record MẤT không có bằng chứng (sheet cũ / lưu hỏng) ⇒ none ⇒ keepContent', () async {
      final a = await finishOne('a1', 'ban A mo coi');
      await store.delete(a); // mô phỏng record biến mất, luồng lưu không báo gì
      final disk = CabinSaveEvidence.diskRecordFor(a, await store.list());
      expect(disk, CabinDiskRecord.absent);
      final outcome = evidenceFor(disk);
      expect(outcome, CabinSaveOutcome.none,
          reason: 'absent một mình KHÔNG được suy ra discarded (HUB round 4)');
      expect(go(CabinNewSessionChoice.startNow, outcome),
          CabinNewSessionAction.keepContent);
      expect(go(CabinNewSessionChoice.saveFirst, outcome),
          CabinNewSessionAction.keepContent);
    });

    test('phiên ĐANG ghi (meta recording) ⇒ notClosed: failed ⇒ giữ, none ⇒ giữ', () async {
      final r = await CabinSessionRecorder.begin(
        sourceLang: 'vi', targetLang: 'en', engine: 'test', recordAudio: false,
      );
      r.addEntry(const CabinTranscriptEntry(
        id: 'live', offset: Duration(seconds: 1), sourceText: 'dang ghi',
        translatedText: 'recording', sourceLang: 'vi', targetLang: 'en',
      ));
      final disk =
          CabinSaveEvidence.diskRecordFor(r.session, await store.list());
      expect(disk, CabinDiskRecord.notClosed,
          reason: 'record còn recording ⇒ chưa có bản ổn định');
      expect(
          evidenceFor(disk,
              proven: CabinSaveOutcome.failed, flow: CabinSaveOutcome.failed),
          CabinSaveOutcome.failed);
      expect(go(CabinNewSessionChoice.startNow, evidenceFor(disk,
              proven: CabinSaveOutcome.failed)),
          CabinNewSessionAction.keepContent);
      expect(evidenceFor(disk), CabinSaveOutcome.none,
          reason: 'không có bằng chứng cho id này ⇒ không đoán đã lưu');
      expect(go(CabinNewSessionChoice.saveFirst, evidenceFor(disk)),
          CabinNewSessionAction.keepContent);
    });

    test('runner + store thật: «Lưu trước» A→B ghi đúng đĩa, đúng thứ tự', () async {
      final a = await finishOne('a1', 'ban A');
      final calls = <String>[];
      CabinSession? closing = a;
      // KHÔNG dùng _FlowFake: mọi closure ở đây chạm store + recorder THẬT.
      final res = await CabinNewSessionRunner.run(
        live: false, // đã finish() rồi ⇒ không còn pipeline sống
        hasVisibleContent: true,
        askChoice: () async {
          calls.add('ask');
          return CabinNewSessionChoice.saveFirst;
        },
        stopRecording: () async => calls.add('stop'),
        runSaveFlow: () async {
          final persisted = await store.save(closing!,
              title: 'Phien A', textMode: CabinTextMode.bilingual);
          expect(persisted, isNotNull, reason: 'bảng lưu thật phải ghi được');
          closing = persisted;
          calls.add('save:real');
          return persisted == null
              ? CabinSaveOutcome.discarded
              : CabinSaveOutcome.saved;
        },
        readEvidence: (flowOutcome) async {
          final disk =
              CabinSaveEvidence.diskRecordFor(closing!, await store.list());
          calls.add('evidence:${flowOutcome.name}/${disk.name}');
          return CabinSaveEvidence.from(
            hasClosingSession: true,
            disk: disk,
            provenPerSession: flowOutcome,
            flowOutcome: flowOutcome,
            captionsBackedOnDisk: false,
          );
        },
        captionsBackedOnDisk: () => false,
        stillMounted: () => true,
        ensurePermission: () async {
          calls.add('permission');
          return true;
        },
        startNewSession: () async {
          calls.add('start');
          return true;
        },
        onKeepContent: () => calls.add('keepNotice'),
        onStarted: () => calls.add('startedNotice'),
      );
      expect(res, CabinNewSessionResult.started);
      expect(calls, <String>[
        'ask', 'save:real', 'evidence:saved/saved',
        'permission', 'start', 'startedNotice',
      ]);
      expect(calls, isNot(contains('stop')),
          reason: 'không live ⇒ đừng đụng pipeline');
      expect(calls, isNot(contains('keepNotice')),
          reason: 'đã lưu thật thì không báo "giữ nguyên nội dung"');
      // Dữ liệu A còn nguyên sau khi luồng «Phiên mới» chạy xong.
      expect((await store.loadEntries(a)).map((e) => e.id), <String>['a1']);
      final stored = (await store.list()).where((e) => e.id == a.id).single;
      expect(stored.status, CabinSessionStatus.saved);
      expect(stored.title, 'Phien A');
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

    test('UI chỉ là adapter mỏng của CabinNewSessionRunner (round 4)', () {
      final body = _body(_screen, 'Future<bool> _confirmStartNewSession()',
          '  Future<CabinSaveOutcome> _saveEvidenceFor(');
      expect(body, contains('CabinNewSessionRunner.run('));
      expect(body, contains('final closing = _service.sessionRecorder?.session;'),
          reason: 'chụp định danh phiên TRƯỚC khi dừng');
      expect(body, contains('askChoice: _askNewSessionChoice'));
      expect(body, contains('await _service.stopCabin();'),
          reason: 'dừng đi qua stopCabin ⇒ giữ CABIN-FLUSH-001');
      expect(body, contains('runSaveFlow: () async => await _checkPendingSession(),'),
          reason: '«Lưu trước» dùng đúng luồng lưu hiện hữu');
      expect(body, contains('await _saveEvidenceFor(closing, flowOutcome)'));
      expect(body, contains('startNewSession: () async => await _service.startCabin()'));
      expect(body, contains('return result == CabinNewSessionResult.started;'));
      // Không còn quyết định rải rác trong Widget ⇒ hết đường "stop trước, abort sau".
      expect(body, isNot(contains('CabinNewSessionFlow.decide(')),
          reason: 'toàn bộ thứ tự nằm trong runner thuần, test được bằng fake');
      expect(body, isNot(contains('_service.clearHistory();')),
          reason: 'service dọn sau khi phiên mở được — UI không xóa trước');
      expect(body, isNot(contains('CabinSessionStore.instance.delete')));
    });

    test('HỦY return TRƯỚC mọi stop/lưu/quyền/start (runner, round 4 mục 1)', () {
      final head = _body(_flow,
          'static Future<CabinNewSessionResult> run({',
          '    var flow = CabinSaveOutcome.none;');
      expect(head, contains('choice = await askChoice() ?? CabinNewSessionChoice.cancel'),
          reason: 'đóng dialog bằng back ⇒ coi như Hủy');
      expect(head,
          contains('if (choice == CabinNewSessionChoice.cancel) {'));
      expect(head.indexOf('CabinNewSessionResult.abort'),
          greaterThanOrEqualTo(0));
      expect(head, isNot(contains('stopRecording()')),
          reason: 'vùng trước nhánh abort KHÔNG được chứa lời gọi stop');
      // Stop chỉ xuất hiện SAU nhánh abort ⇒ Hủy không giết phiên đang thu.
      final tail = _body(_flow, '    var flow = CabinSaveOutcome.none;',
          '    final outcome = await readEvidence(flow);');
      expect(tail, contains('await stopRecording();'));
      expect(tail, contains('if (choice == CabinNewSessionChoice.saveFirst)'));
    });

    test('bằng chứng discarded phải ghi theo đúng session id (round 4 mục 2)', () {
      expect(_screen, contains('_saveOutcomes[session.id] = sessionOutcome;'),
          reason: 'kết quả sheet gắn với id, listener cạnh tranh không gán nhầm');
      expect(_screen, contains('final proven = _saveOutcomes[closing.id];'));
      expect(_screen, contains('provenPerSession: proven'));
      expect(_screen, isNot(contains('return CabinSaveOutcome.discarded; // user vừa')),
          reason: 'bản cũ suy "đĩa không có record" = đã Bỏ phiên');
      expect(_flow, contains('CabinDiskRecord.absent => switch (provenPerSession)'));
    });

    test('bằng chứng là store.list() + policy thuần, không phải lời hứa', () {
      final body = _body(_screen, 'Future<CabinSaveOutcome> _saveEvidenceFor(',
          '  Future<CabinNewSessionChoice?> _askNewSessionChoice()');
      expect(body, contains('CabinSessionStore.instance.list()'));
      expect(body, contains('CabinSaveEvidence.diskRecordFor(closing, onDisk)'),
          reason: 'chính sách ánh xạ dùng chung với test integration (round 5)');
      expect(body, contains('disk = CabinDiskRecord.unreadable;'),
          reason: 'đọc đĩa lỗi ⇒ không có bằng chứng');
      expect(body, contains('CabinSaveEvidence.from('));
      expect(body, isNot(contains('CabinSaveOutcome.discarded')),
          reason: 'UI không còn tự tạo discarded');
      // Map model → record nằm ở file thuần, test chạy với store thật được.
      final mapper = _body(_flow, 'static CabinDiskRecord diskRecordFor(',
          '  static CabinSaveOutcome from({');
      expect(mapper, contains('CabinSessionStatus.saved => CabinDiskRecord.saved'));
      expect(mapper,
          contains('CabinSessionStatus.unsaved => CabinDiskRecord.stillUnsaved'));
      expect(mapper,
          contains('CabinSessionStatus.recording => CabinDiskRecord.notClosed'));
      expect(mapper, contains('return CabinDiskRecord.absent;'));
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

/// Fake "màn hình + service" cho [CabinNewSessionRunner]: ghi lại ĐÚNG danh sách
/// lời gọi theo thứ tự, để chứng minh HỦY không đụng vào phiên đang chạy.
class _FlowFake {
  _FlowFake({required this.live, required this.hasContent});

  final bool live;
  final bool hasContent;

  final List<String> calls = [];

  CabinNewSessionChoice? choice = CabinNewSessionChoice.startNow;
  CabinSaveOutcome flow = CabinSaveOutcome.none;
  CabinSaveOutcome evidence = CabinSaveOutcome.none;
  bool backed = true;
  bool mounted = true;
  bool? mountedAfterStop;
  bool permission = true;
  bool startOk = true;

  /// state của service fake: chứng minh Hủy không làm thay đổi gì.
  String state = 'listening';

  Future<CabinNewSessionResult> run() async {
    final result = await CabinNewSessionRunner.run(
      live: live,
      hasVisibleContent: hasContent,
      askChoice: () async {
        calls.add('ask');
        return choice;
      },
      stopRecording: () async {
        calls.add('stop');
        state = 'stopped';
        if (mountedAfterStop != null) mounted = mountedAfterStop!;
      },
      runSaveFlow: () async {
        calls.add('saveFlow');
        return flow;
      },
      readEvidence: (flowOutcome) async {
        // `.name` chứ không phải `toString()`: `'$flowOutcome'` cho ra
        // "CabinSaveOutcome.none" (đây chính là chỗ CI đỏ ở round 4).
        calls.add('evidence:${flowOutcome.name}');
        return evidence;
      },
      captionsBackedOnDisk: () => backed,
      stillMounted: () => mounted,
      ensurePermission: () async {
        calls.add('permission');
        return permission;
      },
      startNewSession: () async {
        calls.add('start');
        if (startOk) state = 'new-session';
        return startOk;
      },
      onKeepContent: () => calls.add('keepNotice'),
      onStarted: () => calls.add('startedNotice'),
    );
    return result;
  }
}

/// Cầu nối để test kiểm soát đúng lúc operation kết thúc.
class CompleterHandoff {
  final Completer<void> _completer = Completer<void>();
  Future<void> get done => _completer.future;
  void release() {
    if (!_completer.isCompleted) _completer.complete();
  }
}
