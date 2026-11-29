import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/cabin/services/cabin_shadowing_audio.dart';

void main() {
  test('scratch cleanup removes only the owned folder, never source or sibling', () async {
    final root = await Directory.systemTemp.createTemp('cabin_shadowing_test_');
    try {
      final source = File('${root.path}/saved_session.wav');
      await source.writeAsBytes(List.filled(100, 0));
      final first = await CabinLocalShadowingFiles.createIn(root);
      final second = await CabinLocalShadowingFiles.createIn(root);
      expect(first.takePath, isNot(second.takePath));
      expect(await first.hasTake(), isFalse);
      await File(first.takePath).writeAsBytes(List.filled(44, 0));
      expect(await first.hasTake(), isFalse);
      await File(first.takePath).writeAsBytes(List.filled(100, 0));
      await File(second.takePath).writeAsBytes(List.filled(100, 0));
      expect(await first.hasTake(), isTrue);
      await first.delete();
      await first.delete();
      expect(await File(first.takePath).exists(), isFalse);
      expect(await source.exists(), isTrue);
      expect(await second.hasTake(), isTrue);
      await second.delete();
    } finally {
      await root.delete(recursive: true);
    }
  });
}
