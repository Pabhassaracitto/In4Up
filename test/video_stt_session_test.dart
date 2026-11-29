import 'package:flutter_test/flutter_test.dart';
import 'package:in4up_stt/stt_service_facade.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('disposing a separate video session does not replace the Listen facade', () {
    final listen = SttServiceFacade();
    final video = SttServiceFacade.fileSession();
    expect(identical(listen, video), isFalse);
    video.cancelTranscription();
    video.dispose();
    expect(identical(SttServiceFacade(), listen), isTrue);
    expect(listen.currentProgress.status, SttFacadeStatus.idle);
    listen.dispose();
  });
}
