import 'dart:math' show max, min;
import 'dart:typed_data';
import 'dart:ui' show Offset, Rect;

import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/language/localized_material.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../providers/vocabulary_provider.dart';
import '../background_removal/background_removal.dart';
import 'around_me_capture.dart';
import 'around_me_cutout.dart';
import 'around_me_photo.dart';
import 'around_me_recognition.dart';
import 'vocab_image_service.dart';

/// Photo first; recognition is optional and suggestions require manual review.
class AroundMeScreen extends StatefulWidget {
  const AroundMeScreen({
    super.key,
    this.pickPhoto,
    this.preparePhoto,
    this.cropImage,
    this.normalizeCutout,
    this.collector,
    this.recognition,
    this.removeBackground,
  });
  final Future<Uint8List?> Function(bool camera)? pickPhoto;
  final Future<Uint8List?> Function(Uint8List)? preparePhoto;
  /// Optional test seams; production transformations remain isolate-backed.
  final Future<Uint8List?> Function(Uint8List, int, int, int, int)? cropImage;
  final Future<Uint8List?> Function(Uint8List)? normalizeCutout;
  final AroundMeCollector? collector;
  final AroundMeRecognition? recognition;
  /// Defaults to the on-device BackgroundRemovalService; injectable for tests.
  final Future<Uint8List?> Function(Uint8List)? removeBackground;
  @override
  State<AroundMeScreen> createState() => _AroundMeScreenState();
}

enum _AroundMeTask { picking, cropping, removing, recognizing, saving }

class _AroundMeScreenState extends State<AroundMeScreen> {
  final _word = TextEditingController(), _meaning = TextEditingController();
  final _language = TextEditingController(text: 'en'),
      _note = TextEditingController();
  final _form = GlobalKey<FormState>();
  Uint8List? _photo;
  Uint8List? _croppedPhoto;
  Uint8List? _cutoutBytes;
  bool _useProcessedImage = false;
  bool _cropSheetOpen = false;
  _AroundMeTask? _activeTask;
  String? _message;
  String? _cutoutMessage;
  int _epoch = 0;
  bool _offline = false;
  bool _modeTouched = false;

  bool get _busy => _activeTask != null;
  bool get _locked => _busy || _cropSheetOpen;

  int? _beginTask(_AroundMeTask task) {
    if (!mounted || _locked) return null;
    final epoch = ++_epoch;
    setState(() => _activeTask = task);
    return epoch;
  }

  bool _isCurrent(int epoch) => mounted && epoch == _epoch;

  void _finishTask(int epoch) {
    if (_isCurrent(epoch)) setState(() => _activeTask = null);
  }

  @override
  void initState() {
    super.initState();
    _loadRecognitionMode();
  }

