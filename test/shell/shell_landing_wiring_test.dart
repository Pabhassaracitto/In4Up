// test/shell/shell_landing_wiring_test.dart — SHELL-LANDING-001 (THƯ-22)
//
// Máy bắt THUẦN (không widget, không Hive, không plugin) cho hai thứ dễ trôi
// âm thầm và không thể chứng minh bằng "chạy thử":
//
//   1. **Cổng CI còn nối hay không.** `test/shell/shell_landing_restore_test.dart`
//      là test widget dựng `MainShell` thật; nếu một lần dọn dẹp xoá bước CI hoặc
//      đổi đường dẫn thì tính năng mất phòng vệ mà KHÔNG ai thấy đỏ. Ở đây pin
//      đúng bước `SHELL-LANDING-001` trong `.github/workflows/app_analyze.yml`.
//   2. **Hợp đồng khôi phục tab** trong `lib/screens/main_shell.dart`: đúng MỘT
//      khóa prefs, restore chạy trong `initState`, và mọi đường ý định tường minh
//      đều khai `_declareTabIntent()` TRƯỚC `await` đầu tiên.
//
// Vì sao cần file này: bản widget (25 ca widget + 1 ca thuần) từng TREO/TREO-
// ÂM-THOẢI trên CI ở các lượt đầu (run 49207277890 chạm timeout 10m) và được
// để ADVISORY một thời gian. Run 49232705004 đo rõ suite thực ra CHẠY (ca 1–3
// xanh trong 1 s) — các ca sau đỏ/treo vì lỗi của fixture (thiếu `closeApp`,
// `await` IO Hive trong fake-async, IO router share cần vùng real-async),
// không phải treo mù. Sau khi sửa các lỗi đó, HUB yêu cầu (2026-12-14/25) bỏ
// lớp che kết quả: bản widget giờ là GATE thật. File này KHÔNG thay thế bản
// widget — nó pin cả việc nối CI lẫn tính GATE đó.
//
// Chạy: flutter test test/shell/shell_landing_wiring_test.dart  (vài giây)
//
// Mọi `expect` dưới đây đã được kiểm bằng cách mô phỏng đúng logic pin trên mã
// nguồn hiện tại (Python, 2026-12-14) — 12/12 luồng ý định khai trước `await`,
// 1 khóa prefs, thứ tự initState đúng. Nhưng **bản thân file này CHƯA chạy bằng
// `flutter test`** ở máy soạn nhánh (không có SDK); lần chạy đầu là ở CI.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Đọc tệp, báo rõ nếu thiếu — pin mù (đọc hụt rồi pass) là pin vô dụng.
String _read(String path) {
  final file = File(path);
  if (!file.existsSync()) throw StateError('Thiếu file để pin: $path');
  return file.readAsStringSync();
}

/// Bỏ comment trước khi quét: một chú thích nhắc tên hàm cũ không được tính là
/// code (bài học PSRC-179 — pin báo đỏ sai vì dòng comment).
String _stripComments(String source) {
  final withoutBlocks = source.replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '');
  return withoutBlocks
      .split('\n')
      .map((line) {
        final idx = line.indexOf('//');
        return idx >= 0 ? line.substring(0, idx) : line;
      })
      .join('\n');
}

/// Cắt ĐÚNG một bước workflow: từ `id: <id>` tới đầu bước kế tiếp.
/// Dùng cửa sổ ký tự cố định là bẫy — chính pin này đã đỏ vì thêm 3 dòng comment
/// đẩy dòng `timeout` ra ngoài cửa sổ 900 ký tự (run `c696f695`).
String _stepBlock(String workflow, String id) {
  final start = workflow.indexOf('id: $id');
  if (start < 0) return '';
  final rest = workflow.substring(start + id.length);
  final m = RegExp(r'\n      - name:').firstMatch(rest);
  return m == null ? rest : rest.substring(0, m.start);
}

