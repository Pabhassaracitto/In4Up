import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/pdf_reader/diagnostics/pdf_diagnostics.dart';

void main() {
  testWidgets('diagnostics show only sanitized code locations and are local', (tester) async {
    final previous = FlutterError.onError;
    addTearDown(() { FlutterError.onError = previous; PdfDiagnostics.leaveReader(); });
    // Prevent the synthetic framework error from failing this test.
    FlutterError.onError = (_) {};
    PdfDiagnostics.install(enabledForTest: true);
    PdfDiagnostics.enterReader();
    await tester.pumpWidget(const MaterialApp(home: PdfDiagnosticOverlay(child: SizedBox.expand())));
    FlutterError.reportError(FlutterErrorDetails(
      exception: StateError('private PDF text /data/user/example.pdf'),
      stack: StackTrace.fromString('#0 fn (package:in4up/features/pdf_reader/reader.dart:12:4)\n#1 /data/private.pdf'),
    ));
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('Chẩn đoán PDF'), findsOneWidget);
    expect(find.textContaining('reader.dart:12:4'), findsOneWidget);
    expect(PdfDiagnostics.message.value, isNot(contains('private')));
    expect(PdfDiagnostics.message.value, isNot(contains('example.pdf')));
    await tester.tap(find.text('Đóng thông báo'));
    await tester.pump();
    expect(find.textContaining('Chẩn đoán PDF'), findsNothing);
  });
}
