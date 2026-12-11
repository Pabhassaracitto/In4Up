import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/models/read_background.dart';

void main() {
  test('explicit reader backgrounds round-trip by stable name', () {
    for (final background in ReadBackground.values) {
      expect(ReadBackground.fromStorage(background.name), background);
    }
  });

  test('missing or unknown preference preserves legacy appearance', () {
    expect(ReadBackground.fromStorage(null), isNull);
    expect(ReadBackground.fromStorage('unknown'), isNull);
    expect(ReadBackground.fromStorage(''), isNull);
  });
}
