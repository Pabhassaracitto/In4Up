import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/mascot/mascot_tutor.dart';
import 'package:in4up/features/mascot/widgets/mascot_chat_sheet.dart';

void main() {
  testWidgets('quiz keeps its questions when the due list changes', (tester) async {
    const first = MascotTutorWord(id: '1', word: 'one', meaning: 'alpha');
    const second = MascotTutorWord(id: '2', word: 'two', meaning: 'beta');
    var due = <MascotTutorWord>[first, second];
    final graded = <String>[];
    late StateSetter rebuild;
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('vi'),
      supportedLocales: const [Locale('vi')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(body: StatefulBuilder(
      builder: (context, setState) {
        rebuild = setState;
        return MascotQuizCard(
          words: due,
          onClose: () {},
          onGraded: (word, grade) {
            graded.add(word.id);
            rebuild(() => due = [second]);
          },
        );
      },
    ))));
    await tester.enterText(find.byType(TextField), 'alpha');
    await tester.tap(find.text('Chấm'));
    await tester.pump();
    expect(find.text('one'), findsOneWidget);
    expect(find.text('two'), findsNothing);
    await tester.tap(find.text('Từ tiếp'));
    await tester.pump();
    expect(find.text('two'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'beta');
    await tester.tap(find.text('Chấm'));
    await tester.pump();
    await tester.tap(find.text('Từ tiếp'));
    await tester.pump();
    expect(find.text('Hoàn thành quiz'), findsOneWidget);
    expect(graded, ['1', '2']);
  });
}
