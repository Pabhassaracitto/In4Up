import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:in4up/core/language/localized_material.dart';

import 'package:in4up/features/tipitaka/screens/language_pack_screen.dart';
import 'package:in4up/features/tipitaka/screens/library_screen.dart';
import 'package:in4up/features/tipitaka/screens/tipitaka_task_overlay.dart';
import 'package:in4up/features/tipitaka/services/db_service.dart';
import 'package:in4up/features/tipitaka/services/tipitaka_language_resolver.dart';
import 'package:in4up/features/tipitaka/services/tipitaka_markup.dart';
import 'package:in4up/features/tipitaka/services/tipitaka_task_service.dart';
import 'package:in4up/features/tipitaka/widgets/opentipitaka_credit.dart';

class TipitakaDownloadScreen extends StatefulWidget {
  const TipitakaDownloadScreen({super.key});

  @override
  State<TipitakaDownloadScreen> createState() => _TipitakaDownloadScreenState();
}

class _TipitakaDownloadScreenState extends State<TipitakaDownloadScreen> {
  TipitakaDatabaseInfo? _info;
  List<TipitakaImportRecord> _imports = const [];
  bool _demoPresent = false;
  bool _demoDisabled = false;

  /// True when ANY file exists at the installed database path, readable or
  /// not. "Restore the bundled sample" is fail-closed (it never overwrites an
  /// existing database), so it is only offered when this is false
  /// (TIPI-DB-DELETE-AUDIT-001).
  bool _installedFileExists = false;
  bool _loading = true;
  bool _importing = false;
  bool _scanning = false;

  /// The destructive/maintenance action currently in flight. Set BEFORE the
  /// confirmation dialog opens so a repeated tap can never open two dialogs
  /// or queue two deletions (TIPI-DB-DELETE-AUDIT-001).
  _PendingAction? _pendingAction;

  /// Token for the operation currently queued behind the write lock. It can
  /// only be cancelled while the operation is still waiting (not started).
  TipitakaOperationCancelToken? _cancelToken;
  bool _pendingStarted = false;

  /// True once the confirmation dialog was accepted; the in-flight card is
  /// only shown from that point, so it never looks like work started while
  /// the user is still reading the dialog.
  bool _pendingConfirmed = false;

  String? _error;

