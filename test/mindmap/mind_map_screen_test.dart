// THƯ-59 — màn Mindmap: menu ⋮ ở chế độ Dàn ý sửa nhãn và xoá nút
// (widget test). Nhãn qua uiText nên bơm với locale vi.
// Phase 4b (S1) — gắn/mở ảnh, phát/dừng âm thanh với fake picker/player.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/mindmap/mind_map_screen.dart';
import 'package:in4up/features/mindmap/mind_media_picker.dart';
import 'package:in4up/features/mindmap/mind_node_audio.dart';

Future<void> pumpOutline(
  WidgetTester tester, {
  MindNodeAudioPort? audioPort,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: Locale('vi'),
      // Không khai supportedLocales thì MaterialApp mặc định chỉ hỗ trợ
      // en_US và localeOf rơi về en_US — uiText dịch sang tiếng Anh.
      supportedLocales: [Locale('vi'), Locale('en')],
      // Delegate Global* như app thật (main.dart): thiếu chúng thì
      // không có MaterialLocalizations cho locale vi và AppBar ném.
      localizationsDelegates: [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: MindMapScreen(
        title: 'Gốc',
        body: '- A\n- B',
        audioPort: audioPort,
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Dàn ý'));
  await tester.pumpAndSettle();
}

/// Fake player cho widget test (Phase 4b): ghi calls, phát dòng trạng
/// thái qua broadcast stream — controller subscribe và đổi icon.
class _FakeAudioPort implements MindNodeAudioPort {
  _FakeAudioPort({this.sourceLoadable = true});

  final bool sourceLoadable;
  final List<String> calls = <String>[];
  final StreamController<bool> _ctrl = StreamController<bool>.broadcast();
  bool _disposed = false;

  @override
  Future<bool> setSource(String path) async {
    calls.add('setSource:$path');
    return sourceLoadable;
  }

  @override
  Future<void> play() async {
    calls.add('play');
    _ctrl.add(true);
  }

  @override
  Future<void> stop() async {
    calls.add('stop');
    _ctrl.add(false);
  }

  @override
  Future<void> dispose() async {
    // Idempotent: màn hình dispose controller (→ dispose port) và
    // addTearDown đều gọi — tránh double close.
    if (_disposed) return;
    _disposed = true;
    await _ctrl.close();
  }

  @override
  Stream<bool> get playingStream => _ctrl.stream;
}

/// Gán fake picker, khôi phục cũ sau test.
void _stubPicker({
  String? image,
  String? audio,
}) {
  final oi = MindMediaPicker.pickImage;
  final oa = MindMediaPicker.pickAudio;
  MindMediaPicker.pickImage = () async => image;
  MindMediaPicker.pickAudio = () async => audio;
  addTearDown(() {
    MindMediaPicker.pickImage = oi;
    MindMediaPicker.pickAudio = oa;
  });
}

void main() {
  testWidgets('đổi nhãn nút qua menu Dàn ý; gốc không có mục xoá', (
    tester,
  ) async {
    await pumpOutline(tester);

    await tester.tap(find.byIcon(Icons.more_vert).first);
    await tester.pumpAndSettle();
    expect(find.text('Sửa nhãn'), findsOneWidget);
    expect(find.text('Thêm nút con'), findsOneWidget);
    expect(find.text('Xoá nút'), findsNothing, reason: 'gốc không xoá');

    await tester.tap(find.text('Sửa nhãn'));
    // Dialog có TextField: tránh pumpAndSettle (con trỏ nháy).
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final field = find.byType(EditableText).first;
    await tester.tap(field);
    await tester.enterText(field, 'Gốc mới');
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();

    expect(find.text('Gốc mới'), findsOneWidget);
  });

  testWidgets('xoá nút con qua hộp xác nhận', (tester) async {
    await pumpOutline(tester);

    await tester.tap(find.byIcon(Icons.more_vert).at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xoá nút'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Xoá nút này và toàn bộ nhánh con?'), findsOneWidget);
    await tester.tap(find.text('Xoá'));
    await tester.pumpAndSettle();

    expect(find.text('A'), findsNothing);
    expect(find.text('B'), findsOneWidget);
  });

  group('Phase 4b — gắn/mở ảnh, phát/dừng âm thanh', () {
    testWidgets('gắn ảnh qua menu; thumbnail hiện (tệp không tồn tại)',
        (tester) async {
      _stubPicker(image: 'media/fake.png');
      await pumpOutline(tester);

      await tester.tap(find.byIcon(Icons.more_vert).at(1));
      await tester.pumpAndSettle();
      expect(find.text('Gắn ảnh'), findsOneWidget);
      await tester.tap(find.text('Gắn ảnh'));
      await tester.pumpAndSettle();

      // Ảnh ref points đến file không tồn tại ⇒ errorBuilder hiện
      // badge placeholder, không crash.
      expect(find.byIcon(Icons.broken_image), findsOneWidget);
    });

    testWidgets('chạm thumbnail ảnh mất ⇒ báo lỗi nhẹ, không mở dialog',
        (tester) async {
      _stubPicker(image: 'media/missing.png');
      await pumpOutline(tester);

      await tester.tap(find.byIcon(Icons.more_vert).at(1));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Gắn ảnh'));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.broken_image), findsOneWidget);

      await tester.tap(find.byIcon(Icons.broken_image));
      await tester.pumpAndSettle();

      // SnackBar báo lỗi nhẹ, KHÔNG mở viewer (không có Dialog).
      expect(find.text('Không mở được tệp ảnh'), findsOneWidget);
      expect(find.byType(Dialog), findsNothing);
    });

    testWidgets('gắn âm thanh; chạm loa phát, chạm lại dừng (đổi icon)',
        (tester) async {
      _stubPicker(audio: 'media/fake.mp3');
      final port = _FakeAudioPort();
      addTearDown(port.dispose);
      await pumpOutline(tester, audioPort: port);

      await tester.tap(find.byIcon(Icons.more_vert).at(1));
      await tester.pumpAndSettle();
      expect(find.text('Gắn âm thanh'), findsOneWidget);
      await tester.tap(find.text('Gắn âm thanh'));
      await tester.pumpAndSettle();

      // Biểu tượng loa hiện (volume_up).
      expect(find.byIcon(Icons.volume_up), findsOneWidget);

      // Chạm ⇒ phát, icon đổi thành pause.
      await tester.tap(find.byIcon(Icons.volume_up));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.pause), findsOneWidget);
      expect(port.calls, contains('play'));

      // Chạm lại ⇒ dừng, icon về volume_up.
      await tester.tap(find.byIcon(Icons.pause));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.volume_up), findsOneWidget);
      expect(port.calls, contains('stop'));
    });

    testWidgets('âm thanh tệp mất ⇒ báo lỗi nhẹ, không crash, không phát',
        (tester) async {
      _stubPicker(audio: 'media/missing.mp3');
      final port = _FakeAudioPort(sourceLoadable: false);
      addTearDown(port.dispose);
      await pumpOutline(tester, audioPort: port);

      await tester.tap(find.byIcon(Icons.more_vert).at(1));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Gắn âm thanh'));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.volume_up), findsOneWidget);

      await tester.tap(find.byIcon(Icons.volume_up));
      await tester.pumpAndSettle();

      // setSource false ⇒ báo lỗi nhẹ, KHÔNG phát (không có pause).
      expect(find.text('Không mở được tệp âm thanh'), findsOneWidget);
      expect(find.byIcon(Icons.pause), findsNothing);
      expect(port.calls, isNot(contains('play')));
    });

    testWidgets('menu hiện «Bỏ ảnh»/«Bỏ âm thanh» khi đã gắn',
        (tester) async {
      _stubPicker(image: 'media/fake.png', audio: 'media/fake.mp3');
      final port = _FakeAudioPort();
      addTearDown(port.dispose);
      await pumpOutline(tester, audioPort: port);

      // Gắn ảnh: mở sheet, chọn Gắn ảnh (sheet tự đóng sau action).
      await tester.tap(find.byIcon(Icons.more_vert).at(1));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Gắn ảnh'));
      await tester.pumpAndSettle();

      // Gắn âm thanh: mở lại sheet, chọn Gắn âm thanh.
      await tester.tap(find.byIcon(Icons.more_vert).at(1));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Gắn âm thanh'));
      await tester.pumpAndSettle();

      // Mở lại sheet ⇒ cả hai nút gắn đã ⇒ «Bỏ ảnh»/«Bỏ âm thanh».
      await tester.tap(find.byIcon(Icons.more_vert).at(1));
      await tester.pumpAndSettle();
      expect(find.text('Bỏ ảnh'), findsOneWidget);
      expect(find.text('Bỏ âm thanh'), findsOneWidget);
    });
  });
}
