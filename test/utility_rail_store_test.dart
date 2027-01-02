import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/ui/utility_rail/utility_rail_item.dart';
import 'package:in4up/core/ui/utility_rail/utility_rail_storage.dart';
import 'package:in4up/core/ui/utility_rail/utility_rail_store.dart';

class _FakeStorage implements UtilityRailStorage {
  final Map<String, String?> data = <String, String?>{};

  @override
  Future<String?> read(String key) async => data[key];

  @override
  Future<void> write(String key, String? value) async {
    data[key] = value;
  }
}

UtilityRailItem _item(
  String id, {
  bool defaultPinned = false,
  bool alwaysPinned = false,
}) {
  return UtilityRailItem(
    id: id,
    label: id,
    icon: const IconData(0xe800),
    defaultPinned: defaultPinned,
    alwaysPinned: alwaysPinned,
    build: (context) => const SizedBox.shrink(),
  );
}

List<UtilityRailItem> _sevenItems() => <UtilityRailItem>[
      _item('input', alwaysPinned: true),
      _item('utilities', alwaysPinned: true),
      _item('loop', defaultPinned: true),
      _item('speed', defaultPinned: true),
      _item('sleep'),
      _item('ab'),
      _item('dictionary'),
    ];

void main() {
  group('UtilityRailStore — mặc định', () {
    test('hàng ngoài chỉ gồm ô mặc định + ô bắt buộc, đúng thứ tự khai báo',
        () {
      final store = UtilityRailStore(items: _sevenItems());
      expect(
        store.outside.map((item) => item.id).toList(),
        <String>['input', 'utilities', 'loop', 'speed'],
      );
      expect(
        store.inside.map((item) => item.id).toList(),
        <String>['sleep', 'ab', 'dictionary'],
      );
      expect(store.expanded, isTrue);
      expect(store.isAtDefaults, isTrue);
    });

    test('bất biến: outside + inside = tổng, không trùng, không mất', () {
      final store = UtilityRailStore(items: _sevenItems());
      final all = <String>[
        ...store.outside.map((item) => item.id),
        ...store.inside.map((item) => item.id),
      ]..sort();
      expect(all, _sevenItems().map((item) => item.id).toList()..sort());
    });
  });

  group('UtilityRailStore — ghim và gỡ', () {
    test('ghim thêm thì ô ra hàng ngoài, cuối hàng', () {
      final store = UtilityRailStore(items: _sevenItems());
      expect(store.pin('sleep'), isTrue);
      expect(store.outside.map((item) => item.id).last, 'sleep');
      expect(store.isAtDefaults, isFalse);
    });

    test('gỡ ≠ mất: ô vào ngăn tổng nhưng vẫn còn trong items', () {
      final store = UtilityRailStore(items: _sevenItems());
      expect(store.unpin('loop'), isTrue);
      expect(store.outside.map((item) => item.id), isNot(contains('loop')));
      expect(store.inside.map((item) => item.id), contains('loop'));
      expect(store.byId('loop'), isNotNull);
    });

    test('cửa bắt buộc không gỡ được và có lý do', () {
      final store = UtilityRailStore(items: _sevenItems());
      expect(store.unpin('input'), isFalse);
      expect(store.blockedReason, isNotNull);
      expect(store.outside.map((item) => item.id), contains('input'));
    });
  });

  group('UtilityRailStore — trần hàng ngoài', () {
    test('đầy 6 ô thì chặn ô thứ 7, báo lý do, không đẩy ô khác ra', () {
      final store = UtilityRailStore(items: _sevenItems());
      expect(store.pin('sleep'), isTrue); // → 5
      expect(store.pin('ab'), isTrue); // → 6
      final before = store.outside.map((item) => item.id).toList();
      expect(store.pin('dictionary'), isFalse);
      expect(store.blockedReason, contains('Tối đa 6'));
      expect(store.outside.map((item) => item.id).toList(), before);
      expect(before.length, kUtilityRailMaxOutside);
    });

    test('gỡ một ô rồi thì ghim lại được', () {
      final store = UtilityRailStore(items: _sevenItems());
      store.pin('sleep');
      store.pin('ab');
      expect(store.pin('dictionary'), isFalse);
      expect(store.unpin('ab'), isTrue);
      expect(store.pin('dictionary'), isTrue);
      expect(store.blockedReason, isNull);
    });
  });

  group('UtilityRailStore — thứ tự và trạng thái bung', () {
    test('move đổi chỗ trong hàng ngoài, không đụng ngăn tổng', () {
      final store = UtilityRailStore(items: _sevenItems());
      expect(store.move('loop', -1), isTrue);
      expect(store.outside.map((item) => item.id).toList().sublist(0, 3),
          <String>['input', 'loop', 'utilities']);
      expect(store.inside.map((item) => item.id).toList(),
          <String>['speed', 'sleep', 'ab', 'dictionary']);
    });

    test('bung/thu được nhớ và không làm đổi hàng ngoài', () {
      final store = UtilityRailStore(items: _sevenItems());
      final before = store.outside.map((item) => item.id).toList();
      store.toggleExpanded();
      expect(store.expanded, isFalse);
      expect(store.isAtDefaults, isFalse);
      expect(store.outside.map((item) => item.id).toList(), before);
    });
  });

  group('UtilityRailStore — về mặc định', () {
    test('trả lại đúng thứ tự, đúng ô, đúng trạng thái bung', () {
      final store = UtilityRailStore(items: _sevenItems());
      store.pin('sleep');
      store.move('sleep', -1);
      store.toggleExpanded();
      expect(store.isAtDefaults, isFalse);
      store.resetToDefaults();
      expect(store.isAtDefaults, isTrue);
      expect(
        store.outside.map((item) => item.id).toList(),
        <String>['input', 'utilities', 'loop', 'speed'],
      );
      expect(store.expanded, isTrue);
      expect(store.blockedReason, isNull);
    });
  });

  group('UtilityRailStore — lưu và đọc', () {
    test('nhớ ghim, thứ tự, trạng thái bung qua một lần đọc lại', () async {
      final storage = _FakeStorage();
      final first = UtilityRailStore(items: _sevenItems(), storage: storage);
      first.pin('sleep');
      first.move('sleep', -1);
      first.setExpanded(false);
      await Future<void>.delayed(Duration.zero);

      final second = UtilityRailStore(items: _sevenItems(), storage: storage);
      await second.load();
      expect(second.outside.map((item) => item.id).toList(),
          <String>['input', 'sleep', 'utilities', 'loop', 'speed']);
      expect(second.expanded, isFalse);
    });

    test('id lạ trong dữ liệu cũ bị bỏ qua, không ném, không mất ô mới',
        () async {
      final storage = _FakeStorage();
      storage.data['utility_rail_v1'] = jsonEncode(<String, Object?>{
        'pinned': <String>['input', 'da_bi_xoa'],
        'order': <String>['khong_ton_tai', 'input'],
        'expanded': true,
      });
      final store = UtilityRailStore(items: _sevenItems(), storage: storage);
      await store.load();
      expect(store.byId('da_bi_xoa'), isNull);
      expect(store.outside.map((item) => item.id), contains('input'));
      // Ô mới thêm vào code vẫn có mặt sau khi đọc dữ liệu cũ.
      expect(store.byId('dictionary'), isNotNull);
      expect(store.byId('utilities')!.alwaysPinned, isTrue);
    });

    test('JSON hỏng thì giữ mặc định', () async {
      final storage = _FakeStorage();
      storage.data['utility_rail_v1'] = '{hỏng';
      final store = UtilityRailStore(items: _sevenItems(), storage: storage);
      await store.load();
      expect(store.isAtDefaults, isTrue);
      expect(
        store.outside.map((item) => item.id).toList(),
        <String>['input', 'utilities', 'loop', 'speed'],
      );
    });

    test('mỗi màn một khoá riêng: trạng thái không rò sang nhau', () async {
      final storage = _FakeStorage();
      final read = UtilityRailStore(
        items: _sevenItems(),
        storage: storage,
        storageKey: 'read_rail_v1',
      );
      final listen = UtilityRailStore(
        items: _sevenItems(),
        storage: storage,
        storageKey: 'listen_rail_v1',
      );
      read.pin('sleep');
      await Future<void>.delayed(Duration.zero);
      await listen.load();
      expect(listen.outside.map((item) => item.id), isNot(contains('sleep')));
    });
  });
}
