// test/study_orchestrator_test.dart
//
// ORCH-001 — StudyOrchestrator + workflow_state: chạy tuần tự, timeout,
// mã lỗi, retry cục bộ dùng lại output của bước đã completed.
//
// Yêu cầu tối thiểu của card: mỗi trạng thái 1 test, retry cục bộ 1 test,
// timeout 1 test. Các test còn lại khóa thêm các cam kết của orchestrator
// (không ném lỗi ra nơi gọi, thứ tự tuần tự, bọc HeavyTaskMonitor.track).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/orchestrator/study_orchestrator.dart';
import 'package:in4up/core/orchestrator/workflow_state.dart';
import 'package:in4up/features/understand_ai/understand_ai_context.dart';
import 'package:in4up/features/understand_ai/understand_ai_coach_sheet.dart';
import 'package:in4up_core/heavy_task_monitor.dart';

void main() {
  setUp(() {
    HeavyTaskMonitor.instance.debugReset();
  });

  tearDown(() {
    HeavyTaskMonitor.instance.debugReset();
  });

  group('WorkflowStatus — mỗi trạng thái một test', () {
    test('pending: bước mới tạo chưa chạy lần nào', () {
      final workflow = StudyWorkflow.fromStepIds(
        id: 'w',
        stepIds: ['a', 'b'],
      );

      expect(workflow.steps, hasLength(2));
      for (final step in workflow.steps) {
        expect(step.status, WorkflowStatus.pending);
        expect(step.errorCode, isNull);
        expect(step.startedAt, isNull);
        expect(step.finishedAt, isNull);
      }
      expect(workflow.canRetry, isFalse);
      expect(workflow.isCompleted, isFalse);
    });

    test('running: trạng thái đang chạy quan sát được từ trong bước', () async {
      final orchestrator = StudyOrchestrator();
      WorkflowStatus? observedInside;

      final workflow = await orchestrator.run(
        id: 'w',
        steps: [
          StudyStepDefinition(
            id: 'a',
            body: (_) async {
              observedInside =
                  orchestrator.workflow!.stepById('a')!.status;
              return 1;
            },
          ),
        ],
      );

      expect(observedInside, WorkflowStatus.running);
      expect(workflow.stepById('a')!.status, WorkflowStatus.completed);
    });

    test('completed: chạy xong ghi thời gian bắt đầu/kết thúc + output',
        () async {
      final fixedNow = DateTime(2026, 12, 8, 10, 30);
      final orchestrator = StudyOrchestrator(clock: () => fixedNow);

      final workflow = await orchestrator.run(
        id: 'w',
        steps: [
          StudyStepDefinition(id: 'a', body: (_) async => 'one'),
          StudyStepDefinition(id: 'b', body: (_) async => 'two'),
        ],
      );

      expect(workflow.isCompleted, isTrue);
      expect(workflow.hasFailure, isFalse);
      for (final step in workflow.steps) {
        expect(step.status, WorkflowStatus.completed);
        expect(step.startedAt, fixedNow);
        expect(step.finishedAt, fixedNow);
        expect(step.errorCode, isNull);
      }
      expect(orchestrator.outputs['a'], 'one');
      expect(orchestrator.outputs['b'], 'two');
    });

    test('failed: lỗi của bước được ghi mã lỗi, không ném ra nơi gọi',
        () async {
      final orchestrator = StudyOrchestrator();

      // run() phải hoàn tất bình thường (không throw) dù bước b lỗi.
      final workflow = await orchestrator.run(
        id: 'w',
        steps: [
          StudyStepDefinition(id: 'a', body: (_) async => 1),
          StudyStepDefinition(
            id: 'b',
            body: (_) async => throw StateError('boom'),
          ),
        ],
      );

      final failed = workflow.stepById('b')!;
      expect(failed.status, WorkflowStatus.failed);
      expect(failed.errorCode, workflowStepFailedErrorCode);
      expect(failed.startedAt, isNotNull);
      expect(failed.finishedAt, isNotNull);
      expect(workflow.stepById('a')!.status, WorkflowStatus.completed);
      expect(workflow.hasFailure, isTrue);
      expect(workflow.isCompleted, isFalse);
    });

    test('skipped: các bước sau bước failed không chạy trong lượt đó',
        () async {
      var cCalls = 0;
      final orchestrator = StudyOrchestrator();

      final workflow = await orchestrator.run(
        id: 'w',
        steps: [
          StudyStepDefinition(id: 'a', body: (_) async => 1),
          StudyStepDefinition(
            id: 'b',
            body: (_) async => throw StateError('boom'),
          ),
          StudyStepDefinition(
            id: 'c',
            body: (_) async {
              cCalls++;
              return 3;
            },
          ),
        ],
      );

      expect(cCalls, 0);
      final skipped = workflow.stepById('c')!;
      expect(skipped.status, WorkflowStatus.skipped);
      expect(skipped.errorCode, isNull);
      expect(skipped.startedAt, isNull);
      expect(orchestrator.outputs.containsKey('c'), isFalse);
    });
  });

  group('timeout', () {
    test('bước vượt thời gian chờ → failed với mã timeout', () async {
      final orchestrator = StudyOrchestrator();

      final workflow = await orchestrator.run(
        id: 'w',
        steps: [
          StudyStepDefinition(
            id: 'slow',
            timeout: const Duration(milliseconds: 30),
            body: (_) async {
              await Future<void>.delayed(const Duration(milliseconds: 300));
              return 1;
            },
          ),
          StudyStepDefinition(id: 'after', body: (_) async => 2),
        ],
      );

      final step = workflow.stepById('slow')!;
      expect(step.status, WorkflowStatus.failed);
      expect(step.errorCode, workflowTimeoutErrorCode);
      expect(workflow.stepById('after')!.status, WorkflowStatus.skipped);
    });
  });

  group('retry cục bộ', () {
    test('chỉ chạy lại từ bước failed, dùng lại output của bước completed',
        () async {
      var aCalls = 0;
      var bCalls = 0;
      var cCalls = 0;
      Object? outputSeenByB;
      final orchestrator = StudyOrchestrator();

      final first = await orchestrator.run(
        id: 'w',
        steps: [
          StudyStepDefinition(
            id: 'a',
            body: (_) async {
              aCalls++;
              return 'one';
            },
          ),
          StudyStepDefinition(
            id: 'b',
            body: (outputs) async {
              bCalls++;
              outputSeenByB = outputs['a'];
              if (bCalls == 1) throw StateError('boom');
              return 'two';
            },
          ),
          StudyStepDefinition(
            id: 'c',
            body: (_) async {
              cCalls++;
              return 'three';
            },
          ),
        ],
      );

      expect(first.stepById('b')!.status, WorkflowStatus.failed);
      expect(first.stepById('c')!.status, WorkflowStatus.skipped);
      expect([aCalls, bCalls, cCalls], [1, 1, 0]);

      final retried = await orchestrator.retryFailed();

      expect(retried, isNotNull);
      expect(retried!.isCompleted, isTrue);
      // Bước completed (a) KHÔNG chạy lại; b chạy lần 2; c chạy lần đầu.
      expect([aCalls, bCalls, cCalls], [1, 2, 1]);
      // Output của a vẫn còn để b dùng lại trong lượt retry.
      expect(outputSeenByB, 'one');
      expect(orchestrator.outputs['a'], 'one');
      expect(orchestrator.outputs['b'], 'two');
      expect(orchestrator.outputs['c'], 'three');
      expect(retried.canRetry, isFalse);
    });

    test('canRetryFrom: chỉ đúng từ bước failed trở đi', () async {
      final orchestrator = StudyOrchestrator();
      final workflow = await orchestrator.run(
        id: 'w',
        steps: [
          StudyStepDefinition(id: 'a', body: (_) async => 1),
          StudyStepDefinition(
            id: 'b',
            body: (_) async => throw StateError('boom'),
          ),
          StudyStepDefinition(id: 'c', body: (_) async => 3),
        ],
      );

      expect(workflow.canRetry, isTrue);
      expect(workflow.canRetryFrom('b'), isTrue);
      expect(workflow.canRetryFrom('a'), isFalse);
      expect(workflow.canRetryFrom('missing'), isFalse);
      expect(workflow.firstFailedStep!.id, 'b');
    });

    test('retry khi không có bước failed là no-op', () async {
      var calls = 0;
      final orchestrator = StudyOrchestrator();
      final workflow = await orchestrator.run(
        id: 'w',
        steps: [
          StudyStepDefinition(
            id: 'a',
            body: (_) async {
              calls++;
              return 1;
            },
          ),
        ],
      );

      final retried = await orchestrator.retryFailed();

      expect(retried!.isCompleted, isTrue);
      expect(calls, 1);
      expect(workflow.canRetry, isFalse);
    });

    test('mã lỗi riêng: WorkflowStepException giữ nguyên code', () async {
      final orchestrator = StudyOrchestrator();

      final workflow = await orchestrator.run(
        id: 'w',
        steps: [
          StudyStepDefinition(
            id: 'a',
            body: (_) async =>
                throw const WorkflowStepException('ai_unavailable'),
          ),
        ],
      );

      expect(workflow.stepById('a')!.status, WorkflowStatus.failed);
      expect(workflow.stepById('a')!.errorCode, 'ai_unavailable');
    });
  });

  group('thứ tự tuần tự + HeavyTaskMonitor', () {
    test('các bước chạy tuần tự: bước sau chờ bước trước kết thúc', () async {
      final events = <String>[];
      final orchestrator = StudyOrchestrator();

      await orchestrator.run(
        id: 'w',
        steps: [
          StudyStepDefinition(
            id: 'a',
            body: (_) async {
              events.add('a-start');
              await Future<void>.delayed(const Duration(milliseconds: 20));
              events.add('a-end');
              return 1;
            },
          ),
          StudyStepDefinition(
            id: 'b',
            body: (_) async {
              events.add('b-start');
              return 2;
            },
          ),
        ],
      );

      expect(events, ['a-start', 'a-end', 'b-start']);
    });

    test('bước nặng được bọc trong HeavyTaskMonitor.track', () async {
      var activeInside = false;
      final orchestrator = StudyOrchestrator();

      await orchestrator.run(
        id: 'w',
        steps: [
          StudyStepDefinition(
            id: 'heavy',
            heavyKind: HeavyTaskKind.aiAnalysisLocal,
            body: (_) async {
              activeInside = HeavyTaskMonitor.instance
                  .isActive(HeavyTaskKind.aiAnalysisLocal);
              return 1;
            },
          ),
          StudyStepDefinition(id: 'light', body: (_) async => 2),
        ],
      );

      expect(activeInside, isTrue);
      expect(
        HeavyTaskMonitor.instance.isActive(HeavyTaskKind.aiAnalysisLocal),
        isFalse,
      );
    });
  });

  group('Sheet "Hỏi AI về đoạn này" (ORCH-001)', () {
    testWidgets('chưa có bước failed thì không hiện nút thử lại',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showUnderstandAiCoachSheet(
                  context: context,
                  aiContext: const UnderstandAiContext(),
                  lines: const [],
                ),
                child: const Text('OPEN_COACH'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('OPEN_COACH'));
      await tester.pumpAndSettle();

      expect(find.byType(UnderstandAiCoachSheet), findsOneWidget);
      // Locale test mặc định là en: 'Thử lại' dịch thành 'Retry'.
      expect(find.text('Retry'), findsNothing);
      expect(find.byIcon(Icons.refresh), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
