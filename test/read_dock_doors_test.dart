import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/models/read_chrome_layout.dart';
import 'package:in4up/screens/read_mode/models/read_dock_doors.dart';

void main() {
  group('ReadDockDoor — cửa là dữ liệu, không phải nhánh', () {
    test('đủ 3 cửa, đúng thứ tự đang bày', () {
      expect(kReadDockDoors.map((door) => door.panel).toList(),
          <ReadDockPanel>[
            ReadDockPanel.audio,
            ReadDockPanel.tools,
            ReadDockPanel.display,
          ]);
      expect(kReadDockDoors.map((door) => door.label).toList(),
          <String>['Đọc', 'Công cụ đọc', 'Tùy biến']);
    });

    test('khoá lưu là duy nhất và ổn định theo tên', () {
      final ids = kReadDockDoors.map((door) => door.id).toList();
      expect(ids.toSet().length, ids.length);
      expect(ids, <String>['read.audio', 'read.tools', 'read.display']);
    });

    test('tra cửa theo panel', () {
      expect(readDockDoorOf(ReadDockPanel.tools).label, 'Công cụ đọc');
      expect(readDockDoorOf(ReadDockPanel.display).id, 'read.display');
    });

    test('mọi giá trị enum ReadDockPanel đều có cửa (không cửa mồ côi)', () {
      for (final panel in ReadDockPanel.values) {
        expect(kReadDockDoors.where((door) => door.panel == panel).length, 1,
            reason: 'thiếu cửa cho $panel');
      }
    });
  });

  group('visibleReadDockDoors — giữ nguyên luật cũ', () {
    test('mặc định bày cả 3 cửa', () {
      final layout = ReadChromeLayout.defaults;
      expect(visibleReadDockDoors(layout).length, 3);
    });

    test('nhóm Tùy biến bị ẩn thì tab của nó không bày, còn 2 cửa', () {
      final layout = ReadChromeLayout.defaults
          .copyWith(displayState: ReadChromeGroupState.hidden);
      final doors = visibleReadDockDoors(layout);
      expect(doors.length, 2);
      expect(doors.map((door) => door.panel), isNot(contains(ReadDockPanel.display)));
    });

    test('ẩn Tùy biến KHÔNG làm mất 2 cửa còn lại', () {
      final layout = ReadChromeLayout.defaults
          .copyWith(displayState: ReadChromeGroupState.hidden);
      expect(
        visibleReadDockDoors(layout).map((door) => door.id).toList(),
        <String>['read.audio', 'read.tools'],
      );
    });
  });

  group('resetReadDockLayout — về mặc định nhưng HẸP', () {
    ReadChromeLayout messy() => ReadChromeLayout.defaults.copyWith(
          sourceState: ReadChromeGroupState.expanded,
          toolsState: ReadChromeGroupState.expanded,
          displayState: ReadChromeGroupState.hidden,
          lastPanel: ReadDockPanel.display,
        );

    test('trả 3 nhóm về mặc định và panel về cửa đầu', () {
      final reset = resetReadDockLayout(messy());
      expect(reset.sourceState, ReadChromeLayout.defaults.sourceState);
      expect(reset.toolsState, ReadChromeLayout.defaults.toolsState);
      expect(reset.displayState, ReadChromeLayout.defaults.displayState);
      expect(reset.lastPanel, ReadChromeLayout.defaults.lastPanel);
    });

    test('KHÔNG đụng thiết lập người dùng đặt có chủ ý', () {
      final layout = messy().copyWith(
        toolsPlacement: ReadToolsPlacement.top,
        rememberExpanded: false,
        autoTranslateOnBilingual: false,
        playbackScope: ReadPlaybackScope.currentLine,
        quickSlot: ReadQuickSlot.ipa,
      );
      final reset = resetReadDockLayout(layout);
      expect(reset.toolsPlacement, ReadToolsPlacement.top);
      expect(reset.rememberExpanded, isFalse);
      expect(reset.autoTranslateOnBilingual, isFalse);
      expect(reset.playbackScope, ReadPlaybackScope.currentLine);
      expect(reset.quickSlot, ReadQuickSlot.ipa);
    });

    test('bấm hai lần cho cùng một kết quả (idempotent)', () {
      final once = resetReadDockLayout(messy());
      expect(resetReadDockLayout(once), once);
    });

    test('isReadDockAtDefaults: đúng mặc định ⇒ true; lệch ⇒ false', () {
      expect(isReadDockAtDefaults(ReadChromeLayout.defaults), isTrue);
      expect(isReadDockAtDefaults(messy()), isFalse);
      expect(isReadDockAtDefaults(resetReadDockLayout(messy())), isTrue);
    });

    test('layout mặc định nhưng người dùng đổi quickSlot ⇒ KHÔNG phải mặc định thanh đọc? '
        'phải là mặc định, vì nút này chỉ nói về cách bày thanh', () {
      final layout =
          ReadChromeLayout.defaults.copyWith(quickSlot: ReadQuickSlot.none);
      expect(isReadDockAtDefaults(layout), isTrue);
    });
  });
}
