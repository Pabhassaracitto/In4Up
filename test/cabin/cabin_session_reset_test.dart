// CABIN-SESSION-RESET-001 (THƯ-48) — Cabin bắt đầu phiên mới không lẫn chữ
// phiên cũ.
//
// Máy không có Flutter SDK ⇒ không chạy được device QA (mic/STT Android). Theo
// thông lệ của repo (xem cabin_audio_completeness_test.dart,
// cabin_direction_snapshot_test.dart) phần bắt buộc là:
//   • test THUẦN cho logic phân định phiên (CabinSessionGate) — chạy thật;
//   • test SOURCE-SCAN pin thứ tự guards trong service + các label i18n — chạy
//     thật, nhưng KHÔNG thay được nghiệm thu trên máy thật.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/cabin/services/cabin_session_gate.dart';

const _servicePath = 'lib/features/cabin/services/stts_cabin_service.dart';
const _screenPath = 'lib/features/cabin/screens/live_cabin_screen.dart';

String get _service => File(_servicePath).readAsStringSync();
String get _screen => File(_screenPath).readAsStringSync();

/// Cắt thân một hàm để pin thứ lời gọi bên trong.
String _body(String source, String startMarker, String endMarker) {
  final start = source.indexOf(startMarker);
  expect(start, greaterThanOrEqualTo(0), reason: 'not found: $startMarker');
  final end = source.indexOf(endMarker, start);
  expect(end, greaterThan(start), reason: 'not found: $endMarker');
  return source.substring(start, end);
}

