// SYNC-OFFLINE-AUDIT-001 — màn hình khi mất mạng: spinner phải dừng, phải có
// thông báo lỗi và cách thử lại; lưu lại không tạo bản sao trên cloud.

// ignore_for_file: depend_on_referenced_packages

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:in4up/models/word_entry.dart';
import 'package:in4up/providers/vocabulary_provider.dart';
import 'package:in4up/screens/text_library/text_entry_dialog.dart';
import 'package:in4up/services/sync_account_guard.dart';
import 'package:in4up/services/text_library_service.dart';
import 'package:in4up/services/vocab_sync_service.dart';
import 'package:in4up/widgets/sync_account_notice.dart';
import 'package:in4up/widgets/sync_status_badge.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_cloud.dart';

const _library = 'users/user-a/text_library/';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeFirebase firebase;
  late FakeCloud cloud;

  setUpAll(() async {
    firebase = await FakeFirebase.install();
    cloud = firebase.cloud;
    firebase.auth.signIn('user-a');
  });
  setUp(() => firebase.reset());

  final spinner = find.byType(CircularProgressIndicator);

  testWidgets('lưu văn bản lên cloud: hết quay, báo lỗi, lưu lại không nhân đôi',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showDialog<TextLibraryEntry>(
              context: context,
              builder: (_) => const TextEntryDialog(
                initialTitle: 'Bài đọc',
                initialContent: 'Dòng một',
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    cloud.link = CloudLink.silent;
    final save = find.byIcon(Icons.cloud_upload_outlined).last;
    await tester.tap(save);
    await tester.pump(const Duration(seconds: 1));
    expect(spinner, findsOneWidget);
    await tester.pump(const Duration(minutes: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(spinner, findsNothing, reason: 'spinner phải dừng khi mất mạng');
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.byType(TextEntryDialog), findsOneWidget,
        reason: 'nội dung người dùng gõ phải còn đó để lưu lại');

    // Có mạng lại: lệnh cũ tự lên. Người dùng sửa thêm rồi bấm lưu lần nữa.
    cloud.restore();
    await tester.enterText(find.byType(TextFormField).last, 'Dòng một, đã sửa');
    await tester.tap(find.byIcon(Icons.cloud_upload_outlined).last);
    await tester.pumpAndSettle();
    expect(find.byType(TextEntryDialog), findsNothing);
    final saved = cloud.pathsUnder(_library).toList();
    expect(saved, hasLength(1));
    expect(cloud.server[saved.single]!['content'], 'Dòng một, đã sửa');
  });

  testWidgets('thư viện văn bản: mọi thao tác đều kết thúc khi mất mạng',
      (tester) async {
    final library = TextLibraryService();
    cloud.link = CloudLink.silent;
    final entry = TextLibraryEntry(
      id: 'x',
      title: 't',
      content: 'c',
      wordCount: 1,
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );
    var finished = 0;
    Object? added = entry;
    bool? updated, deleted;
    unawaited(library.add(title: 't', content: 'c').then((value) {
      added = value;
      finished++;
    }));
    unawaited(library.update(entry).then((value) {
      updated = value;
      finished++;
    }));
    unawaited(library.delete('x').then((value) {
      deleted = value;
      finished++;
    }));
    await tester.pump(const Duration(minutes: 1));
    await tester.pump();
    expect(finished, 3);
    expect(added, isNull);
    expect(updated, isFalse);
    expect(deleted, isFalse);

    cloud.restore();
    final retry = library.add(title: 't', content: 'c');
    await tester.pump();
    expect(await retry, isNotNull);
    expect(cloud.pathsUnder(_library), hasLength(1),
        reason: 'thử lại cùng nội dung phải ghi vào đúng tài liệu cũ');
  });

  testWidgets('thư viện văn bản: không đọc được danh sách thì màn hình phải biết',
      (tester) async {
    cloud.link = CloudLink.denied;
    final events = <Object>[];
    final watching = TextLibraryService()
        .watchAll()
        .listen(events.add, onError: (Object error) => events.add(error));
    await tester.pump(const Duration(seconds: 1));
    expect(events, hasLength(1),
        reason: 'nuốt lỗi thì StreamBuilder kẹt ở vòng quay chờ mãi');
    expect(events.single, isA<FirebaseException>());
    // Không await: future này thuộc zone thật, đồng hồ giả không đánh thức được.
    unawaited(watching.cancel());
  });

  Future<void> openBoxes() async {
    for (final box in [
      'vocabulary_v2',
      'vocabulary_meta',
      'concept_nodes_v1',
      'vocabulary_output_v1',
      'vocabulary_form_link_ops_v1',
      'vocab_topic_ops_v1', // VOCAB-TOPIC-MANAGE-001: journal xoá/gộp chủ đề
      'vocab_sync_pending',
    ]) {
      await Hive.openBox<String>(box, bytes: Uint8List(0));
    }
    await Hive.openBox<dynamic>('settings', bytes: Uint8List(0));
  }

  testWidgets('nhãn đồng bộ WordList: dữ liệu của tài khoản khác thì phải hỏi',
      (tester) async {
    SharedPreferences.setMockInitialValues(
        {'cloud_sync_owner_uid_v1': 'user-truoc'});
    await openBoxes();
    final word = WordEntry(id: 'w0', word: 'word', meaning: 'nghĩa');
    unawaited(Hive.box<String>('vocabulary_v2')
        .put('w0', jsonEncode(word.toJson())));
    final navigatorKey = GlobalKey<NavigatorState>();
    installSyncAccountPrompt(navigatorKey);
    addTearDown(() => SyncAccountGuard.instance.onFirstBlocked = null);
    final provider = VocabularyProvider();
    unawaited(provider.enableSync('user-a')); // trước frame đầu, như lúc mở app
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: provider,
      child: MaterialApp(
        navigatorKey: navigatorKey,
        home: const Scaffold(body: Center(child: SyncStatusBadge())),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget,
        reason: 'đồng bộ dừng thì phải hỏi, không được im lặng');
    await tester.tap(find.byType(FilledButton)); // Để sau
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.pause_circle_outline), findsOneWidget);
    expect(provider.syncStatus, SyncStatus.otherAccount);
    expect(cloud.writes, 0);

    // Đã trả lời "Để sau": không tự hỏi lại, chỉ còn nhãn để chạm.
    unawaited(provider.syncNow());
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);

    await tester.tap(find.byType(SyncStatusBadge));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
        of: find.byType(AlertDialog), matching: find.byType(TextButton)));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.pause_circle_outline), findsNothing);
    expect(cloud.pathsUnder('users/user-a/vocabulary/'), hasLength(1));

    await tester.pumpWidget(const SizedBox.shrink());
    provider.dispose();
    await tester.pump(const Duration(minutes: 1));
    unawaited(Hive.close());
    await tester.pump();
  });

  testWidgets('nhãn đồng bộ WordList: lỗi thì chạm vào để thử lại',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await openBoxes();
    final provider = VocabularyProvider();
    provider.allWords.add(WordEntry(id: 'w0', word: 'word', meaning: 'nghĩa'));

    cloud.link = CloudLink.silent;
    unawaited(provider.enableSync('user-a'));
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: provider,
      child: const MaterialApp(
        home: Scaffold(body: Center(child: SyncStatusBadge())),
      ),
    ));
    await tester.pump(const Duration(seconds: 1));
    expect(spinner, findsOneWidget);
    await tester.pump(const Duration(minutes: 3));
    await tester.pump();
    expect(spinner, findsNothing);
    expect(find.byIcon(Icons.sync_problem), findsOneWidget);
    expect(tester.getSize(find.byType(SyncStatusBadge)).height,
        greaterThanOrEqualTo(44));

    cloud.restore();
    await tester.tap(find.byType(SyncStatusBadge));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.byIcon(Icons.sync_problem), findsNothing);
    expect(spinner, findsNothing);
    expect(provider.syncStatus, isNot(SyncStatus.error));

    await tester.pumpWidget(const SizedBox.shrink());
    provider.dispose();
    await tester.pump(const Duration(minutes: 1));
    unawaited(Hive.close());
    await tester.pump();
  });
}
