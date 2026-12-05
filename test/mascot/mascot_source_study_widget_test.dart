import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/features/mascot/mascot_live_document.dart';
import 'package:in4up/features/mascot/mascot_source_study.dart';
import 'package:in4up/features/mascot/widgets/mascot_source_citation.dart';
import 'package:in4up/features/mascot/widgets/mascot_study_sheet.dart';
import 'package:in4up/features/mascot/shell_action_hub.dart';
import 'package:in4up/models/vocab_context.dart';

void main() {
  final source = MascotDocumentSelection(
    'Mindfulness supports concentration.',
    VocabContext.fromPdf(
      fileName: 'Trang chủ',
      page: 2,
      pdfPath: '/book.pdf',
      pageIndexHint: 1,
      surroundingText: 'Mindfulness supports concentration.',
    ),
  );

  testWidgets(
    'source title/excerpt are raw content; reveal disabled without live capability',
    (tester) async {
      final citation = MascotSourceCitation.fromSelection('Trang chủ', source);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          home: Scaffold(body: MascotSourceCitationView(citation: citation)),
        ),
      );
      expect(find.text('Trang chủ · 2', findRichText: true), findsOneWidget);
      expect(find.text(source.text), findsOneWidget);
      expect(
        tester
            .widget<TextButton>(
              find.byKey(const ValueKey('sara-source-reveal')),
            )
            .onPressed,
        isNull,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('reveal failure stays truthful and retryable', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MascotSourceCitationView(
            citation: MascotSourceCitation.fromSelection('Book', source),
            onReveal: () async {
              calls++;
              return false;
            },
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('sara-source-reveal')));
    await tester.pump();
    expect(calls, 1);
    expect(find.byType(SnackBar), findsOneWidget);
    expect(
      tester
          .widget<TextButton>(find.byKey(const ValueKey('sara-source-reveal')))
          .onPressed,
      isNotNull,
    );
  });

  testWidgets(
    'review then attempt/reveal; saving is explicit and dismissal is not success',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(500, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final saves = <String>[];
      var accept = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: MascotStudySheet(
              title: 'Book',
              selection: source,
              onSave: (word, current) async {
                expect(current(), isTrue);
                saves.add(word);
                return accept
                    ? MascotActionStatus.completed
                    : MascotActionStatus.cancelled;
              },
            ),
          ),
        ),
      );
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      expect(saves, isEmpty);
      await tester.tap(find.byKey(const ValueKey('study-review-0')));
      await tester.pump();
      await tester.ensureVisible(find.byType(FilledButton));
      await tester.tap(find.byType(FilledButton));
      await tester.pump();
      expect(find.byType(TextField), findsOneWidget);
      expect(find.byKey(const ValueKey('study-save-reviewed')), findsNothing);
      await tester.enterText(find.byType(TextField), 'my own answer');
      await tester.tap(find.byType(FilledButton));
      await tester.pump();
      expect(saves, isEmpty);
      await tester.tap(find.byKey(const ValueKey('study-save-reviewed')));
      await tester.pump();
      expect(saves.length, 1);
      expect(
        tester
            .widget<TextButton>(
              find.byKey(const ValueKey('study-save-reviewed')),
            )
            .onPressed,
        isNotNull,
      );
      accept = true;
      await tester.tap(find.byKey(const ValueKey('study-save-reviewed')));
      await tester.pump();
      expect(saves.length, 2);
      expect(
        tester
            .widget<TextButton>(
              find.byKey(const ValueKey('study-save-reviewed')),
            )
            .onPressed,
        isNull,
      );
      expect(saves.every(source.text.contains), isTrue);
      await tester.tap(find.byType(FilledButton));
      await tester.pump();
      expect(find.byType(TextField), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('compact keyboard layout remains scrollable', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MascotStudySheet(
            title: 'Book',
            selection: source,
            onSave: (_, current) async => MascotActionStatus.cancelled,
          ),
        ),
      ),
    );
    expect(find.byType(ListView), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
