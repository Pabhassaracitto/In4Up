import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/language/app_ui_translations.dart';
import 'package:in4up/features/mascot/mascot_action_policy.dart';
import 'package:in4up/features/mascot/mascot_intent_registry.dart';
import 'package:in4up/features/mascot/mascot_recent_pdf_action.dart';
import 'package:in4up/features/mascot/shell_action_hub.dart';
import 'package:in4up/screens/read_mode/models/recent_file.dart';
import 'package:in4up/screens/read_mode/services/recent_files_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late String path;
  late RecentFile latest;
  late RecentFile older;
  final now = DateTime.utc(2026, 12, 3);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    RecentFilesService().invalidateCache();
    root = await Directory.systemTemp.createTemp('sara-recent-pdf-');
    path = '${root.path}/last.pdf';
    await File(path).writeAsString('%PDF-1.7\n${'0' * 160}');
    latest = RecentFile(
      id: 'latest',
      title: 'Actual latest book',
      type: RecentFileType.localPdf,
      localPath: path,
      lastOpened: now,
      lastReadLine: 99,
      totalLines: 200,
    );
    older = RecentFile(
      id: 'older',
      title: 'Older book',
      type: RecentFileType.localPdf,
      localPath: '${root.path}/old.pdf',
      lastOpened: now.subtract(const Duration(days: 1)),
    );
    await File(older.localPath!).writeAsString('%PDF-1.7\n${'0' * 160}');
  });
  tearDown(() async {
    RecentFilesService().invalidateCache();
    await root.delete(recursive: true);
  });

  test('VI/EN exact grammar selects recent PDF, not the file picker', () {
    for (final command in [
      'Mở lại PDF gần nhất!',
      'mo lai tep pdf gan nhat',
      'reopen last PDF',
      'reopen latest pdf',
    ]) {
      expect(MascotActionPolicy.direct(command)?.id, 'pdf_reopen_recent');
    }
    expect(MascotActionPolicy.direct('mở PDF')?.id, 'pdf_reader');
    for (final command in [
      'mở lại',
      'reopen',
      'mở lại sách',
      'đừng mở lại PDF gần nhất',
      'do not reopen last pdf',
      '"reopen last pdf"',
      'reopen last pdf?',
      'how to reopen last pdf',
      'reopen last pdf and play audio',
      'reopen last pdf page 25',
      'mở lại PDF gần nhất trang 25',
      'reopen book Dhammapada',
    ]) {
      expect(MascotActionPolicy.direct(command), isNull, reason: command);
    }
  });

  test(
    'sorts a copy, ignores newer text/cloud and keeps recorded identity',
    () async {
      final text = RecentFile(
        id: 'text',
        title: 'Not a PDF',
        type: RecentFileType.localText,
        localPath: '${root.path}/text.txt',
        lastOpened: now.add(const Duration(days: 1)),
      );
      final cloud = RecentFile(
        id: 'cloud',
        title: 'Remote PDF',
        type: RecentFileType.cloud,
        cloudId: 'real-cloud-entry',
        lastOpened: now.add(const Duration(days: 2)),
      );
      final entries = List<RecentFile>.unmodifiable([
        older,
        cloud,
        latest,
        text,
      ]);
      RecentFile? opened;
      final result = await executeMascotRecentPdf(
        loadRecentFiles: () async => entries,
        openViewer: (file) async {
          opened = file;
        },
        isCurrent: () => true,
      );
      expect(result, MascotActionStatus.opened);
      expect(identical(opened, latest), isTrue);
      expect(opened!.localPath, path);
      expect(opened!.lastReadLine, 99);
      expect(entries.first, same(older));
    },
  );

  test(
    'real recent-file service loads persisted records and preserves metadata',
    () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('in4up_read_recent_v1', [
        jsonEncode(older.toJson()),
        jsonEncode(latest.toJson()),
      ]);
      RecentFile? opened;
      expect(
        await executeMascotRecentPdf(
          loadRecentFiles: RecentFilesService().getAll,
          openViewer: (file) async {
            opened = file;
          },
          isCurrent: () => true,
        ),
        MascotActionStatus.opened,
      );
      expect(opened!.id, latest.id);
      expect(opened!.title, latest.title);
      expect(opened!.localPath, path);
      expect(opened!.lastReadLine, latest.lastReadLine);
    },
  );

  test(
    'empty history is unsupported, never opens a picker or viewer',
    () async {
      expect(
        await executeMascotRecentPdf(
          loadRecentFiles: () async => [],
          openViewer: (_) async => fail('no file to open'),
          isCurrent: () => true,
        ),
        MascotActionStatus.unsupported,
      );
    },
  );

  for (final failure in ['missing', 'invalid', 'empty-path']) {
    test(
      '$failure newest PDF fails instead of silently opening an older book',
      () async {
        if (failure == 'missing') await File(path).delete();
        if (failure == 'invalid') await File(path).writeAsString('not a PDF');
        final newest = failure == 'empty-path'
            ? latest.copyWith(localPath: '')
            : latest;
        expect(
          await executeMascotRecentPdf(
            loadRecentFiles: () async => [older, newest],
            openViewer: (_) async => fail('must not fall back'),
            isCurrent: () => true,
          ),
          MascotActionStatus.failed,
        );
      },
    );
  }

  test(
    'equal latest timestamps for different books need user choice',
    () async {
      expect(
        await executeMascotRecentPdf(
          loadRecentFiles: () async => [
            latest,
            older.copyWith(lastOpened: now),
          ],
          openViewer: (_) async => fail('ambiguous book'),
          isCurrent: () => true,
        ),
        MascotActionStatus.unsupported,
      );
    },
  );

  test('load and viewer errors are failed receipts', () async {
    expect(
      await executeMascotRecentPdf(
        loadRecentFiles: () async => throw StateError('storage unavailable'),
        openViewer: (_) async => fail('must not open'),
        isCurrent: () => true,
      ),
      MascotActionStatus.failed,
    );
    expect(
      await executeMascotRecentPdf(
        loadRecentFiles: () async => [latest],
        openViewer: (_) async => throw StateError('navigation failed'),
        isCurrent: () => true,
      ),
      MascotActionStatus.failed,
    );
  });

  test('stale turn cannot start loading', () async {
    expect(
      await executeMascotRecentPdf(
        loadRecentFiles: () async => fail('must not load'),
        openViewer: (_) async => fail('must not open'),
        isCurrent: () => false,
      ),
      MascotActionStatus.cancelled,
    );
  });

  test('cancellation while loading blocks navigation', () async {
    final pending = Completer<List<RecentFile>>();
    var current = true;
    final action = executeMascotRecentPdf(
      loadRecentFiles: () => pending.future,
      openViewer: (_) async => fail('stale turn'),
      isCurrent: () => current,
    );
    current = false;
    pending.complete([latest]);
    expect(await action, MascotActionStatus.cancelled);
  });

  test(
    'cancellation before viewer acknowledgement cannot report opened',
    () async {
      final pushed = Completer<void>();
      var current = true;
      expect(
        await executeMascotRecentPdf(
          loadRecentFiles: () async => [latest],
          openViewer: (_) async {
            current = false;
            pushed.complete();
          },
          isCurrent: () => current,
        ),
        MascotActionStatus.cancelled,
      );
      expect(pushed.isCompleted, isTrue);
    },
  );

  test('hub routes recent PDFs through the guarded typed host', () async {
    final action = MascotIntentRegistry.byId('pdf_reopen_recent')!;
    final host = ShellActionCallbacks(
      onSetListenMode: (_) {},
      onSetReadMode: (_) {},
      onHandleTool: (_) async => fail('not legacy dispatch'),
      onExecuteTool: (id, current) => executeMascotRecentPdf(
        loadRecentFiles: () async => [latest],
        openViewer: (file) async {
          expect(file.localPath, path);
        },
        isCurrent: current,
      ),
    );
    ShellActionHub.instance.attach(host);
    try {
      expect(
        (await ShellActionHub.instance.execute(action)).status,
        MascotActionStatus.opened,
      );
    } finally {
      ShellActionHub.instance.detach(host);
    }
  });

  test(
    'reopen and import PDF share the same in-flight operation guard',
    () async {
      final pending = Completer<MascotActionStatus>();
      var entered = 0;
      final host = ShellActionCallbacks(
        onSetListenMode: (_) {},
        onSetReadMode: (_) {},
        onHandleTool: (_) async {},
        onExecuteTool: (_, __) {
          entered++;
          return pending.future;
        },
      );
      ShellActionHub.instance.attach(host);
      try {
        final first = ShellActionHub.instance.execute(
          MascotIntentRegistry.byId('pdf_reader')!,
        );
        final duplicate = await ShellActionHub.instance.execute(
          MascotIntentRegistry.byId('pdf_reopen_recent')!,
        );
        expect(duplicate.status, MascotActionStatus.unsupported);
        expect(entered, 1);
        pending.complete(MascotActionStatus.cancelled);
        await first;
        expect(
          (await ShellActionHub.instance.execute(
            MascotIntentRegistry.byId('pdf_reopen_recent')!,
          )).status,
          MascotActionStatus.cancelled,
        );
        expect(entered, 2);
      } finally {
        if (!pending.isCompleted)
          pending.complete(MascotActionStatus.cancelled);
        ShellActionHub.instance.detach(host);
      }
    },
  );

  test('new action label is localized in all priority locales', () {
    final label = MascotIntentRegistry.byId('pdf_reopen_recent')!.label;
    for (final locale in ['en', 'hi', 'zh', 'zh_TW', 'si', 'my', 'th', 'ja']) {
      expect(
        AppUITranslations.translate(label, locale),
        isNot(label),
        reason: locale,
      );
    }
  });

  test('shell leaves bookmark/page restoration to the existing PDF viewer', () {
    final source = File('lib/screens/main_shell.dart').readAsStringSync();
    final start = source.indexOf("if (id == 'pdf_reopen_recent')");
    final end = source.indexOf("if (id == 'pdf_reader')", start);
    expect(start, greaterThan(0));
    final host = source.substring(start, end);
    expect(host, contains('loadRecentFiles: RecentFilesService().getAll'));
    expect(host, contains('pdfPath: file.localPath!'));
    expect(host, contains('addOrUpdate(file, requirePersistence: true)'));
    expect(host, isNot(contains('initialPageIndex:')));
    expect(host, isNot(contains('RecentFile.fromLocalPdf')));
    expect(host, isNot(contains('FilePicker')));
  });
}
