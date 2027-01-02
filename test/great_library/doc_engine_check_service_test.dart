// PLAN-065 Phase 3 S5 — test thuần của DocEngineCheckService: bóc đúng
// schema thật của accessibility_check / pdfa_verify / doc_compare và đi
// đúng cổng chỉ-đọc của runner (không tool ghi, không tự dựng tiêu chí).
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/great_library/services/doc_engine_check_service.dart';
import 'package:in4up/features/great_library/services/doc_engine_tool_runner.dart';

const _a11yJson = {
  'passed': 2,
  'failed': 1,
  'manual': 1,
  'skipped': 0,
  'results': [
    {
      'rule': 'tagged-pdf',
      'name': 'Tagged PDF',
      'category': 'document',
      'status': 'failed',
      'findings': [
        {'page': null, 'message': 'Document is not tagged PDF', 'object': null},
      ],
    },
    {
      'rule': 'title',
      'name': 'Title',
      'category': 'document',
      'status': 'passed',
      'findings': [],
    },
    {
      'rule': 'figures-alt-text',
      'name': 'Figures alternate text',
      'category': 'alternate_text',
      'status': 'manual',
      'findings': [],
    },
    {
      'rule': 'color-contrast',
      'name': 'Color contrast',
      'category': 'document',
      'status': 'passed',
      'findings': [],
    },
  ],
};

const _pdfaJson = {
  'level': 'PDF/A-2b',
  'compliant': false,
  'issues': [
    {
      'clause': '6.7.2',
      'message': 'An output intent is required',
      'page': null,
      'fixable': true,
    },
    {
      'clause': '6.7.3',
      'message': 'XMP metadata is missing',
      'page': 1,
      'fixable': true,
    },
  ],
  'declared': {'pdfa': null, 'pdfua': false, 'output_intents': 0},
};

const _compareJson = {
  'visual': [],
  'identical': false,
  'replaced': 0,
  'inserted': 1,
  'deleted': 0,
  'old_words': 2,
  'new_words': 3,
  'changes': [
    {
      'kind': 'inserted',
      'old': {'text': '', 'page': 2, 'rects': []},
      'new': {'text': 'Beta', 'page': 2, 'rects': [[1.0, 2.0, 3.0, 4.0]]},
    },
  ],
};

class _RecordingSession implements DocToolSession {
  final calls = <String>[];
  final responses = <String, Object?>{};

  @override
  int open(String path, {String? password}) {
    calls.add('open:$path:$password');
    return 11;
  }

  @override
  String executeReadOnly(String name, Map<String, Object?> args) {
    calls.add('exec:$name:$args');
    final value = responses[name];
    if (value == null) throw StateError('tool không ngờ: $name');
    return jsonEncode(value);
  }

  @override
  void close(int doc) => calls.add('close:$doc');

  @override
  void dispose() => calls.add('dispose');
}