  bool get _busy => _pendingAction != null;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final db = await TipitakaDb.openReady();
      final info = await TipitakaDb.info(db);
      final imports = await TipitakaDb.importHistory(db);
      final demoPresent = await TipitakaDb.hasDemoData(db);
      final installedFileExists = await TipitakaDb.installedDatabaseFileExists();
      if (mounted) {
        setState(() {
          _info = info;
          _imports = imports;
          _demoPresent = demoPresent;
          _demoDisabled = false;
          _installedFileExists = installedFileExists;
        });
      }
    } catch (error) {
      var demoDisabled = false;
      var installedFileExists = false;
      try {
        demoDisabled = await TipitakaDb.isBundledDemoDisabled();
        installedFileExists = await TipitakaDb.installedDatabaseFileExists();
      } catch (_) {
        // Platform without a documents directory: keep the generic message.
      }
      if (mounted) {
        setState(() {
          _info = null;
          _imports = const [];
          _demoPresent = false;
          _demoDisabled = demoDisabled;
          _installedFileExists = installedFileExists;
          _error = error.toString();
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<bool> _confirm(String title, String message) async {
    final cancelLabel = context.uiText('Hủy');
    final deleteLabel = context.uiText('Xoá');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(cancelLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(deleteLabel),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  List<String> get _installedLanguages {
    final languages = <String>{
      for (final record in _imports)
        if (record.languageCode.isNotEmpty)
          TipitakaLanguageResolver.normalize(record.languageCode),
      for (final code in _info?.availableLanguages ?? const <String>{})
        TipitakaLanguageResolver.normalize(code),
    }..remove('');
    final ordered = languages.toList()..sort();
    return ordered;
  }

  void _resetPending() {
    if (!mounted) return;
    setState(() {
      _pendingAction = null;
      _cancelToken = null;
      _pendingStarted = false;
      _pendingConfirmed = false;
    });
  }

  /// Runs a destructive action:
  /// 1. reserve state + cancel token BEFORE asking for confirmation;
  /// 2. a declined/cancelled confirmation changes nothing on disk;
  /// 3. the service call is queued behind active writes (never interleaved),
  ///    and while still queued the user may cancel it;
  /// 4. every outcome (success / partial / nothing found / failure / abort)
  ///    is reported truthfully — never a fake success.
  Future<void> _runDestructive({
    required _PendingAction action,
    required String confirmTitle,
    required String confirmMessage,
    required Future<void> Function(TipitakaOperationCancelToken token) body,
  }) async {
    if (_busy) return;
    final title = confirmTitle;
    final message = confirmMessage;
    final token = TipitakaOperationCancelToken();
    setState(() {
      _pendingAction = action;
      _cancelToken = token;
      _pendingStarted = false;
      _pendingConfirmed = false;
    });
    var confirmed = false;
    try {
      confirmed = await _confirm(title, message);
    } catch (_) {
      confirmed = false;
    }
    if (!mounted) return;
    if (!confirmed) {
      _resetPending();
      return;
    }
    setState(() => _pendingConfirmed = true);
    token.onStarted(() {
      if (!mounted) return;
      setState(() => _pendingStarted = true);
    });
    try {
      await body(token);
    } on TipitakaOperationAbortedException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.uiText('Đã hủy thao tác xóa.'))),
        );
      }
    } finally {
      _resetPending();
    }
  }

  Future<void> _deleteLanguage(String language) async {
    if (_busy) return;
    final successText = context.uiText('Đã xóa gói ngôn ngữ.');
    final failureText = context.uiText('Không thể xóa gói ngôn ngữ.');
    final partialText = context.uiText('Đã xóa một phần dữ liệu.');
    final emptyText = context.uiText('Không tìm thấy gói ngôn ngữ.');
    await _runDestructive(
      action: _PendingAction.deleteLanguage,
      confirmTitle: context.uiText('Xác nhận xóa gói'),
      confirmMessage: context.uiText(
        'Toàn bộ nội dung của gói này sẽ bị xóa khỏi thư viện.',
      ),
      body: (token) async {
        try {
          final result =
              await TipitakaDb.deleteLanguagePack(language, cancelToken: token);
          await _refresh();
          if (!mounted) return;
          final message = result.isPartial
              ? partialText
              : result.isEmpty
                  ? emptyText
                  : successText;
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(message)));
        } on TipitakaOperationAbortedException {
          rethrow;
        } catch (_) {
          if (!mounted) return;
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(failureText)));
        }
      },
    );
  }

  Future<void> _deleteDatabase() async {
    if (_busy) return;
    final successText = context.uiText('Đã xóa cơ sở dữ liệu Tipiṭaka.');
    final failureText = context.uiText('Không thể xóa cơ sở dữ liệu.');
    final partialText = context.uiText('Đã xóa một phần dữ liệu.');
    final emptyText = context.uiText('Không có cơ sở dữ liệu để xóa.');
    await _runDestructive(
      action: _PendingAction.deleteDatabase,
      confirmTitle: context.uiText('Xóa cơ sở dữ liệu Tipiṭaka?'),
      confirmMessage: context.uiText(
        'Thao tác này xóa DB đã cài, bản sao lưu, tệp import dở và các gói ngôn ngữ đã tải. Đánh dấu, ghi chú và tiến độ học lưu trong DB cũng bị xóa. Vị trí đọc và cài đặt hiển thị vẫn được giữ. Bạn sẽ cần import lại nếu muốn đọc tiếp.',
      ),
      body: (token) async {
        try {
          final result = await TipitakaDb.deleteDatabase(cancelToken: token);
          await _refresh();
          if (!mounted) return;
          final message = result.isPartial
              ? partialText
              : result.isEmpty
                  ? emptyText
                  : successText;
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(message)));
        } on TipitakaOperationAbortedException {
          rethrow;
        } catch (_) {
          if (!mounted) return;
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(failureText)));
        }
      },
    );
  }

  Future<void> _purgeDemo() async {
    if (_busy) return;
    final successText = context.uiText('Đã dọn bản Demo.');
    final failureText = context.uiText('Không thể dọn bản Demo.');
    final emptyText = context.uiText('Không tìm thấy dữ liệu Demo.');
    await _runDestructive(
      action: _PendingAction.purgeDemo,
      confirmTitle: context.uiText('Dọn bản Demo?'),
      confirmMessage: context.uiText(
        'Các sách và đoạn của bản Demo sẽ bị xóa khỏi cơ sở dữ liệu. Dữ liệu thật đã import được giữ nguyên.',
      ),
      body: (token) async {
        try {
          final result = await TipitakaDb.purgeDemoData(cancelToken: token);
          await _refresh();
          if (!mounted) return;
          final message = result.isPartial
              ? context.uiText('Đã xóa một phần dữ liệu.')
              : result.isEmpty
                  ? emptyText
                  : successText;
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(message)));
        } on TipitakaOperationAbortedException {
          rethrow;
        } catch (_) {
          if (!mounted) return;
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(failureText)));
        }
      },
    );
  }

  Future<void> _restoreDemo() async {
    if (_busy) return;
    final successText = context.uiText('Đã khôi phục bản mẫu.');
    final failureText = context.uiText('Không thể khôi phục bản mẫu.');
    final token = TipitakaOperationCancelToken();
    setState(() {
      _pendingAction = _PendingAction.restoreDemo;
      _cancelToken = token;
      _pendingStarted = false;
      _pendingConfirmed = true;
    });
    token.onStarted(() {
      if (!mounted) return;
      setState(() => _pendingStarted = true);
    });
    try {
      await TipitakaDb.restoreBundledDemo(cancelToken: token);
      await _refresh();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(successText)));
    } on TipitakaOperationAbortedException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.uiText('Đã hủy thao tác.'))),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(failureText)));
    } finally {
      _resetPending();
    }
  }

  void _cancelPending() {
    final token = _cancelToken;
    if (token == null) return;
    final cancelled = token.cancel();
    if (!cancelled && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.uiText('Không thể hủy vì thao tác đã bắt đầu.'),
          ),
        ),
      );
    }
  }

  Future<void> _importDatabase() async {
    if (_importing) return;
    setState(() => _importing = true);
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['sqlite', 'sqlite3', 'db', 'zip'],
      );
      if (!mounted || result == null) {
        if (mounted) setState(() => _importing = false);
        return;
      }
      final path = result.files.single.path;
      if (path == null) {
        throw const TipitakaDatabaseException(
          'Không lấy được đường dẫn file trên thiết bị này.',
        );
      }

      final taskId = 'file:$path';
      TipitakaTaskOverlay.show(context, taskId);
      final task = TipitakaTaskCoordinator.instance.importFile(path);
      unawaited(task.then((status) {
        if (!mounted) return;
        setState(() => _importing = false);
        if (status.phase == TipitakaTaskPhase.completed) {
          _refresh();
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              status.phase == TipitakaTaskPhase.completed
                  ? context.uiText('Đã import cơ sở dữ liệu Tipiṭaka.')
                  : context.uiText('Import thất bại: ${status.error}'),
            ),
          ),
        );
      }));
    } catch (error) {
      if (!mounted) return;
      setState(() => _importing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.uiText('Import thất bại: $error'))),
      );
    }
  }

  Future<void> _scanImportFolder() async {
    if (_scanning || _importing) return;
    setState(() => _scanning = true);
    try {
      final files = await TipitakaDb.discoverImportFiles();
      if (!mounted) return;
      if (files.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.uiText(
                'Chưa thấy file. Hãy đặt .db/.sqlite/.zip vào thư mục '
                'Documents/in4up/tipitaka/imports rồi quét lại.',
              ),
            ),
          ),
        );
        return;
      }
      final taskId = TipitakaTaskCoordinator.batchId(files);
      TipitakaTaskOverlay.show(context, taskId);
      final task = TipitakaTaskCoordinator.instance.importFiles(files);
      unawaited(task.then((status) {
        if (!mounted) return;
        if (status.phase == TipitakaTaskPhase.completed) _refresh();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              status.phase == TipitakaTaskPhase.completed
                  ? context.uiText('Đã import các file tìm thấy trong thư mục.')
                  : context.uiText('Import thất bại: ${status.error}'),
            ),
          ),
        );
      }));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.uiText('Quét thất bại: $error'))),
        );
      }
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  void _openLibrary() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const TipitakaLibraryScreen()),
    );
  }

  String _taskPhaseLabel(BuildContext context, TipitakaTaskPhase phase) {
    return switch (phase) {
      TipitakaTaskPhase.queued => context.uiText('Đang xếp hàng'),
      TipitakaTaskPhase.downloading => context.uiText('Đang tải'),
      TipitakaTaskPhase.extracting => context.uiText('Đang giải nén'),
      TipitakaTaskPhase.importing => context.uiText('Đang import'),
      TipitakaTaskPhase.completed => context.uiText('Đã hoàn tất'),
      TipitakaTaskPhase.failed => context.uiText('Thất bại'),
    };
  }

  String _pendingLabel(BuildContext context) {
    return switch (_pendingAction) {
      _PendingAction.deleteDatabase =>
        context.uiText('Đang xóa cơ sở dữ liệu…'),
      _PendingAction.deleteLanguage =>
        context.uiText('Đang xóa gói ngôn ngữ…'),
      _PendingAction.purgeDemo => context.uiText('Đang dọn bản Demo…'),
      _PendingAction.restoreDemo =>
        context.uiText('Đang khôi phục bản mẫu…'),
      null => '',
    };
  }

  @override
  Widget build(BuildContext context) {
    final info = _info;
    final pending = _pendingAction;
    final ready = info?.isReady == true;
    return Scaffold(
      appBar: AppBar(title: const Text('Tipiṭaka — Dữ liệu')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Icon(
            ready ? Icons.cloud_done : Icons.cloud_off,
            size: 52,
            color: ready
                ? Theme.of(context).colorScheme.primary
                : Theme.of(context).colorScheme.error,
          ),
          const SizedBox(height: 12),
          Text(
            ready
                ? 'Cơ sở dữ liệu đã sẵn sàng'
                : 'Chưa có cơ sở dữ liệu hợp lệ',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          if (_loading)
            const Center(child: CircularProgressIndicator())
          else if (ready)
            Card(
              child: ListTile(
                leading: const Icon(Icons.storage),
                title: Text(
                  '${info!.segmentCount} ${context.uiText('đoạn kinh')}',
                ),
                subtitle: Text(
                  '${info.collectionCount} ${context.uiText('tạng')} · '
                  '${info.bookCount} ${context.uiText('sách')} · '
                  '${info.availableLanguages.join(', ')}\n${info.path}',
                ),
              ),
            )
          else
            Text(
              context.uiText(
                _error == null
                    ? 'Hãy import DB Pa-Auk hoặc tải gói ngôn ngữ.'
                    : 'Không thể kiểm tra cơ sở dữ liệu Tipiṭaka.',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ValueListenableBuilder<int>(
            valueListenable: TipitakaDb.pendingWriteOperations,
            builder: (context, pendingWrites, child) {
              if (_loading) return const SizedBox.shrink();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (pending != null && _pendingConfirmed) ...[
                    const SizedBox(height: 12),
                    _PendingOperationCard(
                      label: _pendingLabel(context),
                      waitingOnQueue: !_pendingStarted,
                      cancellable: _cancelToken != null && !_pendingStarted,
                      onCancel: _cancelPending,
                    ),
                  ],
                  const SizedBox(height: 12),
                  _DatabaseManagementCard(
                    info: info,
                    imports: _imports,
                    languages: _installedLanguages,
                    demoPresent: _demoPresent,
                    demoDisabled: _demoDisabled,
                    installedFileExists: _installedFileExists,
                    busy: _busy,
                    writesPending: pendingWrites > 0 && pending == null,
                    onDeleteLanguage: _deleteLanguage,
                    onDeleteDatabase: _deleteDatabase,
                    onPurgeDemo: _purgeDemo,
                    onRestoreDemo: _restoreDemo,
                  ),
                ],
              );
            },
          ),
          ValueListenableBuilder<List<TipitakaTaskStatus>>(
            valueListenable: TipitakaTaskCoordinator.instance.tasks,
            builder: (context, tasks, child) {
              if (tasks.isEmpty) return const SizedBox.shrink();
              final recent = tasks.reversed.take(5).toList();
              return Card(
                margin: const EdgeInsets.only(top: 16),
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.sync_alt),
                      title: Text(context.uiText('Tác vụ Tipiṭaka gần đây')),
                    ),
                    for (final task in recent)
                      ListTile(
                        dense: true,
                        leading: Icon(
                          task.phase == TipitakaTaskPhase.failed
                              ? Icons.error_outline
                              : task.isDone
                                  ? Icons.check_circle_outline
                                  : Icons.sync,
                        ),
                        title: Text(
                          context.uiText(
                            '${task.label} · ${_taskPhaseLabel(context, task.phase)}',
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: task.error == null
                            ? task.progress == null
                                ? null
                                : LinearProgressIndicator(value: task.progress)
                            : Text(
                                task.error!,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                      ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _importing ? null : _importDatabase,
            icon: _importing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.file_open),
            label: const Text('Import DB hoặc gói ngôn ngữ từ thiết bị'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _scanning ? null : _scanImportFolder,
            icon: _scanning
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.folder_open),
            label: const Text('Quét thư mục import của developer'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const TipsLanguagePackScreen(),
                ),
              );
              _refresh();
            },
            icon: const Icon(Icons.language),
            label: const Text('Tải gói ngôn ngữ Pa-Auk'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
            label: const Text('Kiểm tra lại DB'),
          ),
          const SizedBox(height: 20),
          Text(
            context.uiText(
              'Bạn có thể chọn trực tiếp DB Pa-Auk .db/.sqlite/.zip hoặc file '
              'tipitaka.sqlite đã chuẩn hóa. Với build developer, đặt file vào '
              'Documents/in4up/tipitaka/imports/ rồi bấm Quét thư mục import. '
              'Ứng dụng sẽ tự nhận diện, chuyển DB nguồn sang schema In4Up và '
              'giữ lại Python importer cho các DB rất lớn.',
            ),
          ),
          const SizedBox(height: 20),
          Card(
            child: ListTile(
              leading: const Icon(Icons.copyright_outlined),
              title: Text(context.uiText('Nguồn dữ liệu Pāli')),
              subtitle: Text(
                context.uiText(
                  'Chaṭṭha Saṅgāyana (CSCD), Vipassana Research Institute — CC BY-NC. Giữ ghi công và chỉ sử dụng phi thương mại.',
                ),
              ),
            ),
          ),
          const OpenTipitakaCredit(compact: false),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: ready ? _openLibrary : null,
            icon: const Icon(Icons.menu_book_rounded),
            label: const Text('Mở thư viện'),
          ),
        ],
      ),
    );
  }
}

