import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/ui/utility_rail/utility_rail_storage.dart';
import 'package:in4up/models/read_chrome_layout.dart';
import 'package:in4up/screens/read_mode/models/read_dock_doors.dart';
import 'package:in4up/screens/read_mode/models/read_dock_rail.dart';

class _FakeStorage implements UtilityRailStorage {
  final Map<String, String?> data = <String, String?>{};

  @override
  Future<String?> read(String key) async => data[key];

  @override
  Future<void> write(String key, String? value) async {
    data[key] = value;
  }
}

ReadDockRail _rail([UtilityRailStorage? storage]) =>
    ReadDockRail.memoryForTest(storage: storage ?? _FakeStorage());

void main() {
  group('ReadDockRail — cửa nội dung thì không gỡ được', () {
    test('đủ 3 cửa, đều nằm ở hàng ngoài', () {
      final rail = _rail();
      expect(rail.outside.map((item) => item.id).toList(),
          <String>['read.audio', 'read.tools', 'read.display']);
      expect(rail.inside, isEmpty);
    });

    test('gỡ cửa bị chặn + có lý do, cửa vẫn còn', () {
      final rail = _rail();
      expect(rail.unpin('read.tools'), isFalse);
      expect(rail.blockedReason, isNotNull);
      expect(rail.outside.map((item) => item.id), contains('read.tools'));
      expect(rail.byId('read.tools'), isNotNull);
    });

    test('không cửa nào bị ẩn sau nhiều lần thử gỡ (không mất chức năng)', () {
      final rail = _rail();
      for (final door in kReadDockDoors) {
        rail.unpin(door.id);
      }
      expect(rail.outside.length, kReadDockDoors.length);
    });

    test('khoá lưu riêng của tab Đọc', () {
      expect(_rail().storageKey, 'read_rail_v1');
    });
  });

  group('ReadDockRail — thứ tự', () {
    test('mặc định đúng thứ tự khai báo', () {
      final rail = _rail();
      expect(
        rail.orderedDoors(ReadChromeLayout.defaults).map((d) => d.id).toList(),
        <String>['read.audio', 'read.tools', 'read.display'],
      );
    });

    test('moveDoor đổi thứ tự và orderedDoors phản ánh ngay', () {
      final rail = _rail();
      expect(rail.moveDoor('read.display', -1), isTrue);
      expect(
        rail.orderedDoors(ReadChromeLayout.defaults).map((d) => d.id).toList(),
        <String>['read.audio', 'read.display', 'read.tools'],
      );
      expect(rail.isAtDefaults, isFalse);
    });

    test('dời quá mép thì không đổi gì', () {
      final rail = _rail();
      expect(rail.moveDoor('read.audio', -1), isFalse);
      expect(rail.moveDoor('read.display', 1), isFalse);
      expect(rail.isAtDefaults, isTrue);
    });

    test('về mặc định trả lại thứ tự gốc', () {
      final rail = _rail();
      rail.moveDoor('read.display', -1);
      rail.resetToDefaults();
      expect(
        rail.orderedDoors(ReadChromeLayout.defaults).map((d) => d.id).toList(),
        <String>['read.audio', 'read.tools', 'read.display'],
      );
      expect(rail.isAtDefaults, isTrue);
    });
  });

  group('ReadDockRail — luật ẩn cũ vẫn giữ', () {
    test('nhóm Tùy biến đang ẩn ⇒ tab của nó không bày, còn 2 cửa', () {
      final rail = _rail();
      final doors = rail.orderedDoors(
        ReadChromeLayout.defaults
            .copyWith(displayState: ReadChromeGroupState.hidden),
      );
      expect(doors.map((d) => d.id).toList(),
          <String>['read.audio', 'read.tools']);
    });

    test('ẩn Tùy biến KHÔNG đụng thứ tự đã lưu', () {
      final rail = _rail();
      rail.moveDoor('read.display', -1);
      rail.orderedDoors(
        ReadChromeLayout.defaults
            .copyWith(displayState: ReadChromeGroupState.hidden),
      );
      expect(rail.outside.map((item) => item.id).toList(),
          <String>['read.audio', 'read.display', 'read.tools']);
    });

    test('ngăn «Tùy biến» vẫn mở được bằng đường sheet dù tab bị ẩn', () {
      // Luật này nằm ở `_togglePanelSlot` (dock) — test chỉ ghi nhận rằng
      // model KHÔNG xoá cửa, chỉ không bày tab.
      final rail = _rail();
      expect(rail.byId('read.display'), isNotNull);
      expect(
        rail.orderedDoors(
          ReadChromeLayout.defaults
              .copyWith(displayState: ReadChromeGroupState.hidden),
        ).length,
        2,
      );
    });
  });

  group('ReadDockRail — nhớ qua lần mở sau', () {
    test('thứ tự đã dời được đọc lại từ đĩa', () async {
      final storage = _FakeStorage();
      final first = _rail(storage);
      first.moveDoor('read.display', -1);
      await Future<void>.delayed(Duration.zero);

      final second = _rail(storage);
      await second.load();
      expect(
        second.orderedDoors(ReadChromeLayout.defaults).map((d) => d.id).toList(),
        <String>['read.audio', 'read.display', 'read.tools'],
      );
    });

    test('dữ liệu cũ có id lạ vẫn nạp được, đủ 3 cửa', () async {
      final storage = _FakeStorage();
      storage.data['read_rail_v1'] = jsonEncode(<String, Object?>{
        'pinned': <String>['read.tools', 'cua_da_go'],
        'order': <String>['cua_da_go', 'read.tools'],
        'expanded': false,
      });
      final rail = _rail(storage);
      await rail.load();
      expect(rail.byId('cua_da_go'), isNull);
      expect(rail.outside.length, kReadDockDoors.length);
    });
  });
}