void main() {
  group('parse schema thật', () {
    test('accessibility_check: đếm + mục lỗi + trang + thông điệp', () {
      final report = parseAccessibilityCheck(_a11yJson);
      expect(report.passed, 2);
      expect(report.failed, 1);
      expect(report.manual, 1);
      expect(report.skipped, 0);
      expect(report.items, hasLength(4));
      final failed = report.items.firstWhere((i) => i.status == 'failed');
      expect(failed.rule, 'tagged-pdf');
      expect(failed.messages, ['Document is not tagged PDF']);
      expect(failed.pages, isEmpty);
      expect(
        kDocEngineAccessibilityRuleHints[failed.rule],
        'Tài liệu có thẻ cấu trúc (tagged PDF)',
      );
    });

    test('pdfa_verify: clause/page/fixable giữ nguyên', () {
      final report = parsePdfaVerify(_pdfaJson);
      expect(report.level, 'PDF/A-2b');
      expect(report.compliant, isFalse);
      expect(report.issues, hasLength(2));
      expect(report.issues[0].clause, '6.7.2');
      expect(report.issues[0].fixable, isTrue);
      expect(report.issues[1].page, 1);
    });

    test('doc_compare: chỉ lấy trang phía có chữ, không lưu rect/text diff',
        () {
      final report = parseDocCompare(
        _compareJson,
        currentPageCount: 2,
        otherPageCount: 1,
      );
      expect(report.identical, isFalse);
      expect(report.inserted, 1);
      expect(report.oldWords, 2);
      expect(report.newWords, 3);
      expect(report.changedPages, [2]);
      expect(report.pagesDiffer, isTrue);
    });

    test('bảng diễn giải phủ đủ 32 quy tắc / 7 nhóm / 4 trạng thái', () {
      expect(kDocEngineAccessibilityRuleHints, hasLength(32));
      expect(kDocEngineAccessibilityCategoryLabels.keys, {
        'document',
        'page_content',
        'forms',
        'alternate_text',
        'tables',
        'lists',
        'headings',
      });
      expect(kDocEngineAccessibilityStatusLabels.keys, {
        'passed',
        'failed',
        'manual',
        'skipped',
      });
    });
  });

  group('DocEngineCheckService đi đúng cổng chỉ-đọc', () {
    test('check chạy accessibility_check + pdfa_verify, tuyệt đối, không ghi',
        () async {
      final fake = _RecordingSession()
        ..responses['accessibility_check'] = _a11yJson
        ..responses['pdfa_verify'] = _pdfaJson;
      final runner = DocEngineToolRunner(opener: () async => fake);
      final report = await DocEngineCheckService(runner).check('/tmp/a.pdf');
      expect(report, isNotNull);
      expect(report!.accessibility.failed, 1);
      expect(report.pdfa.compliant, isFalse);
      expect(
        fake.calls.where((c) => c.startsWith('exec:')).toList(),
        [
          'exec:accessibility_check:{doc: 11}',
          'exec:pdfa_verify:{doc: 11, level: 2b}',
        ],
      );
      expect(fake.calls.where((c) => c.startsWith('open:')).toList(), [
        'open:/tmp/a.pdf:null',
        'open:/tmp/a.pdf:null',
      ]);
      expect(fake.calls.where((c) => c.startsWith('close:')), hasLength(2));
      expect(fake.calls, contains('dispose'));
    });

    test('compare: doc_info file gốc + doc_compare hai tài liệu cùng phiên',
        () async {
      final fake = _RecordingSession()
        ..responses['doc_info'] = {
          'document': {'name': 'old.pdf', 'pages': 1},
          'pages': [
            {'page': 1, 'label': '1', 'width': 612, 'height': 792},
          ],
        }
        ..responses['doc_compare'] = _compareJson;
      final runner = DocEngineToolRunner(opener: () async => fake);
      final report = await DocEngineCheckService(runner).compare(
        path: '/tmp/new.pdf',
        otherPath: '/tmp/old.pdf',
        currentPageCount: 2,
      );
      expect(report, isNotNull);
      expect(report!.changedPages, [2]);
      expect(report.otherPageCount, 1);
      expect(report.currentPageCount, 2);
      expect(fake.calls, contains('exec:doc_compare:{doc: 11, other: 11}'));
      expect(fake.calls, contains('open:/tmp/new.pdf:null'));
      expect(fake.calls, contains('open:/tmp/old.pdf:null'));
      expect(fake.calls, isNot(contains('exec:doc_save:{doc: 11}')));
    });

    test('engine vắng → check và compare đều trả null', () async {
      final runner = DocEngineToolRunner(opener: () async => null);
      final service = DocEngineCheckService(runner);
      expect(await service.check('/tmp/a.pdf'), isNull);
      expect(
        await service.compare(
          path: '/tmp/new.pdf',
          otherPath: '/tmp/old.pdf',
          currentPageCount: 1,
        ),
        isNull,
      );
    });
  });
}