void main() {
  final workflow = _read('.github/workflows/app_analyze.yml');
  final shell = _stripComments(_read('lib/screens/main_shell.dart'));

  group('SHELL-LANDING-001 — máy bắt widget vẫn được nối vào CI', () {
    test('bước CI chạy đúng file test khôi phục tab', () {
      expect(
        workflow.contains('test/shell/shell_landing_restore_test.dart'),
        isTrue,
        reason: 'Bước "SHELL-LANDING-001" phải chạy test khôi phục tab. '
            'Không có nó thì tính năng mất phòng vệ mà không ai thấy đỏ.',
      );
    });

    test('bước có id riêng để đọc kết quả/tắt riêng', () {
      expect(workflow.contains('id: shell-landing-tests'), isTrue,
          reason: 'Cần id riêng: một tệp đỏ ở đây không được lẫn với '
              '"Linux shell tests" (9 tệp khác) — lẫn là bị đọc thành flaky.');
    });

    test('có bỏ qua khi nhánh chưa có tệp (workflow dùng chung)', () {
      expect(
        workflow.contains('[ ! -f test/shell/shell_landing_restore_test.dart ]'),
        isTrue,
        reason: 'Nhánh cũ không có tệp này ⇒ phải bỏ qua, không đỏ oan.',
      );
    });

    test('có timeout riêng cho test dựng shell thật', () {
      // Test widget này dựng MainShell + Hive + router thật: chậm hơn test thuần.
      // Không có timeout là nó ăn hết ngân sách job (đúng lỗi của run 49207277890).
      final block = _stepBlock(workflow, 'shell-landing-tests');
      expect(block, isNotEmpty, reason: 'Không thấy bước `shell-landing-tests`.');
      expect(RegExp(r'timeout -k \d+s \d+m').hasMatch(block), isTrue,
          reason: 'Bước phải tự bọc `timeout` để không treo tới hết job.');
    });

    test('tầng widget là GATE thật: không che kết quả suite', () {
      // HUB (2026-12-14 + 2026-12-25): "Oracle xanh không chứng minh test hành
      // vi đạt" — cấm che lỗi bằng cờ bỏ qua hoặc ép exit 0. Pin cả hai chiều:
      // bước phải CÒN, phải truyền thẳng exit code của suite, và có trần treo.
      final block = _stepBlock(workflow, 'shell-landing-widget-tests');
      expect(block, isNotEmpty,
          reason: 'Phải còn bước chạy bản widget — xoá là mất phòng vệ mà '
              'không ai thấy đỏ.');
      expect(block.contains('continue-on-error: true'), isFalse,
          reason: 'CẤM gắn cờ bỏ qua lỗi cho tầng hành vi: đỏ là phải đỏ '
              '(yêu cầu HUB 2026-12-14/25).');
      expect(block.contains(r'exit $code'), isTrue,
          reason: 'Bước phải kết thúc bằng exit code của suite, không ép 0.');
      expect(block.contains('timeout -k 10s 6m'), isTrue,
          reason: 'Phải chặn trần cái treo để không ăn hết ngân sách job; '
              'chạm trần cho exit 124 ≠ 0 nên vẫn là đỏ thật.');
    });

    test('có phép thử phân biệt "treo khi nạp" và "treo trong ca"', () {
      // 1 bit, rất rẻ: chạy đúng tệp widget với --plain-name không khớp gì ⇒
      // setUpAll KHÔNG chạy nhưng tệp vẫn được nạp/biên dịch. exit 124 = treo khi
      // NẠP; exit 0 = nạp OK ⇒ treo ở setUpAll hoặc thân ca. Kết quả bắn vào
      // annotation (đọc được bằng API), vì artifact bị chặn egress.
      expect(workflow.contains('--plain-name'), isTrue,
          reason: 'Giữ phép thử phân biệt: nó biến "treo 10 phút câm" thành một '
              'kết luận đọc được.');
      expect(workflow.contains('::warning title=SHELL-LANDING-001'), isTrue,
          reason: 'Kết quả probe phải đi vào annotation, không chỉ vào log file.');
    });

    test('đuôi log đi vào annotation (artifact bị chặn egress)', () {
      // Bằng chứng: lượt đầu chỉ đọc được 926 byte của artifact. Không có mục này
      // thì mỗi lượt treo lại là 10 phút câm. Giữ `tail` + `%0A` để 1 dòng thành
      // nhiều dòng trong annotation.
      final block = _stepBlock(workflow, 'shell-landing-widget-tests');
      // `tail -n 14` đã bị thay: nó chỉ ra vết dọn dẹp của `flutter` khi bị SIGTERM,
      // không có dòng tiến trình nào. Cần cả DÒNG TIẾN TRÌNH (`+N`) và ĐẦU log
      // (chỗ `flutter` ghi lỗi khởi động trước khi có reporter).
      expect(block.contains('SHELL-LANDING-001 progress'), isTrue,
          reason: 'Phải bắt các dòng `+N` để biết suite có tới được ca nào.');
      expect(block.contains('SHELL-LANDING-001 head of log'), isTrue,
          reason: 'Đầu log là chỗ lỗi khởi động của flutter nằm.');
      expect(block.contains('%0A'), isTrue,
          reason: 'Annotation là MỘT dòng; xuống dòng phải là %0A.');
    });

    test('chạy tuần tự: các ca dùng chung Hive box + router singleton', () {
      expect(_stepBlock(workflow, 'shell-landing-tests').contains('--concurrency=1'),
          isTrue,
          reason: 'Mỗi ca dùng chung Hive box `settings` và hai router '
              'singleton — chạy song song là tự bắn vào chân.');
    });
  });

  group('SHELL-LANDING-001 — hợp đồng trong main_shell.dart', () {
    test('chỉ MỘT khóa prefs, đúng phiên bản `_v1`', () {
      expect(shell.contains("'shell_landing_tab_v1'"), isTrue);
      final keys = RegExp(r"'shell_landing_[a-z0-9_]+'")
          .allMatches(shell)
          .map((m) => m.group(0))
          .toSet();
      expect(keys.length, 1,
          reason: 'THU-22 chốt một khóa duy nhất; thêm khóa thứ hai là thêm '
              'nguồn sự thật thứ hai cho cùng một quyết định. Thấy: $keys');
    });

    test('khôi phục chạy trong initState, sau khi nạp cấu hình shell', () {
      final start = shell.indexOf('void initState()');
      expect(start, greaterThanOrEqualTo(0));
      final body = shell.substring(start, start + 4000);
      expect(body.contains('_restoreLandingTab()'), isTrue,
          reason: 'Phải khôi phục ngay trong initState: nó chạy ĐỒNG BỘ nên '
              'xong trước mọi ý định đến sau frame đầu.');
      expect(body.indexOf('_loadShellUiSettings') <
          body.indexOf('_restoreLandingTab'), isTrue,
          reason: 'Chế độ con/source phải nạp trước khi tab đổi.');
    });

    test('chỉ khôi phục một lần cho mỗi State', () {
      final start = shell.indexOf('void _restoreLandingTab()');
      expect(start, greaterThanOrEqualTo(0));
      final restore = shell.substring(start, start + 900);
      expect(restore.contains('_landingRestoreDone'), isTrue);
      expect(restore.contains('_tabIntentDeclared'), isTrue,
          reason: 'Restore chỉ được chạy khi chưa khôi phục VÀ chưa có ý định.');
    });

    test('giá trị lạ/thiếu ⇒ Home, khớp chính xác tên tab', () {
      final start = shell.indexOf('_PrimaryTab _readLandingTab()');
      expect(start, greaterThanOrEqualTo(0));
      expect(shell.substring(start, start + 700).contains('_PrimaryTab.home'),
          isTrue);
      final p = shell.indexOf('_primaryTabFromPreference(Object? raw)');
      expect(p, greaterThanOrEqualTo(0));
      final parse = shell.substring(p, p + 600);
      expect(parse.contains('if (raw is! String) return null;'), isTrue);
      expect(parse.contains('tab.name == clean'), isTrue,
          reason: 'Khớp CHÍNH XÁC tên tab: "READ" khác "read".');
    });

    test('mọi đường ý định tường minh đều khai trước await đầu tiên', () {
      // Mỗi hàm dưới đây mở một luồng có thể tranh chấp với restore. Hợp đồng:
      // `_declareTabIntent()` phải đứng TRƯỚC `await` đầu tiên trong thân hàm.
      const flows = <String>[
        'Future<void> _openIncomingPdf(String localPath)',
        'Future<void> _openIncomingTextDocument(',
        'Future<void> _openIncomingAudio(String localPath, String displayName)',
        'Future<void> _openIncomingVideo(String localPath, String displayName)',
        'Future<void> _executeWidgetAction(WidgetActionRequest request)',
        'void _onShellNavigationRequest()',
        'void _setPrimaryTab(_PrimaryTab tab)',
        'void _setReadMode(int index)',
        'void _setListenMode(int index)',
        'void _setReadSource(ReadContentSource source',
        'void _setListenSource(',
        'void _setUnderstandMode(UnderstandWorkspaceMode mode)',
      ];
      for (final signature in flows) {
        final start = shell.indexOf(signature);
        expect(start, greaterThanOrEqualTo(0),
            reason: 'Không thấy hàm `$signature` — đổi chữ ký thì phải cập nhật '
                'pin này và kiểm lại việc khai ý định.');
        final rest = shell.substring(start);
        final declareAt = rest.indexOf('_declareTabIntent()');
        final firstAwait = rest.indexOf('await ');
        expect(declareAt, greaterThanOrEqualTo(0),
            reason: '`$signature` phải khai ý định, nếu không tab đã lưu có thể '
                'ghi đè lên thao tác người dùng.');
        expect(declareAt < firstAwait || firstAwait < 0, isTrue,
            reason: '`$signature`: khai ý định phải TRƯỚC `await` đầu tiên — '
                'nếu khai sau, một restore đang chờ đọc có thể thắng.');
      }
    });

    test('ghi prefs có kiểm thứ tự, không để giá trị cũ về sau cùng', () {
      final start = shell.indexOf('void _persistLandingTab(');
      expect(start, greaterThanOrEqualTo(0));
      final persist = shell.substring(start, start + 2000);
      expect(persist.contains('_landingWriteSeq'), isTrue);
      expect(persist.contains('_landingWriteChain'), isTrue);
      expect(persist.contains('if (seq < _landingWriteSeq) return;'), isTrue,
          reason: 'Lần ghi đã bị lựa chọn mới hơn vượt qua phải bị bỏ, nếu '
              'không bấm nhanh nhiều tab sẽ lưu giá trị cũ sau cùng.');
      expect(
        persist.contains('catch'),
        isTrue,
        reason: 'Hive đóng/đầy đĩa chỉ được log, không ném ra UI.',
      );
      expect(
        persist.substring(0, persist.indexOf('void _setPrimaryTab')).contains('setState'),
        isFalse,
        reason: 'Chuỗi ghi không được setState/chạm context: nó có thể chạy '
            'tiếp sau khi State bị dispose.',
      );
    });
  });
}
