// THU-30 · MEMORY-REVIEW-AUDIT-001 — quan sát 2 (Knowledge graph «Ôn tập»).
//
// Trước sửa: nút «Ôn tập» trong chi tiết node graph gọi
// `Navigator.pushNamed(context, '/review')` nhưng MaterialApp chính không
// đăng ký route tên '/review' (không có `routes`/`onGenerateRoute`/`onUnknownRoute`)
// ⇒ bấm chỉ đóng sheet rồi im lặng — không mở ReviewTab.
//
// Sau sửa: đóng sheet rồi phát `ShellNavigationRequest.openTool('review')` —
// cùng cầu shell mà MainShell dùng cho quick actions (`_handleTool('review')`
// đẩy `ReviewTab`). Test này khẳng định yêu cầu điều hướng được phát ra đúng
// tool 'review' (không có MainShell trong host nên notifier giữ nguyên giá trị).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:in4up/core/navigation/shell_navigation_request.dart';
import 'package:in4up/l10n/app_localizations.dart';
import 'package:in4up/models/word_entry.dart';
import 'package:in4up/providers/vocabulary_provider.dart';
import 'package:in4up/screens/tools/word_list/knowledge_graph_screen.dart';
import 'package:provider/provider.dart';

class _TestVocabularyProvider extends VocabularyProvider {
  void changed() => notifyListeners();
}

WordEntry _word(String id, {String? text}) => WordEntry(
      id: id,
      word: text ?? id,
      meaning: 'meaning $id',
      language: 'en',
      understand: 0.2,
      listen: 0.2,
      read: 0.2,
    );

Widget _host(VocabularyProvider provider, Widget child) {
  return ChangeNotifierProvider<VocabularyProvider>.value(
    value: provider,
    child: MaterialApp(
      locale: const Locale('vi'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData.dark(),
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;

  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('in4up_graph_review_test');
    Hive.init(directory.path);
    await VocabularyProvider.ensureBoxOpen();
    await Hive.openBox('settings');
  });

  tearDownAll(() {
    if (directory.existsSync()) directory.deleteSync(recursive: true);
  });

  tearDown(() {
    ShellNavigationRequest.pending.value = null;
    ShellNavigationRequest.pendingToolId.value = null;
  });

  testWidgets(
    'graph node detail «Ôn tập» pops the sheet and requests shell tool review (was: dead /review named route)',
    (tester) async {
      final provider = _TestVocabularyProvider()
        ..allWords.addAll([_word('w0', text: 'word0'), _word('w1', text: 'word1')]);
      await tester.pumpWidget(_host(provider, const KnowledgeGraphScreen()));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('knowledge_graph_node_w0')));
      await tester.pumpAndSettle();
      expect(find.text('Ôn tập'), findsOneWidget);
      await tester.ensureVisible(find.text('Ôn tập'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Ôn tập'));
      await tester.pumpAndSettle();

      // Sheet đã đóng và yêu cầu mở tool 'review' đã phát tới shell.
      expect(find.text('Ôn tập'), findsNothing);
      expect(ShellNavigationRequest.pending.value, ShellNavigationTarget.tool);
      expect(ShellNavigationRequest.pendingToolId.value, 'review');
      provider.dispose();
    },
  );
}