  Future<void> _loadRecognitionMode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (mounted && !_modeTouched && AroundMeRecognition.supportsOffline) {
        setState(
          () => _offline = prefs.getBool('around_me_offline_labels') ?? false,
        );
      }
    } catch (_) {
      /* Optional preference must not block manual collection. */
    }
  }

  Future<void> _setOffline(bool value) async {
    if (_locked) return;
    _modeTouched = true;
    setState(() => _offline = value);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('around_me_offline_labels', value);
    } catch (_) {
      /* Keep the current in-memory selection. */
    }
  }

  late final _recognition = widget.recognition ?? AroundMeRecognition();
  late final AroundMeCollector _collector =
      widget.collector ??
      AroundMeCollector.onProvider(
        context.read<VocabularyProvider>(),
        VocabImageService.instance.saveFromBytes,
      );

  @override
  void dispose() {
    _epoch++;
    _recognition.cancel();
    _word.dispose();
    _meaning.dispose();
    _language.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pick(bool camera) async {
    final epoch = _beginTask(_AroundMeTask.picking);
    if (epoch == null) return;
    setState(() => _message = null);
    try {
      final picker = widget.pickPhoto;
      final bytes = picker != null
          ? await picker(camera)
          : camera
          ? await VocabImageService.instance.pickCameraBytes()
          : await VocabImageService.instance.pickGalleryBytes();
      if (!_isCurrent(epoch) || bytes == null) return;
      final prepare = widget.preparePhoto;
      final photo = prepare != null
          ? await prepare(bytes)
          : await compute(prepareAroundMePhoto, bytes);
      if (!_isCurrent(epoch)) return;
      if (photo == null) {
        setState(
          () => _message =
              'Không đọc được ảnh. Chọn ảnh JPEG hoặc PNG nhỏ hơn.',
        );
        return;
      }
      setState(() {
        _photo = photo;
        _croppedPhoto = null;
        _cutoutBytes = null;
        _useProcessedImage = false;
        _cutoutMessage = null;
      });
    } catch (_) {
      if (_isCurrent(epoch)) {
        setState(
          () => _message =
              'Không mở được camera hoặc ảnh. Kiểm tra quyền rồi thử lại.',
        );
      }
    } finally {
      _finishTask(epoch);
    }
  }

  Future<void> _cropSubject() async {
    final photo = _croppedPhoto ?? _photo;
    if (photo == null || _locked) return;
    final epoch = ++_epoch;
    setState(() => _cropSheetOpen = true);
    try {
      final selection = await showAppGlassModalSheet<AroundMePixelCrop>(
        context: context,
        isScrollControlled: true,
        // Vertical drags belong to the image selection, not the sheet route.
        // The explicit Cancel button and Android Back still dismiss it.
        enableDrag: false,
        builder: (_) => _AroundMeCropOverlay(bytes: photo),
      );
      if (!_isCurrent(epoch) || selection == null) return;
      setState(() => _cropSheetOpen = false);
      await _applyCrop(photo, selection);
    } finally {
      if (_isCurrent(epoch) && _cropSheetOpen) {
        setState(() => _cropSheetOpen = false);
      }
    }
  }

  Future<void> _applyCrop(
    Uint8List source,
    AroundMePixelCrop selection,
  ) async {
    final epoch = _beginTask(_AroundMeTask.cropping);
    if (epoch == null) return;
    setState(() => _cutoutMessage = null);
    try {
      final cropImage = widget.cropImage;
      final cropped = cropImage == null
          ? await compute(cropAroundMeImageArgs, (
              source,
              selection.left,
              selection.top,
              selection.width,
              selection.height,
            ))
          : await cropImage(
              source,
              selection.left,
              selection.top,
              selection.width,
              selection.height,
            );
      if (!_isCurrent(epoch)) return;
      if (cropped == null) {
        setState(
          () => _cutoutMessage = 'Không crop được vùng này. Thử vùng khác.',
        );
        return;
      }
      setState(() {
        _croppedPhoto = cropped;
        _cutoutBytes = null;
        _useProcessedImage = true;
        _cutoutMessage = 'Đã crop vật chính.';
      });
    } catch (_) {
      if (_isCurrent(epoch)) {
        setState(
          () => _cutoutMessage = 'Không crop được vùng này. Thử vùng khác.',
        );
      }
    } finally {
      _finishTask(epoch);
    }
  }

  Future<void> _removeBackground() async {
    // Segmentation is intentionally available only after the user has made an
    // explicit crop choice. The service never receives the unreviewed source.
    final source = _croppedPhoto;
    if (source == null) return;
    final epoch = _beginTask(_AroundMeTask.removing);
    if (epoch == null) return;
    setState(() {
      _message = null;
      _cutoutMessage = null;
    });
    try {
      final remove = widget.removeBackground ??
          BackgroundRemovalService.instance.removeBackground;
      final cutout = await remove(source);
      if (!_isCurrent(epoch)) return;
      Uint8List? normalized;
      if (cutout != null) {
        final normalizeCutout = widget.normalizeCutout;
        normalized = normalizeCutout == null
            ? await compute(normalizeAroundMeCutoutPng, cutout)
            : await normalizeCutout(cutout);
      }
      if (!_isCurrent(epoch)) return;
      if (normalized == null) {
        setState(
          () => _cutoutMessage =
              'Chưa thể tách nền trên thiết bị này. Ảnh gốc vẫn được giữ nguyên.',
        );
        return;
      }
      setState(() {
        _cutoutBytes = normalized;
        _useProcessedImage = true;
        _cutoutMessage = 'Đã tách nền bằng Google ML Kit.';
      });
    } catch (_) {
      if (_isCurrent(epoch)) {
        setState(
          () => _cutoutMessage =
              'Chưa thể tách nền trên thiết bị này. Ảnh gốc vẫn được giữ nguyên.',
        );
      }
    } finally {
      _finishTask(epoch);
    }
  }

  void _undoCutout() {
    if (_locked || (_croppedPhoto == null && _cutoutBytes == null)) return;
    setState(() {
      _croppedPhoto = null;
      _cutoutBytes = null;
      _useProcessedImage = false;
      _cutoutMessage = null;
    });
  }

  Widget _buildPhotoPreview(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final previewBytes = _useProcessedImage
        ? (_cutoutBytes ?? _croppedPhoto ?? _photo!)
        : _photo!;
    final processedLabel = _cutoutBytes == null ? 'Đã crop' : 'Đã tách nền';
    final successfulCutoutMessage =
        _cutoutMessage == 'Đã crop vật chính.' ||
        _cutoutMessage == 'Đã tách nền bằng Google ML Kit.';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          key: const ValueKey('around-photo-preview'),
          height: 220,
          width: double.infinity,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: const Color(0xFFFFFFFF),
            borderRadius: BorderRadius.circular(AppRadius.control),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Image.memory(
            previewBytes,
            fit: BoxFit.contain,
            semanticLabel: context.uiText('Ảnh đã chọn'),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (_croppedPhoto != null || _cutoutBytes != null)
          SegmentedButton<bool>(
            segments: [
              ButtonSegment(
                value: false,
                icon: const Icon(Icons.image_outlined, size: 18),
                label: Text(context.uiText('Ảnh gốc')),
              ),
              ButtonSegment(
                value: true,
                icon: const Icon(Icons.auto_fix_high, size: 18),
                label: Text(context.uiText(processedLabel)),
              ),
            ],
            selected: {_useProcessedImage},
            onSelectionChanged: _locked
                ? null
                : (selected) => setState(
                    () => _useProcessedImage = selected.first,
                  ),
          ),
        if (_cutoutBytes != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            context.uiText(
              'Ảnh tách nền lưu dạng PNG trong suốt; bản xem trước đặt trên nền trắng.',
            ),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            OutlinedButton.icon(
              key: const ValueKey('around-crop'),
              onPressed: _locked ? null : _cropSubject,
              icon: const Icon(Icons.crop_outlined),
              label: Text(context.uiText('Crop vật chính')),
            ),
            OutlinedButton.icon(
              key: const ValueKey('around-remove-bg'),
              onPressed: _locked || _croppedPhoto == null
                  ? null
                  : _removeBackground,
              icon: const Icon(Icons.format_color_fill),
              label: Text(context.uiText('Tách nền')),
            ),
            if (_croppedPhoto == null)
              Text(
                context.uiText('Hãy crop vật chính trước để bật tính năng tách nền.'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            if (_croppedPhoto != null || _cutoutBytes != null)
              OutlinedButton.icon(
                key: const ValueKey('around-undo-cutout'),
                onPressed: _locked ? null : _undoCutout,
                icon: const Icon(Icons.replay_circle_filled_outlined),
                label: Text(context.uiText('Hoàn tác')),
              ),
          ],
        ),
        if (_cutoutMessage != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Semantics(
              key: const ValueKey('around-cutout-message-semantics'),
              container: true,
              liveRegion: true,
              label: context.uiText(_cutoutMessage!),
              child: ExcludeSemantics(
                child: Text(
                  context.uiText(_cutoutMessage!),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: successfulCutoutMessage
                        ? scheme.primary
                        : scheme.error,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ),
        if (_busy)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: LinearProgressIndicator(minHeight: 4),
          ),
      ],
    );
  }

  Future<void> _recognize() async {
    if (_locked || _photo == null) return;
    final epoch = _beginTask(_AroundMeTask.recognizing);
    if (epoch == null) return;
    _modeTouched = true;
    bool current() => _isCurrent(epoch);
    final recognitionPhoto = _croppedPhoto ?? _photo!;
    final language = _language.text.trim().toLowerCase();
    final meaningLanguage = Localizations.localeOf(context).toLanguageTag();
    setState(() => _message = null);
    try {
      List<AroundMeSuggestion> suggestions;
      if (_offline) {
        if (!await _recognition.offlineAvailable()) {
          if (!current()) return;
          final confirmed = await _confirmRecognition(
            'Tải bộ nhãn offline?',
            'Google Play services tải model nhãn đồ vật tiếng Anh. Việc này dùng dữ liệu mạng; không tải ảnh lên. Sau khi tải, hãy kiểm tra lại.',
          );
          if (!current() || !confirmed) return;
          await _recognition.requestOfflineModel();
          if (current())
            setState(
              () => _message =
                  'Đã yêu cầu tải. Hãy kiểm tra lại khi model sẵn sàng.',
            );
          return;
        }
        if (!current()) return;
        suggestions = await _recognition.offline(recognitionPhoto);
      } else {
        final target = await _recognition.apiTarget();
        if (!current()) return;
        if (target == null) {
          setState(
            () => _message =
                'Hãy cấu hình model chat hỗ trợ ảnh trong Server & API. Chế độ chỉ offline chặn gửi ảnh.',
          );
          return;
        }
        final confirmed = await _confirmRecognition(
          'Gửi ảnh này?',
          'Ảnh đã thu nhỏ sẽ được gửi đến API này và có thể phát sinh phí. Không tự chuyển sang nhà cung cấp khác.',
          recipient: target.label,
        );
        if (!current() || !confirmed) return;
        suggestions = await _recognition.online(
          recognitionPhoto,
          target,
          language,
          meaningLanguage,
        );
      }
      if (!current()) return;
      if (suggestions.isEmpty) {
        setState(
          () => _message =
              'Chưa thấy đồ vật rõ ràng. Hãy tự đặt tên hoặc chọn ảnh khác.',
        );
        return;
      }
      final selected = await showAppGlassDialog<AroundMeSuggestion>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(context.uiText('Xem lại gợi ý đồ vật')),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    context.uiText(
                      'Gợi ý có thể sai. Khi chọn sẽ thay từ, nghĩa và ngôn ngữ, không thay ghi chú. Nhãn offline là tiếng Anh; hãy tự thêm nghĩa.',
                    ),
                  ),
                  for (final candidate in suggestions)
                    ListTile(
                      title: Text(candidate.word),
                      subtitle: Text(candidate.meaning),
                      onTap: () => Navigator.pop(dialogContext, candidate),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(context.uiText('Hủy')),
            ),
          ],
        ),
      );
      if (!current() || selected == null) return;
      setState(() {
        _word.text = selected.word;
        _meaning.text = selected.meaning;
        _language.text = selected.language;
      });
    } catch (_) {
      if (current())
        setState(
          () => _message =
              'Chưa nhận diện được. Kiểm tra model, mạng hoặc Play services; bạn vẫn có thể tự nhập.',
        );
    } finally {
      _finishTask(epoch);
    }
  }

  Future<bool> _confirmRecognition(
    String title,
    String message, {
    String? recipient,
  }) async =>
      await showAppGlassDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(context.uiText(title)),
          content: Text(
            '${context.uiText(message)}${recipient == null ? '' : '\n\n$recipient'}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(context.uiText('Hủy')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(context.uiText('Xác nhận')),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _save() async {
    if (_locked || _photo == null || !_form.currentState!.validate()) return;
    final photoToSave = _useProcessedImage
        ? (_cutoutBytes ?? _croppedPhoto ?? _photo!)
        : _photo!;
    final draft = AroundMeDraft(
      photo: photoToSave,
      word: _word.text,
      meaning: _meaning.text,
      language: _language.text,
      note: _note.text,
    );
    final epoch = _beginTask(_AroundMeTask.saving);
    if (epoch == null) return;
    bool current() => _isCurrent(epoch);
    setState(() => _message = null);
    try {
      final existing = _collector.lookup(
        draft.word.trim(),
        draft.language.trim().toLowerCase(),
      );
      String? approved;
      if (existing != null) {
        if (existing.ambiguous) {
          setState(
            () => _message =
                'Có nhiều mục từ trùng. Hãy chọn mục từ trong WordList trước.',
          );
          return;
        }
        if (existing.isFull) {
          setState(
            () => _message =
                'Từ này đã đủ hai ảnh. Hãy quản lý ảnh trong mục từ trước.',
          );
          return;
        }
        final ok = await showAppGlassDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(context.uiText('Bổ sung vào từ đã có?')),
            content: Text(
              context.uiText(
                'Giữ nghĩa và ảnh cũ; thêm ảnh vào ô trống cùng ngữ cảnh mới.',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(context.uiText('Hủy')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(context.uiText('Xác nhận')),
              ),
            ],
          ),
        );
        if (!current() || ok != true) return;
        approved = existing.id;
      }
      final result = await _collector.save(
        draft,
        isCurrent: current,
        approvedExistingId: approved,
      );
      if (!current()) return;
      if (result == AroundMeSaveStatus.saved) {
        // Accepted provider mutation, not a cloud/durable-write guarantee.
        Navigator.pop(context, true);
        return;
      }
      setState(
        () => _message = switch (result) {
          AroundMeSaveStatus.full =>
            'Từ này đã đủ hai ảnh. Hãy quản lý ảnh trong mục từ trước.',
          AroundMeSaveStatus.changed ||
          AroundMeSaveStatus.duplicateNeedsApproval =>
            'Từ đã thay đổi. Kiểm tra và xác nhận lưu lại.',
          _ => 'Chưa lưu được. Ảnh và nội dung vẫn ở đây để thử lại.',
        },
      );
    } catch (_) {
      if (current())
        setState(
          () =>
              _message = 'Chưa lưu được. Ảnh và nội dung vẫn ở đây để thử lại.',
        );
    } finally {
      _finishTask(epoch);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.uiText('Sưu tầm quanh tôi'))),
    body: SafeArea(
      top: false,
      child: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            Text(
              context.uiText(
                'Tự đặt tên đồ vật hoặc yêu cầu gợi ý. Chỉ gửi ảnh đến API sau khi xác nhận.',
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            if (_photo != null) _buildPhotoPreview(context),
            Wrap(
              spacing: AppSpacing.sm,
              children: [
                if (!kIsWeb &&
                    (defaultTargetPlatform == TargetPlatform.android ||
                        defaultTargetPlatform == TargetPlatform.iOS))
                  OutlinedButton.icon(
                    key: const ValueKey('around-camera'),
                    onPressed: _locked ? null : () => _pick(true),
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: Text(context.uiText('Chụp ảnh')),
                  ),
                OutlinedButton.icon(
                  key: const ValueKey('around-gallery'),
                  onPressed: _locked ? null : () => _pick(false),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: Text(context.uiText('Chọn ảnh')),
                ),
              ],
            ),
            Text(
              context.uiText(
                'Giữ bối cảnh ảnh để dễ nhớ. Chỉ lưu khi bạn xác nhận.',
              ),
            ),
            TextFormField(
              key: const ValueKey('around-word'),
              controller: _word,
              enabled: !_locked,
              maxLength: 120,
              decoration: InputDecoration(
                labelText: context.uiText('Từ hoặc cụm từ'),
              ),
              validator: (value) => (value?.trim().length ?? 0) < 2
                  ? context.uiText('Nhập từ có ít nhất hai ký tự.')
                  : null,
            ),
            TextFormField(
              key: const ValueKey('around-meaning'),
              controller: _meaning,
              enabled: !_locked,
              maxLength: 1000,
              decoration: InputDecoration(labelText: context.uiText('Nghĩa')),
              validator: (value) => (value?.trim().isEmpty ?? true)
                  ? context.uiText('Nhập nghĩa để xem lại trước khi lưu.')
                  : null,
            ),
            TextFormField(
              key: const ValueKey('around-language'),
              controller: _language,
              enabled: !_locked,
              maxLength: 4,
              decoration: InputDecoration(
                labelText: context.uiText('Mã ngôn ngữ (en, vi, pi...)'),
              ),
              validator: (value) =>
                  RegExp(
                    r'^[a-z]{2,4}$',
                  ).hasMatch((value ?? '').trim().toLowerCase())
                  ? null
                  : context.uiText('Dùng mã ngôn ngữ từ 2 đến 4 chữ cái.'),
            ),
            TextFormField(
              key: const ValueKey('around-note'),
              controller: _note,
              enabled: !_locked,
              maxLength: 2000,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: context.uiText('Ghi chú nơi gặp / câu ví dụ'),
              ),
            ),
            if (_message != null)
              Text(
                context.uiText(_message!),
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            if (_busy && _photo == null) const LinearProgressIndicator(),
            FilledButton.icon(
              key: const ValueKey('around-save'),
              onPressed: _locked || _photo == null ? null : _save,
              icon: const Icon(Icons.bookmark_add_outlined),
              label: Text(context.uiText('Xem lại và lưu từ')),
            ),
            if (_photo != null) ...[
              const SizedBox(height: AppSpacing.md),
              SwitchListTile(
                title: Text(context.uiText('Dùng nhãn đồ vật offline')),
                subtitle: Text(
                  context.uiText(
                    'Model Android tùy chọn qua Google Play services. Không tự chuyển sang API.',
                  ),
                ),
                value: _offline,
                onChanged: _locked || !AroundMeRecognition.supportsOffline
                    ? null
                    : _setOffline,
              ),
              OutlinedButton.icon(
                key: const ValueKey('around-recognize'),
                onPressed: _locked ? null : _recognize,
                icon: const Icon(Icons.auto_awesome_outlined),
                label: Text(context.uiText('Gợi ý đồ vật (tùy chọn)')),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

/// User-controlled crop sheet. It never guesses which object is the subject.
class _AroundMeCropOverlay extends StatefulWidget {
  const _AroundMeCropOverlay({required this.bytes});

  final Uint8List bytes;

  @override
  State<_AroundMeCropOverlay> createState() => _AroundMeCropOverlayState();
}

class _AroundMeCropOverlayState extends State<_AroundMeCropOverlay> {
  static const double _viewportHeight = 260;
  static const double _minimumSelectionEdge = 24;

  late final AroundMeImageSize? _imageSize =
      readAroundMeImageSize(widget.bytes);
  Offset? _dragStart;
  Offset? _dragEnd;
  bool _selectingImage = false;
  int? _cropPointer;

  Rect? _selectionRect(AroundMeCropViewport viewport) {
    final start = _dragStart;
    final end = _dragEnd;
    if (start == null || end == null) return null;
    if (viewport.mapSelection(
          start.dx,
          start.dy,
          end.dx,
          end.dy,
          minSelectionEdge: _minimumSelectionEdge,
        ) ==
        null) {
      return null;
    }
    final left = min(start.dx, end.dx)
        .clamp(viewport.imageLeft, viewport.imageLeft + viewport.displayedWidth)
        .toDouble();
    final top = min(start.dy, end.dy)
        .clamp(viewport.imageTop, viewport.imageTop + viewport.displayedHeight)
        .toDouble();
    final right = max(start.dx, end.dx)
        .clamp(viewport.imageLeft, viewport.imageLeft + viewport.displayedWidth)
        .toDouble();
    final bottom = max(start.dy, end.dy)
        .clamp(viewport.imageTop, viewport.imageTop + viewport.displayedHeight)
        .toDouble();
    return Rect.fromLTRB(left, top, right, bottom);
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      // Keep scrolling on small screens, but never steal a vertical gesture
      // that started inside the photo. Outside the photo scroll remains active.
      physics: _selectingImage ? const NeverScrollableScrollPhysics() : null,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final imageSize = _imageSize;
          final viewport = imageSize == null
              ? null
              : AroundMeCropViewport(
                  imageWidth: imageSize.width,
                  imageHeight: imageSize.height,
                  viewportWidth: max(
                    0.0,
                    constraints.maxWidth - AppSpacing.lg * 2,
                  ).toDouble(),
                  viewportHeight: _viewportHeight,
                );
          final imageRect = viewport == null
              ? null
              : Rect.fromLTWH(
                  viewport.imageLeft,
                  viewport.imageTop,
                  viewport.displayedWidth,
                  viewport.displayedHeight,
                );
          final selection =
              viewport == null ? null : _selectionRect(viewport);
          final crop = viewport == null || _dragStart == null || _dragEnd == null
              ? null
              : viewport.mapSelection(
                  _dragStart!.dx,
                  _dragStart!.dy,
                  _dragEnd!.dx,
                  _dragEnd!.dy,
                  minSelectionEdge: _minimumSelectionEdge,
                );
          final scheme = Theme.of(context).colorScheme;

          return Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        context.uiText('Crop vật chính'),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    OutlinedButton(
                      key: const ValueKey('around-crop-cancel'),
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(context.uiText('Hủy')),
                    ),
                  ],
                ),
                Text(
                  context.uiText(
                    'Kéo để chọn vùng vật chính. Vùng tối là phần sẽ bỏ.',
                  ),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.sm),
                Semantics(
                  key: const ValueKey('around-crop-viewport-semantics'),
                  container: true,
                  label: context.uiText('Vùng chọn crop ảnh'),
                  hint: context.uiText(
                    'Kéo để chọn vùng; nếu không thể kéo, hãy chọn Dùng toàn bộ ảnh.',
                  ),
                  child: Container(
                    key: const ValueKey('around-crop-viewport'),
                    height: _viewportHeight,
                    width: double.infinity,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(AppRadius.control),
                      border: Border.all(color: scheme.outlineVariant),
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (imageRect != null)
                          Positioned.fromRect(
                            rect: imageRect,
                            child: Image.memory(
                              widget.bytes,
                              fit: BoxFit.fill,
                              semanticLabel: context.uiText('Ảnh cần crop'),
                            ),
                          ),
                        if (imageRect != null && selection != null)
                          Positioned.fill(
                            child: IgnorePointer(
                              child: CustomPaint(
                                painter: _AroundMeCropPainter(
                                  imageRect: imageRect,
                                  selection: selection,
                                  shade: Colors.black54,
                                  border: scheme.primary,
                                ),
                              ),
                            ),
                          ),
                        Positioned.fill(
                          // Raw pointer events keep the entire selection even
                          // when a vertical drag would lose the gesture arena
                          // to an enclosing scrollable. Follow one finger only.
                          child: Listener(
                            behavior: HitTestBehavior.opaque,
                            onPointerDown: viewport == null ? null : (event) {
                              if (_cropPointer != null) return;
                              setState(() {
                                _cropPointer = event.pointer;
                                _selectingImage = true;
                                _dragStart = event.localPosition;
                                _dragEnd = event.localPosition;
                              });
                            },
                            onPointerMove: (event) {
                              if (event.pointer != _cropPointer) return;
                              setState(() => _dragEnd = event.localPosition);
                            },
                            onPointerUp: (event) {
                              if (event.pointer != _cropPointer) return;
                              setState(() {
                                _dragEnd = event.localPosition;
                                _cropPointer = null;
                                _selectingImage = false;
                              });
                            },
                            onPointerCancel: (event) {
                              if (event.pointer != _cropPointer) return;
                              setState(() {
                                _cropPointer = null;
                                _selectingImage = false;
                                _dragStart = null;
                                _dragEnd = null;
                              });
                            },
                          ),
                        ),
                        if (imageRect == null)
                          Center(
                            child: Padding(
                              padding: const EdgeInsets.all(AppSpacing.md),
                              child: Text(
                                context.uiText(
                                  'Không đọc được ảnh. Chọn ảnh JPEG hoặc PNG nhỏ hơn.',
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                OutlinedButton.icon(
                  key: const ValueKey('around-crop-whole'),
                  onPressed: imageSize == null
                      ? null
                      : () => Navigator.of(context).pop(
                          AroundMePixelCrop(
                            left: 0,
                            top: 0,
                            width: imageSize.width,
                            height: imageSize.height,
                          ),
                        ),
                  icon: const Icon(Icons.crop_free),
                  label: Text(context.uiText('Dùng toàn bộ ảnh')),
                ),
                const SizedBox(height: AppSpacing.md),
                FilledButton.icon(
                  key: const ValueKey('around-crop-apply'),
                  onPressed: crop == null
                      ? null
                      : () => Navigator.of(context).pop(crop),
                  icon: const Icon(Icons.check),
                  label: Text(context.uiText('Áp dụng crop')),
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
}

class _AroundMeCropPainter extends CustomPainter {
  const _AroundMeCropPainter({
    required this.imageRect,
    required this.selection,
    required this.shade,
    required this.border,
  });

  final Rect imageRect;
  final Rect selection;
  final Color shade;
  final Color border;

  @override
  void paint(Canvas canvas, Size size) {
    final shadePaint = Paint()..color = shade;
    _drawIfVisible(
      canvas,
      Rect.fromLTRB(
        imageRect.left,
        imageRect.top,
        imageRect.right,
        selection.top,
      ),
      shadePaint,
    );
    _drawIfVisible(
      canvas,
      Rect.fromLTRB(
        imageRect.left,
        selection.bottom,
        imageRect.right,
        imageRect.bottom,
      ),
      shadePaint,
    );
    _drawIfVisible(
      canvas,
      Rect.fromLTRB(
        imageRect.left,
        selection.top,
        selection.left,
        selection.bottom,
      ),
      shadePaint,
    );
    _drawIfVisible(
      canvas,
      Rect.fromLTRB(
        selection.right,
        selection.top,
        imageRect.right,
        selection.bottom,
      ),
      shadePaint,
    );
    canvas.drawRect(
      selection,
      Paint()
        ..color = border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  void _drawIfVisible(Canvas canvas, Rect rect, Paint paint) {
    if (rect.width > 0 && rect.height > 0) canvas.drawRect(rect, paint);
  }

  @override
  bool shouldRepaint(covariant _AroundMeCropPainter oldDelegate) =>
      oldDelegate.imageRect != imageRect ||
      oldDelegate.selection != selection ||
      oldDelegate.shade != shade ||
      oldDelegate.border != border;
}
