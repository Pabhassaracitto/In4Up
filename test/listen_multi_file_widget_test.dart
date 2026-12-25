// test/listen_multi_file_widget_test.dart
//
// LISTEN-MULTI-FILE-001 (THƯ-38) — picker → import bền vững → hàng đợi tab Nghe
// + widget thông báo & i18n. Đăng ký vào `test/listen_queue_widget_test.dart`
// (có trong ma trận listen_queue_tests.yml và app_analyze.yml).
//
// Chú ý fakeAsync: PlayerProvider và AudioImportService chạy I/O thật + stream
// trong real zone (tạo ở setUp ngoài fakeAsync) ⇒ mọi await thật trong
// testWidgets phải đi qua `tester.runAsync`, như `pumpQueue` của file host.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/l10n/app_localizations.dart';
import 'package:in4up/models/audio_queue_item.dart';
import 'package:in4up/providers/player_provider.dart';
import 'package:in4up/screens/listen_mode/services/recent_audio_service.dart';
import 'package:in4up/screens/listen_mode/services/unified_audio_import_service.dart';
import 'package:in4up/services/audio_import_service.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_queue_player.dart';

void main() => registerListenMultiFileWidgetTests();

void registerListenMultiFileWidgetTests() {
  TestWidgetsFlutterBinding.ensureInitialized();

  AudioQueueItem track(String name) => AudioQueueItem(
        source: 'https://example.test/$name.mp3',
        title: name,
      );

  Future<void> flushEvents() => Future<void>.delayed(Duration.zero);

  group('LISTEN-MULTI-FILE-001 — picker, import bền vững, widget thông báo', () {
    late Directory docsDir;
    late Directory pickerCache;
    late FakeQueueAudio audio;
    late FakeQueueStorage storage;
    late PlayerProvider player;
    late List<PickedAudioFile>? Function() pickerResult;
    late UnifiedAudioImportService service;

    /// Tạo tệp giả trong thư mục `cache/` (volatile) để bắt buộc copy vào
    /// `audio_imports/` theo đúng quy tắc SHADOW-FILE-001.
    File writePicked(String name, int seed) {
      final file = File(p.join(pickerCache.path, name));
      file.writeAsBytesSync(
        List<int>.generate(256, (i) => (seed + i) % 251),
        flush: true,
      );
      return file;
    }

    Future<void> pumpApp(WidgetTester tester,
        {Locale locale = const Locale('vi')}) async {
      await tester.pumpWidget(
        ChangeNotifierProvider<PlayerProvider>.value(
          value: player,
          child: MaterialApp(
            locale: locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: const Scaffold(body: SizedBox.shrink()),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    String snackBarText(WidgetTester tester) => tester
        .widgetList<RichText>(find.descendant(
          of: find.byType(SnackBar),
          matching: find.byType(RichText),
        ))
        .map((r) => r.text.toPlainText())
        .join(' ');

    Future<bool?> pick(WidgetTester tester, BuildContext context) =>
        tester.runAsync(() => service.pickAndPlayAudio(context));

    Future<void> settleQueue(WidgetTester tester) async {
      await tester.runAsync(() async {
        await flushEvents();
        await player.queueIdle;
        await flushEvents();
      });
      await tester.pump();
    }

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      final recent = RecentAudioService();
      recent.invalidateCache();
      await recent.clearAll();

      docsDir = Directory.systemTemp.createTempSync('listen_multi_file_docs_');
      // Đường dẫn chứa `/cache/` ⇒ AudioImportService.isVolatilePath = true.
      pickerCache = Directory(p.join(docsDir.path, 'cache', 'picker'))
        ..createSync(recursive: true);

      audio = FakeQueueAudio();
      storage = FakeQueueStorage();
      player = PlayerProvider(
        audioService: audio,
        storage: storage,
        initializeSttService: false,
        loadCachedLrc: false,
      );
      pickerResult = () => null;
      service = UnifiedAudioImportService(
        audioImportService: AudioImportService(
          appDocumentsDirOverride: () async => docsDir,
        ),
        pickFiles: ({required bool allowMultiple}) async => pickerResult(),
      );
    });

    tearDown(() async {
      player.dispose();
      await flushEvents();
      await RecentAudioService().clearAll();
      try {
        docsDir.deleteSync(recursive: true);
      } catch (_) {}
    });

    testWidgets('hủy picker (0 tệp): không đổi hàng đợi, không hiện thông báo',
        (tester) async {
      await tester.runAsync(() async {
        await player.startQueue([track('a')]);
        await flushEvents();
        await player.queueIdle;
      });
      await pumpApp(tester);
      pickerResult = () => null; // cancel
      final context = tester.element(find.byType(Scaffold));

      final ok = await pick(tester, context);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(ok, isFalse);
      expect(player.queueItems.map((e) => e.title), ['a']);
      expect(player.queueIndex, 0);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('chọn nhiều tệp khi đang phát: nối cuối đúng thứ tự, không dừng bài',
        (tester) async {
      final f1 = writePicked('one.mp3', 1);
      final f2 = writePicked('two.mp3', 2);
      final f3 = writePicked('three.mp3', 3);
      await tester.runAsync(() async {
        await player.startQueue([track('a')]);
        await flushEvents();
        await player.queueIdle;
      });
      await pumpApp(tester);
      final loadsBefore = List<String>.from(audio.loads);
      final playsBefore = List<String?>.from(audio.plays);
      // Thứ tự chọn cố ý không theo alphabet để kiểm thứ tự hàng đợi.
      pickerResult = () => [
            (path: f3.path, name: 'three.mp3'),
            (path: f1.path, name: 'one.mp3'),
            (path: f2.path, name: 'two.mp3'),
          ];
      final context = tester.element(find.byType(Scaffold));

      final ok = await pick(tester, context);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(ok, isTrue);
      expect(player.queueItems.map((e) => e.title), ['a', 'three', 'one', 'two']);
      expect(player.queueIndex, 0);
      expect(player.currentSongPath, 'https://example.test/a.mp3');
      expect(audio.loads, loadsBefore); // không nạp lại, không dừng bài
      expect(audio.plays, playsBefore);
      expect(audio.stops, 0);
      expect(
        player.queueItems
            .skip(1)
            .every((e) => e.source.startsWith(p.join(docsDir.path, 'audio_imports'))),
        isTrue,
      );
      expect(snackBarText(tester), contains('Đã thêm 3 bài vào danh sách phát'));

      // Chuyển bài lần lượt theo đúng thứ tự đã chọn.
      audio.complete();
      await settleQueue(tester);
      expect(player.queueIndex, 1);
      expect(player.currentSongPath, player.queueItems[1].source);
      audio.complete();
      await settleQueue(tester);
      expect(player.queueIndex, 2);
    });

    testWidgets('trùng tệp: dedup nội dung theo quy tắc hiện có, vẫn xếp hàng',
        (tester) async {
      final f1 = writePicked('same.mp3', 7);
      await tester.runAsync(() async {
        await player.startQueue([track('a')]);
        await flushEvents();
        await player.queueIdle;
      });
      await pumpApp(tester);
      pickerResult = () => [
            (path: f1.path, name: 'same.mp3'),
            (path: f1.path, name: 'same.mp3'),
          ];
      final context = tester.element(find.byType(Scaffold));

      expect(await pick(tester, context), isTrue);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(player.queueItems.map((e) => e.title), ['a', 'same', 'same']);
      expect(player.queueItems[1].source, player.queueItems[2].source);
      final imports = Directory(p.join(docsDir.path, 'audio_imports'));
      expect(
        imports.listSync().whereType<File>().length,
        1,
        reason: 'cùng nội dung → reuse, không nhân bản trên đĩa',
      );
      expect(snackBarText(tester), contains('Đã thêm 2 bài vào danh sách phát'));
    });

    testWidgets('một tệp hỏng/mất quyền: bỏ qua tệp đó, báo rõ, giữ hàng cũ',
        (tester) async {
      final good = writePicked('good.mp3', 11);
      await tester.runAsync(() async {
        await player.startQueue([track('a')]);
        await flushEvents();
        await player.queueIdle;
      });
      await pumpApp(tester);
      pickerResult = () => [
            (path: good.path, name: 'good.mp3'),
            (path: '/nonexistent/locked.mp3', name: 'locked.mp3'),
          ];
      final context = tester.element(find.byType(Scaffold));

      expect(await pick(tester, context), isTrue);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(player.queueItems.map((e) => e.title), ['a', 'good']);
      expect(player.queueIndex, 0);
      expect(snackBarText(tester), contains('Đã thêm 1 bài vào danh sách phát'));
      expect(snackBarText(tester), contains('Bỏ qua 1 tệp không đọc được'));
    });

    testWidgets('mọi tệp đều lỗi: hiện thông báo lỗi, không đổi hàng đợi',
        (tester) async {
      await tester.runAsync(() async {
        await player.startQueue([track('a')]);
        await flushEvents();
        await player.queueIdle;
      });
      await pumpApp(tester);
      pickerResult = () => [(path: '/nonexistent/x.mp3', name: 'x.mp3')];
      final context = tester.element(find.byType(Scaffold));

      expect(await pick(tester, context), isFalse);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(player.queueItems.map((e) => e.title), ['a']);
      expect(
        snackBarText(tester),
        contains('Không lưu được file audio vào thư viện — vui lòng thử lại.'),
      );
    });

    testWidgets('chưa có bài đang phát: phát bài đầu, xếp các bài còn lại theo thứ tự',
        (tester) async {
      final f1 = writePicked('first.mp3', 21);
      final f2 = writePicked('second.mp3', 22);
      await pumpApp(tester);
      pickerResult = () => [
            (path: f1.path, name: 'first.mp3'),
            (path: f2.path, name: 'second.mp3'),
          ];
      final context = tester.element(find.byType(Scaffold));

      expect(await pick(tester, context), isTrue);
      await settleQueue(tester);
      await tester.pump();

      expect(player.queueItems.map((e) => e.title), ['first', 'second']);
      expect(player.currentSongPath, player.queueItems.first.source);
      expect(audio.plays.last, player.queueItems.first.source);
      expect(snackBarText(tester), contains('Đã thêm 2 bài vào danh sách phát'));
    });

    testWidgets('widget thông báo dịch đủ ngôn ngữ (i18n)', (tester) async {
      const locales = [
        Locale('en'), Locale('hi'), Locale('zh'), Locale('zh', 'TW'),
        Locale('si'), Locale('my'), Locale('th'), Locale('ja'),
      ];
      for (final locale in locales) {
        await pumpApp(tester, locale: locale);
        final context = tester.element(find.byType(Scaffold));
        ScaffoldMessenger.of(context).clearSnackBars();
        showAudioQueueAddedSnack(context, added: 2, skipped: 1);
        await tester.pump();
        expect(find.byType(SnackBar), findsOneWidget);
        final snackText = tester
            .widget<RichText>(find.descendant(
              of: find.byType(SnackBar),
              matching: find.byType(RichText),
            ).first)
            .text
            .toPlainText();
        expect(snackText, contains('2'));
        expect(snackText, contains('1'));
        expect(snackText, isNot(contains('Đã thêm')));
        expect(snackText, isNot(contains('Bỏ qua')));
      }
    });
  });
}
