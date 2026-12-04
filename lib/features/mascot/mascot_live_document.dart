import 'dart:async';

import '../../models/vocab_context.dart';
import 'shell_action_hub.dart';

enum MascotDocumentOperation {
  page,
  translateSelection,
  ocrPage,
  saveSelection,
}

class MascotDocumentCommand {
  const MascotDocumentCommand(this.operation, {this.pageNumber});
  final MascotDocumentOperation operation;
  final int? pageNumber;

  static MascotDocumentCommand? parse(String input) {
    final text = input.trim().toLowerCase().replaceFirst(RegExp(r'[.!]$'), '');
    if (RegExp(r'[\r\n]').hasMatch(text)) return null;
    final page = RegExp(
      r'^(?:(?:đến|tới|den|toi) trang|go to page|page|trang) ([0-9]{1,6})$',
    ).firstMatch(text);
    if (page != null)
      return MascotDocumentCommand(
        MascotDocumentOperation.page,
        pageNumber: int.tryParse(page.group(1)!),
      );
    return switch (text) {
      'dịch đoạn chọn' || 'dich doan chon' || 'translate selection' =>
        const MascotDocumentCommand(MascotDocumentOperation.translateSelection),
      'ocr trang này' || 'ocr trang nay' || 'ocr current page' =>
        const MascotDocumentCommand(MascotDocumentOperation.ocrPage),
      'lưu đoạn chọn vào từ vựng' ||
      'luu doan chon vao tu vung' ||
      'save selection to vocabulary' => const MascotDocumentCommand(
        MascotDocumentOperation.saveSelection,
      ),
      _ => null,
    };
  }
}

/// Frozen at the explicit reader entry point; never re-read a mutable selection
/// after a dialog/translation awaits. All PDF rects/offsets remain unchanged.
class MascotDocumentSelection {
  const MascotDocumentSelection(this.text, this.context);
  final String text;
  final VocabContext context;
}

class MascotDocumentResult {
  const MascotDocumentResult(
    this.status, {
    this.text,
    this.pageIndex,
    this.isDraft = false,
  });
  final MascotActionStatus status;
  final String? text;
  final int? pageIndex;
  final bool isDraft;
}

/// Complete at provider acceptance, NOT after the editor's exit animation.
/// Otherwise Stop during that animation could relabel an accepted write as
/// cancellation. Dismissal without a receipt remains null.
Future<int?> captureMascotSaveReceipt(
  Future<void> Function(void Function(int) accepted) openEditor,
) {
  final receipt = Completer<int?>();
  try {
    final closed = openEditor((count) {
      if (!receipt.isCompleted) receipt.complete(count);
    });
    unawaited(
      closed.then<void>(
        (_) {
          if (!receipt.isCompleted) receipt.complete(null);
        },
        onError: (Object error, StackTrace trace) {
          if (!receipt.isCompleted) receipt.completeError(error, trace);
        },
      ),
    );
  } catch (error, trace) {
    if (!receipt.isCompleted) receipt.completeError(error, trace);
  }
  return receipt.future;
}

/// A session-scoped capability, NOT a global "last open PDF" lookup.
class MascotLiveDocument {
  MascotLiveDocument({
    required this.path,
    required this.title,
    required this.isSourceAlive,
    required this.pageCount,
    required this.currentPage,
    required this.goToPage,
    required this.translate,
    required this.ocr,
    required this.save,
    this.selection,
    this.onCancel,
    this.canOcr,
    this.revealSource,
  });
  final String path, title;
  final bool Function() isSourceAlive;
  final int Function() pageCount, currentPage;
  final Future<bool> Function(int pageIndex, bool Function() current) goToPage;
  final Future<String?> Function(
    MascotDocumentSelection selection,
    bool Function() current,
  )
  translate;
  final Future<String?> Function(int pageIndex, bool Function() current) ocr;
  final Future<int?> Function(
    MascotDocumentSelection selection,
    bool Function() current,
  )
  save;
  final MascotDocumentSelection? selection;
  final void Function()? onCancel;
  final bool Function()? canOcr;
  final Future<bool> Function(MascotDocumentSelection selection, bool Function() current)? revealSource;

  bool get isAlive => !_disposed && isSourceAlive();
  bool get hasStudySelection => isAlive && selection != null && _validSelection(selection!);

  bool _validSelection(MascotDocumentSelection snapshot) =>
      snapshot.text.trim().isNotEmpty && snapshot.text.length <= 20000 &&
      snapshot.context.sourceType == 'pdf' && snapshot.context.sourceRef == path &&
      snapshot.context.pageIndexHint != null && snapshot.context.pageIndexHint! >= 0 &&
      snapshot.context.pageIndexHint! < pageCount();

