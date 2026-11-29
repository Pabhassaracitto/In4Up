// test/mascot/mascot_bubble_visibility_test.dart
//
// MASCOT-004 nâng cấp (bug máy thật 2026-11-29: ẩn linh vật rồi không còn
// đường mở lại) — test vòng đời singleton: mặc định hiện · «Ẩn linh vật»
// ghi false · prefs bền · Cài đặt bật lại true. Đọc prefs QUA Hive thật
// (pattern linux_shell_regression: Hive.init temp + openBox 'settings').

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:in4up/features/mascot/mascot_bubble_visibility.dart';
import 'package:in4up/services/storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('mascot_bubble_vis_');
    Hive.init(tempDir.path);
    await Hive.openBox<dynamic>('settings');
  });

  tearDownAll(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  group('MASCOT-004 MascotBubbleVisibility', () {
    test('mặc định HIỆN — Sara không bao giờ mất vì lỗi dữ liệu', () {
      final vis = MascotBubbleVisibility.instance;
      vis.debugReset();
      expect(vis.visible, isTrue);
    });

    test('«Ẩn linh vật» (setVisible false) → ẩn + prefs bền false', () async {
      final vis = MascotBubbleVisibility.instance;
      vis.debugReset();

      var notified = 0;
      void listener() => notified++;
      vis.addListener(listener);
      addTearDown(() => vis.removeListener(listener));

      await vis.setVisible(false);
      expect(vis.visible, isFalse);
      expect(notified, 1, reason: 'listener phải được báo để main_shell gạch');
      expect(
        StorageService()
            .getSetting<bool>(kMascotBubbleVisiblePrefKey, defaultValue: true),
        isFalse,
        reason: 'prefs phải bền — restart app vẫn ẩn cho đến khi bật lại',
      );
    });

    test('Cài đặt bật lại (setVisible true) → hiện + prefs bền true', () async {
      final vis = MascotBubbleVisibility.instance;
      await vis.setVisible(false);
      expect(vis.visible, isFalse);

      await vis.setVisible(true);
      expect(vis.visible, isTrue);
      expect(
        StorageService()
            .getSetting<bool>(kMascotBubbleVisiblePrefKey, defaultValue: false),
        isTrue,
      );
    });

    test('load() đọc lại đúng giá trị prefs (khởi động app lần sau)', () async {
      final vis = MascotBubbleVisibility.instance;
      await vis.setVisible(false);
      vis.debugReset(visible: true); // mô phỏng tiến trình mới (field reset)
      expect(vis.visible, isTrue);

      vis.load();
      expect(vis.visible, isFalse,
          reason: 'prefs false phải thắng — đúng lựa chọn người dùng');
    });

    test('load() khi box chưa mở → mặc định HIỆN (không bao giờ mất Sara)',
        () async {
      final vis = MascotBubbleVisibility.instance;
      await vis.setVisible(false);
      vis.debugReset(visible: false);
      // Đóng ĐÚNG box settings (Hive.close() toàn cục không nhận tên box).
      await Hive.box('settings').close();

      vis.load();
      expect(vis.visible, isTrue,
          reason: 'lỗi/không có lưu trữ ⇒ lỗi an toàn về phía HIỆN Sara');

      await Hive.openBox<dynamic>('settings');
    });

    test('setVisible cùng giá trị → không notify thừa', () async {
      final vis = MascotBubbleVisibility.instance;
      vis.debugReset(visible: true);
      var notified = 0;
      void listener() => notified++;
      vis.addListener(listener);
      addTearDown(() => vis.removeListener(listener));

      await vis.setVisible(true);
      expect(notified, 0, reason: 'trạng thái không đổi ⇒ không báo');
    });
  });
}