enum _PendingAction { deleteDatabase, deleteLanguage, purgeDemo, restoreDemo }

class _PendingOperationCard extends StatelessWidget {
  final String label;
  final bool waitingOnQueue;
  final bool cancellable;
  final VoidCallback onCancel;

  const _PendingOperationCard({
    required this.label,
    required this.waitingOnQueue,
    required this.cancellable,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
              ],
            ),
            if (waitingOnQueue) ...[
              const SizedBox(height: 8),
              Text(
                context.uiText(
                  'Đang chờ tác vụ khác xong trước khi bắt đầu.',
                ),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            if (cancellable) ...[
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: onCancel,
                child: Text(context.uiText('Hủy thao tác này')),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// PSRC-160 — explicit, auditable management of the installed database:
/// imported packs, demo cleanup and full deletion with confirmation.
class _DatabaseManagementCard extends StatelessWidget {
  final TipitakaDatabaseInfo? info;
  final List<TipitakaImportRecord> imports;
  final List<String> languages;
  final bool demoPresent;
  final bool demoDisabled;
  final bool installedFileExists;
  final bool busy;
  final bool writesPending;
  final ValueChanged<String> onDeleteLanguage;
  final VoidCallback onDeleteDatabase;
  final VoidCallback onPurgeDemo;
  final VoidCallback onRestoreDemo;

  const _DatabaseManagementCard({
    required this.info,
    required this.imports,
    required this.languages,
    required this.demoPresent,
    required this.demoDisabled,
    required this.installedFileExists,
    required this.busy,
    required this.writesPending,
    required this.onDeleteLanguage,
    required this.onDeleteDatabase,
    required this.onPurgeDemo,
    required this.onRestoreDemo,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final current = info;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.tune_outlined),
              title: Text(context.uiText('Quản lý dữ liệu')),
              subtitle: Text(
                current == null || !current.isReady
                    ? context.uiText('Cơ sở dữ liệu chưa sẵn sàng')
                    : '${(current.bytes / (1024 * 1024)).toStringAsFixed(1)} MB · ${current.path}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (languages.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 6, 4, 2),
                child: Text(
                  context.uiText('Gói dữ liệu đã import'),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              for (final language in languages)
                Builder(builder: (context) {
                  final sources = imports
                      .where((record) => record.languageCode == language)
                      .map((record) => record.sourceName)
                      .where((name) => name.isNotEmpty)
                      .join(', ');
                  return ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                    leading: const Icon(Icons.language_outlined, size: 20),
                    title: Text(tipitakaLanguageLabel(language)),
                    subtitle: Text(
                      sources.isEmpty
                          ? context.uiText('Dữ liệu đi kèm ứng dụng')
                          : sources,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: IconButton(
                      tooltip: context.uiText('Xóa gói ngôn ngữ'),
                      onPressed: busy ? null : () => onDeleteLanguage(language),
                      icon: Icon(
                        Icons.delete_outline,
                        color: scheme.error,
                        size: 20,
                      ),
                    ),
                  );
                }),
            ],
            if (installedFileExists && (current == null || !current.isReady)) ...[
              const SizedBox(height: 8),
              Text(
                context.uiText(
                  'Đã có tệp cơ sở dữ liệu trên máy nhưng không đọc được. Ứng dụng không ghi đè tệp này: hãy import lại, hoặc xóa cơ sở dữ liệu rồi khôi phục bản mẫu.',
                ),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            if (writesPending) ...[
              const SizedBox(height: 8),
              Text(
                context.uiText(
                  'Có tác vụ ghi dữ liệu đang chạy. Yêu cầu xóa sẽ xếp hàng và có thể hủy trước khi bắt đầu.',
                ),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (demoPresent)
                  OutlinedButton.icon(
                    onPressed: busy ? null : onPurgeDemo,
                    icon: const Icon(Icons.cleaning_services_outlined),
                    label: Text(context.uiText('Dọn bản Demo')),
                  ),
                // Fail-closed: never offer "restore" while a database file
                // exists — it would overwrite real (or corrupt, recoverable)
                // user data. The user must delete first, explicitly.
                if (!installedFileExists &&
                    (demoDisabled || current == null || !current.isReady))
                  OutlinedButton.icon(
                    onPressed: busy ? null : onRestoreDemo,
                    icon: const Icon(Icons.restore_outlined),
                    label: Text(context.uiText('Khôi phục bản mẫu')),
                  ),
                OutlinedButton.icon(
                  onPressed: busy ? null : onDeleteDatabase,
                  icon: Icon(Icons.delete_forever_outlined, color: scheme.error),
                  label: Text(context.uiText('Xóa toàn bộ cơ sở dữ liệu')),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              context.uiText(
                'Thao tác này xóa DB đã cài, bản sao lưu, tệp import dở và các gói ngôn ngữ đã tải. Đánh dấu, ghi chú và tiến độ học lưu trong DB cũng bị xóa. Vị trí đọc và cài đặt hiển thị vẫn được giữ. Bạn sẽ cần import lại nếu muốn đọc tiếp.',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