void main() {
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

  group('SttsCabinService — ranh giới phiên (source-scan)', () {
    test('start phiên mới dọn vùng hiển thị; resume thì không', () {
      final body = _body(_service, 'Future<bool> _startCabin({',
          '// Dọn các phiên nghe cũ');
      expect(body, contains('final bool resumingSession = _recorder != null;'),
          reason: 'resume = recorder còn mở ⇒ không được xóa chữ');
      expect(body, contains('_sessions.beginSession(resuming: resumingSession)'));
      expect(body.indexOf('_sessions.beginSession'),
          lessThan(body.indexOf('_resetVisibleCaptions();')),
          reason: 'phải bật số phiên TRƯỚC khi dọn');
      // Xóa phải chạy TRƯỚC mọi await (quy tắc chống race của repo).
      expect(body.indexOf('_resetVisibleCaptions();'),
          lessThan(body.indexOf('await Permission.microphone')),
          reason: 'dọn màn hình phải xong trước await đầu tiên');
    });

    test('dọn hiển thị không đụng dữ liệu đã lưu', () {
      final body =
          _body(_service, 'void _resetVisibleCaptions() {', '}');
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
      // Dừng không phải là xóa: lịch sử vẫn trên màn hình tới phiên mới.
      expect(body.indexOf('_sessions.endSession();'),
          lessThan(body.indexOf('_state = CabinState.idle;')));
      expect(body, contains('if (partial != null && !partial.isFinal) _activeCaption = null;'),
          reason: 'caption tạm dở dang không được treo sang phiên mới');
      expect(body, isNot(contains('_history.clear()')),
          reason: 'stop không được xóa transcript (chỉ "Phiên mới" mới dọn)');
    });

    test('timer im lặng của phiên cũ tự hủy', () {
      final body =
          _body(_service, 'void _onLiveSttResult(SttResult sttResult) {',
              '/// CABIN-FLUSH-001');
      expect(body, contains('final int generation = _sessions.generation;'));
      expect(body.indexOf('final int generation = _sessions.generation;'),
          lessThan(body.indexOf('_silenceTimer = Timer(')),
          reason: 'phải chụp số phiên trước khi hẹn timer');
      // Chặn ngay trong closure của timer (không phải ở đầu hàm).
      final timer = body.indexOf('_silenceTimer = Timer(');
      final guard =
          body.indexOf('if (!_sessions.isCurrent(generation)) return;', timer);
      expect(timer, greaterThanOrEqualTo(0));
      expect(guard, greaterThan(timer),
          reason: 'timer 1.4s có thể nổ sau khi đã sang phiên mới');
      expect(body.indexOf('_trackFinalization(rawText);', guard),
          greaterThan(guard),
          reason: 'phải kiểm tra phiên TRƯỚC khi chốt câu');
    });

    test('bản dịch về trễ không được ghi vào phiên mới', () {
      final body = _body(_service, 'Future<void> _finalizeCurrentChunk(',
          'String _mapToSttLocale(');
      // Chữ kỹ thuật phải khớp các pin sẵn có (cắt tại '  String _mapToSttLocale(').
      expect(body, contains('required int generation,'));
      final submit = body.indexOf('await _translator.translateText(');
      final guard = body.indexOf('if (!_sessions.isCurrent(generation)) return;');
      final historyWrite = body.indexOf('_history.add(finalizedCaption);');
      final journalLink = body.indexOf('_captionRecorders[captionId] = recorder;');
      final overlayPush = body.indexOf('_pushSystemCaption(finalizedCaption);');
      expect(submit, greaterThanOrEqualTo(0));
      expect(guard, greaterThan(submit),
          reason: 'chặn ngay sau khi dịch về, trước mọi ghi đè');
      for (final write in [historyWrite, journalLink, overlayPush]) {
        expect(guard, lessThan(write));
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

  group('LiveCabinScreen — cơ chế "Phiên mới" nhìn thấy được', () {
    test('có nút riêng trên AppBar và cả menu ba chấm', () {
      expect(_screen, contains("tooltip: context.uiText('Phiên mới')"));
      expect(_screen, contains('Icons.note_add_rounded'));
      expect(_screen, contains('unawaited(_confirmStartNewSession())'));
      expect(_screen, contains('_CabinOverflowAction.newSession'));
      expect(_screen, contains("Text(menuContext.uiText('Phiên mới'))"));
    });

    test('có nội dung chưa lưu thì HỎI trước, không âm thầm xóa', () {
      final body = _body(_screen, 'Future<void> _confirmStartNewSession() async {',
          'Future<_NewSessionChoice?> _askNewSessionChoice()');
      expect(body, contains('if (live || hasContent) {'));
      expect(body, contains('await _askNewSessionChoice()'));
      expect(body, contains('?? _NewSessionChoice.cancel'));
      expect(body, contains('if (choice == _NewSessionChoice.cancel) return;'));
      // Dừng phải đi qua service (flush + drain + hỏi lưu) chứ không tự xóa.
      expect(body, contains('await _service.stopCabin();'));
      expect(body, contains('await _checkPendingSession();'));
      expect(body, contains('_service.clearHistory();'));
      expect(body, contains('final started = await _service.startCabin();'));
      // Không có đường nào xóa dữ liệu.
      expect(body, isNot(contains('CabinSessionStore')));
      expect(body, isNot(contains('.discard(')));
    });

    test('ra/vào màn mà không còn phiên sống ⇒ màn sạch', () {
      final init = _body(
          _screen,
          'WidgetsBinding.instance.addPostFrameCallback((_) async {',
          '@override\n  void dispose()');
      expect(init, contains('CABIN-SESSION-RESET-001'));
      // Service là singleton ⇒ chữ phiên đã đóng còn treo khi quay lại; phải dọn
      // NHƯNG chỉ khi không còn gì đang ghi và không còn phiên chờ lưu.
      expect(init, contains('!hadPending && !_service.isListening &&'));
      expect(init,
          contains('!_service.isPaused && !_service.isStarting && _hasVisibleTranscript'));
      expect(init.indexOf('await _checkPendingSession();'),
          lessThan(init.indexOf('_service.clearHistory();')),
          reason: 'xử lý phiên đang chờ lưu TRƯỚC khi dọn màn hình');
    });

    test('dialog giải thích và cho Hủy / Bắt đầu ngay / Lưu trước', () {
      expect(_screen, contains("dialogContext.uiText('Bắt đầu phiên mới?')"));
      expect(_screen, contains('_NewSessionChoice.cancel'));
      expect(_screen, contains('_NewSessionChoice.startNow'));
      expect(_screen, contains('_NewSessionChoice.saveFirst'));
      expect(_screen, contains('Text(dialogContext.uiText(\'Hủy\'))'));
      expect(_screen, contains("dialogContext.uiText('Bắt đầu ngay')"));
      expect(_screen, contains("dialogContext.uiText('Lưu trước')"));
      expect(_screen, contains('không có gì bị xóa'));
    });
  });

  group('i18n — label mới đủ English + 7 locale ưu tiên', () {
    final english = jsonDecode(
        File('tool/legacy_ui_english_overrides.json').readAsStringSync())
        as Map<String, dynamic>;
    final pack = jsonDecode(File('tool/priority_native_pack.json').readAsStringSync())
        as Map<String, dynamic>;
    const labels = [
      'Phiên mới',
      'Bắt đầu phiên mới?',
      'Chữ của phiên trước sẽ được dọn khỏi màn hình. Phiên chưa lưu vẫn còn trong "Phiên đã lưu" cùng bản ghi âm — không có gì bị xóa.',
      'Bắt đầu ngay',
      'Lưu trước',
      'Đã bắt đầu phiên mới',
    ];

    test('mọi label nằm trong màn hình và có bản dịch', () {
      for (final label in labels) {
        expect(_screen, contains(label), reason: label);
        expect(english[label], isA<String>(), reason: label);
        final entry = pack[label];
        expect(entry, isA<Map<String, dynamic>>(), reason: label);
        for (final locale in ['en', 'hi', 'zh', 'zh_TW', 'si', 'my', 'th', 'ja']) {
          expect((entry as Map<String, dynamic>)[locale], isA<String>(),
              reason: '$label: $locale');
          expect(((entry)[locale] as String).trim(), isNotEmpty,
              reason: '$label: $locale');
        }
      }
    });
  });
}