  Future<bool> reveal(MascotDocumentSelection snapshot,
      {required bool Function() isCurrent}) async {
    bool current() => isAlive && isCurrent();
    try {
      if (!current() || !identical(selection, snapshot) || !_validSelection(snapshot)) return false;
      final callback = revealSource;
      if (callback == null) return false;
      final revealed = await callback(snapshot, current);
      return current() && revealed;
    } catch (_) { return false; }
  }

  Future<MascotActionStatus> saveReviewedWord(String word,
      {required bool Function() isCurrent}) async {
    final turn = ++_turn;
    bool current() => isAlive && turn == _turn && isCurrent();
    try {
      final snapshot = selection;
      if (!current()) return MascotActionStatus.cancelled;
      if (snapshot == null || !_validSelection(snapshot) || word.trim().length < 2 ||
          !snapshot.text.contains(word)) return MascotActionStatus.unsupported;
      final count = await save(MascotDocumentSelection(word, snapshot.context), current);
      if (!current()) return MascotActionStatus.cancelled;
      return count == null ? MascotActionStatus.cancelled :
          count > 0 ? MascotActionStatus.completed : MascotActionStatus.failed;
    } catch (_) { return current() ? MascotActionStatus.failed : MascotActionStatus.cancelled; }
  }

  int _turn = 0;
  bool _disposed = false;

  void cancelPending() {
    _turn++;
    onCancel?.call();
  }

  void dispose() {
    cancelPending();
    _disposed = true;
  }

  Future<MascotDocumentResult> execute(
    MascotDocumentCommand command, {
    required bool Function() isCurrent,
  }) async {
    final turn = ++_turn;
    bool current() =>
        !_disposed && turn == _turn && isCurrent() && isSourceAlive();
    MascotDocumentResult result(MascotActionStatus status) =>
        MascotDocumentResult(status);
    try {
      if (!current()) return result(MascotActionStatus.cancelled);
      final count = pageCount();
      if (count < 1) return result(MascotActionStatus.unsupported);
      if (command.operation == MascotDocumentOperation.page) {
        final page = command.pageNumber;
        if (page == null || page < 1 || page > count)
          return result(MascotActionStatus.unsupported);
        final ok = await goToPage(page - 1, current);
        if (!current()) return result(MascotActionStatus.cancelled);
        return result(
          ok ? MascotActionStatus.completed : MascotActionStatus.failed,
        );
      }
      if (command.operation == MascotDocumentOperation.ocrPage) {
        if (!(canOcr?.call() ?? true))
          return result(MascotActionStatus.unsupported);
        final page = currentPage();
        if (page < 0 || page >= count)
          return result(MascotActionStatus.unsupported);
        bool samePage() => current() && currentPage() == page;
        final text = await ocr(page, samePage);
        if (!samePage()) return result(MascotActionStatus.cancelled);
        if (text == null || text.trim().isEmpty)
          return result(MascotActionStatus.failed);
        return MascotDocumentResult(
          MascotActionStatus.completed,
          text: text,
          pageIndex: page,
          isDraft: true,
        );
      }
      final snapshot = selection;
      if (snapshot == null ||
          snapshot.text.trim().isEmpty ||
          snapshot.text.length > 20000 ||
          snapshot.context.sourceRef != path ||
          snapshot.context.sourceType != 'pdf' ||
          snapshot.context.pageIndexHint == null ||
          snapshot.context.pageIndexHint! < 0 ||
          snapshot.context.pageIndexHint! >= count)
        return result(MascotActionStatus.unsupported);
      if (command.operation == MascotDocumentOperation.translateSelection) {
        final text = await translate(snapshot, current);
        if (!current()) return result(MascotActionStatus.cancelled);
        if (text == null || text.trim().isEmpty)
          return result(MascotActionStatus.failed);
        return MascotDocumentResult(
          MascotActionStatus.completed,
          text: text,
          pageIndex: snapshot.context.pageIndexHint,
        );
      }
      final saved = await save(snapshot, current);
      if (!current()) return result(MascotActionStatus.cancelled);
      return result(
        saved == null
            ? MascotActionStatus.cancelled
            : saved > 0
            ? MascotActionStatus.completed
            : MascotActionStatus.failed,
      );
    } catch (_) {
      return result(
        current() ? MascotActionStatus.failed : MascotActionStatus.cancelled,
      );
    }
  }
}
