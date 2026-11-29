import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/cabin/models/cabin_caption.dart';
import 'package:in4up/features/cabin/services/cabin_caption_pair.dart';

CabinCaption caption(String id, String source, [String target = '']) =>
    CabinCaption(id: id, timestamp: DateTime(2026), sourceText: source,
      translatedText: target, sourceLang: 'en', targetLang: 'vi');

void main() {
  test('two rows remain during listening and pending translation', () {
    expect(CabinCaptionPair.fromCaption(null).overlayText, '…\n…');
    expect(CabinCaptionPair.fromCaption(caption('1', 'hello')).overlayText,
        'hello\n…');
    expect(CabinCaptionPair.fromCaption(caption('1', 'hello', 'xin chào')).overlayText,
        'hello\nxin chào');
  });

  test('embedded newlines cannot replace the two rows', () {
    expect(CabinCaptionPair.fromCaption(caption('1', 'a\nb', 'c\nd')).overlayText,
        'a b\nc d');
  });

  test('a late translation cannot overwrite a newer or missing partial', () {
    final submitted = caption('old', 'hello');
    expect(CabinCaptionPair.isCurrent(submitted, 'old'), isTrue);
    expect(CabinCaptionPair.isCurrent(caption('new', 'hello'), 'old'), isFalse);
    expect(CabinCaptionPair.isCurrent(null, 'old'), isFalse);
    expect(CabinCaptionPair.isCurrent(submitted, null), isFalse);
  });
}
