import 'dart:math' show max, min;
import 'dart:typed_data';
import 'dart:ui' show Offset, Rect;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/language/localized_material.dart';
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
    this.collector,
    this.recognition,
    this.removeBackground,
  });
  final Future<Uint8List?> Function(bool camera)? pickPhoto;
  final Future<Uint8List?> Function(Uint8List)? preparePhoto;
  final AroundMeCollector? collector;
  final AroundMeRecognition? recognition;
  /// Tách nền — default là BackgroundRemovalService (ML Kit trên thiết bị).
  /// Injectable cho test deterministic fallback.
  final Future<Uint8List?> Function(Uint8List)? removeBackground;
  @override
  State<AroundMeScreen> createState() => _AroundMeScreenState();
}

class _AroundMeScreenState extends State<AroundMeScreen> {
  final _word = TextEditingController(), _meaning = TextEditingController();
  final _language = TextEditingController(text: 'en'),
      _note = TextEditingController();
  final _form = GlobalKey<FormState>();
  Uint8List? _photo;
  bool _busy = false;
  String? _message;
  int _epoch = 0;
  bool _offline = false;
  bool _modeTouched = false;

  // ── VOCAB-CUTOUT-001 (THƯ-15 · P1) — crop vật chính + tách nền ──
  // _croppedPhoto: ảnh sau crop thủ công (JPEG); null = chưa crop.
  // _cropRect: vùng crop đang áp dụng (pixel ảnh thật) — để UI biết đã crop.
  // _cutoutBytes: PNG alpha từ BackgroundRemovalService (ML Kit trên thiết
  // bị). _showCutout: hiện/lưu cutout (nền trắng preview) hay ảnh gốc.
  Uint8List? _croppedPhoto;
  Rect? _cropRect;
  Uint8List? _cutoutBytes;
  bool _showCutout = false;
  bool _removing = false;
  String? _cutoutMessage;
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
    final epoch = ++_epoch;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final picker = widget.pickPhoto;
      final bytes = picker != null
          ? await picker(camera)
          : camera
          ? await VocabImageService.instance.pickCameraBytes()
          : await VocabImageService.instance.pickGalleryBytes();
      if (!mounted || epoch != _epoch || bytes == null) return;
      final prepare = widget.preparePhoto;
      final photo = prepare != null
          ? await prepare(bytes)
          : await compute(prepareAroundMePhoto, bytes);
      if (!mounted || epoch != _epoch) return;
      setState(() {
        if (photo != null) {
          _photo = photo;
          // Ảnh mới ⇒ bỏ crop + cutout cũ (không mang trạng thái ảnh cũ).
          _croppedPhoto = null;
          _cropRect = null;
          _cutoutBytes = null;
          _showCutout = false;
          _cutoutMessage = null;
        } else {
          _message = 'Không đọc được ảnh. Chọn ảnh JPEG hoặc PNG nhỏ hơn.';
        }
      });
    } catch (_) {
      if (mounted && epoch == _epoch)
        setState(
          () => _message =
              'Không mở được camera hoặc ảnh. Kiểm tra quyền rồi thử lại.',
        );
    } finally {
      if (mounted && epoch == _epoch) setState(() => _busy = false);
    }
  }

  // ── VOCAB-CUTOUT-001 — crop vật chính thủ công ──────────────────────

  /// Mở overlay crop trên ảnh đang làm việc (crop của crop cũng được).
  Future<void> _cropSubject() async {
    final photo = _croppedPhoto ?? _photo;
    if (photo == null || _busy || _removing) return;
    await showAppGlassModalSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _AroundMeCropOverlay(
        bytes: photo,
        onApply: _applyCrop,
        onDismiss: () => Navigator.of(context).pop(),
      ),
    );
  }

  /// Áp dụng vùng crop [rect] (pixel ảnh thật) → ảnh crop mới.
  /// Crop thay ảnh làm việc ⇒ cutout cũ BẮT BUỘC phải làm lại (không
  /// mang cutout của vùng cũ sang). crop lỗi ⇒ giữ ảnh cũ + thông báo.
  Future<void> _applyCrop(Rect rect) async {
    final photo = _croppedPhoto ?? _photo;
    if (photo == null) return;
    final epoch = ++_epoch;
    setState(() {
      _busy = true;
      _cutoutMessage = null;
    });
    try {
      final cropped = await compute(cropAroundMeImageArgs, (
        photo,
        rect.left.round(),
        rect.top.round(),
        rect.width.round(),
        rect.height.round(),
      ));
      final normalized =
          cropped == null ? null : normalizeAroundMeCutout(cropped);
      if (!mounted || epoch != _epoch) return;
      if (normalized == null) {
        setState(
          () => _cutoutMessage =
              context.uiText('Không crop được vùng này. Thử vùng khác.'),
        );
        return;
      }
      setState(() {
        _croppedPhoto = normalized;
        _cropRect = rect;
        // Vùng thay ⇒ cutout cũ vô hiệu, phải tách nền lại.
        _cutoutBytes = null;
        _showCutout = false;
        _cutoutMessage = context.uiText('Đã crop vật chính.');
      });
    } finally {
      if (mounted && epoch == _epoch) setState(() => _busy = false);
    }
  }

  // ── VOCAB-CUTOUT-001 — tách nền (tái dụng service có sẵn) ───────────

  /// Tách nền bằng BackgroundRemovalService (ML Kit trên thiết bị, KHÔNG
  /// gửi ảnh qua mạng). Thành công ⇒ cutout PNG alpha; thất bại/không
  /// khả dụng ⇒ GIỮ ẢNH GỐC + thông báo, cho thử lại (nút vẫn bấm được).
  Future<void> _removeBackground() async {
    final source = _croppedPhoto ?? _photo;
    if (source == null || _removing || _busy) return;
    final epoch = ++_epoch;
    setState(() {
      _removing = true;
      _cutoutMessage = null;
    });
    try {
      final cutout = await (widget.removeBackground ??
              BackgroundRemovalService.instance.removeBackground)(source);
      if (!mounted || epoch != _epoch) return;
      final normalized =
          cutout == null ? null : normalizeAroundMeCutoutPng(cutout);
      setState(() {
        _removing = false;
        if (normalized == null) {
          _cutoutBytes = null;
          _showCutout = false;
          _cutoutMessage = context.uiText(
            'Chưa thể tách nền trên thiết bị này. Ảnh gốc vẫn được giữ nguyên.',
          );
        } else {
          _cutoutBytes = normalized;
          _showCutout = true;
          _cutoutMessage =
              context.uiText('Đã tách nền bằng Google ML Kit.');
        }
      });
    } catch (_) {
      if (mounted && epoch == _epoch)
        setState(() {
          _removing = false;
          _cutoutMessage = context.uiText(
            'Chưa thể tách nền trên thiết bị này. Ảnh gốc vẫn được giữ nguyên.',
          );
        });
    }
  }

  /// Hoàn tác crop + cutout ⇒ về ảnh gốc đang có. Không xóa ảnh đã lưu.
  void _undoCutout() {
    if (_croppedPhoto == null &&
        _cutoutBytes == null &&
        _cropRect == null) {
      return;
    }
    setState(() {
      _croppedPhoto = null;
      _cropRect = null;
      _cutoutBytes = null;
      _showCutout = false;
      _cutoutMessage = null;
    });
  }

  // ── Preview ảnh + công cụ crop/tách nền ─────────────────────────────

  Widget _buildPhotoPreview(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final showCutout = _showCutout && _cutoutBytes != null;
    // VOCAB-CUTOUT-001: cutout là PNG alpha — hiển thị trên Container
    // TRẮNG #FFFFFF để trông như ảnh đã ghép nền trắng (ảnh LƯU vẫn là
    // alpha; xem ADR-0102). Ảnh gốc/crop hiển thị trên nền thông thường.
    final previewBytes =
        showCutout ? _cutoutBytes! : (_croppedPhoto ?? _photo!);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 220,
          width: double.infinity,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: showCutout ? Colors.white : null,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Image.memory(
            previewBytes,
            fit: BoxFit.contain,
            semanticLabel: context.uiText('Ảnh đã chọn'),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (_cutoutBytes != null)
          SegmentedButton<bool>(
            segments: [
              ButtonSegment(
                value: false,
                icon: const Icon(Icons.image_outlined, size: 16),
                label: Text(context.uiText('Ảnh gốc')),
              ),
              ButtonSegment(
                value: true,
                icon: const Icon(Icons.auto_fix_high, size: 16),
                label: Text(context.uiText('Đã tách nền')),
              ),
            ],
            selected: {_showCutout},
            onSelectionChanged: (selected) =>
                setState(() => _showCutout = selected.first),
          ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          children: [
            OutlinedButton.icon(
              key: const ValueKey('around-crop'),
              onPressed: _busy || _removing ? null : _cropSubject,
              icon: const Icon(Icons.crop_outlined, size: 18),
              label: Text(context.uiText('Crop vật chính')),
            ),
            OutlinedButton.icon(
              key: const ValueKey('around-remove-bg'),
              onPressed: _busy || _removing || _photo == null ? null : _removeBackground,
              icon: const Icon(Icons.format_color_fill, size: 18),
              label: Text(context.uiText('Tách nền')),
            ),
            if (_croppedPhoto != null || _cutoutBytes != null)
              OutlinedButton.icon(
                key: const ValueKey('around-undo-cutout'),
                onPressed: _busy || _removing ? null : _undoCutout,
                icon: const Icon(Icons.replay_circle_filled_outlined, size: 18),
                label: Text(context.uiText('Hoàn tác')),
              ),
          ],
        ),
        if (_cutoutMessage != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Text(
              context.uiText(_cutoutMessage!),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _cutoutBytes == null ? Colors.orange.shade300 : Colors.green.shade300,
                fontSize: 11.5,
              ),
            ),
          ),
        if (_removing)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 4),
            child: LinearProgressIndicator(minHeight: 4),
          ),
      ],
    );
  }

  Future<void> _recognize() async {
    if (_busy || _photo == null) return;
    _modeTouched = true;
    final epoch = ++_epoch;
    bool current() => mounted && epoch == _epoch;
    final language = _language.text.trim().toLowerCase();
    final meaningLanguage = Localizations.localeOf(context).toLanguageTag();
    setState(() {
      _busy = true;
      _message = null;
    });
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
        suggestions = await _recognition.offline(_photo!);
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
          _photo!,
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
      if (current()) setState(() => _busy = false);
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
    if (_busy || _photo == null || !_form.currentState!.validate()) return;
    // VOCAB-CUTOUT-001: ảnh lưu là cutout PNG alpha (nền trắng preview)
    // khi người dùng chọn «Đã tách nền»; còn lại là ảnh crop hoặc ảnh gốc.
    final photoBytes = _showCutout && _cutoutBytes != null
        ? _cutoutBytes!
        : (_croppedPhoto ?? _photo!);
    final draft = AroundMeDraft(
      photo: photoBytes,
      word: _word.text,
      meaning: _meaning.text,
      language: _language.text,
      note: _note.text,
    );
    final epoch = ++_epoch;
    bool current() => mounted && epoch == _epoch;
    setState(() {
      _busy = true;
      _message = null;
    });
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
      if (current()) setState(() => _busy = false);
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
                    onPressed: _busy ? null : () => _pick(true),
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: Text(context.uiText('Chụp ảnh')),
                  ),
                OutlinedButton.icon(
                  key: const ValueKey('around-gallery'),
                  onPressed: _busy ? null : () => _pick(false),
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
              enabled: !_busy,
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
              enabled: !_busy,
              maxLength: 1000,
              decoration: InputDecoration(labelText: context.uiText('Nghĩa')),
              validator: (value) => (value?.trim().isEmpty ?? true)
                  ? context.uiText('Nhập nghĩa để xem lại trước khi lưu.')
                  : null,
            ),
            TextFormField(
              key: const ValueKey('around-language'),
              controller: _language,
              enabled: !_busy,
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
              enabled: !_busy,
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
            if (_busy) const LinearProgressIndicator(),
            FilledButton.icon(
              key: const ValueKey('around-save'),
              onPressed: _busy || _photo == null ? null : _save,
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
                onChanged: _busy || !AroundMeRecognition.supportsOffline
                    ? null
                    : _setOffline,
              ),
              OutlinedButton.icon(
                key: const ValueKey('around-recognize'),
                onPressed: _busy ? null : _recognize,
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

/// VOCAB-CUTOUT-001 (THƯ-15 · P1) — overlay crop thủ công trên ảnh.
///
/// Kéo để chọn vùng vật chính. KHÔNG hứa nhận diện chủ thể — người dùng
/// tự chọn vùng; crop chỉ thu hẹp khu vực xử lý. Vùng được ánh xạ từ
/// tọa độ hiển thị về pixel ảnh thật qua tỷ lệ thu nhỏ (contain).
class _AroundMeCropOverlay extends StatefulWidget {
  const _AroundMeCropOverlay({
    required this.bytes,
    required this.onApply,
    required this.onDismiss,
  });

  final Uint8List bytes;
  final ValueChanged<Rect> onApply;
  final VoidCallback onDismiss;

  @override
  State<_AroundMeCropOverlay> createState() => _AroundMeCropOverlayState();
}

class _AroundMeCropOverlayState extends State<_AroundMeCropOverlay> {
  int _imgW = 0;
  int _imgH = 0;
  Offset? _start;
  Offset? _end;

  /// Kích thước hiển thị của ảnh trong vùng crop (điểm).
  double _dispW = 0;
  double _dispH = 0;

  /// Tỷ lệ ảnh hiển thị / ảnh thật (điểm trên pixel).
  double get _scale => _dispW > 0 && _imgW > 0 ? _dispW / _imgW : 1;

  static const double _boxHeight = 260;
  static const double _minSelectPx = 24;

  @override
  void initState() {
    super.initState();
    _decodeDims();
  }

  Future<void> _decodeDims() async {
    try {
      final decoded = img.decodeImage(widget.bytes);
      if (decoded != null && decoded.width > 0 && decoded.height > 0) {
        if (mounted) setState(() {
          _imgW = decoded.width;
          _imgH = decoded.height;
        });
      }
    } catch (_) {
      /* Không giải mã được ⇒ overlay chỉ cho xem, không crop. */
    }
  }

  Rect? _selection() {
    final start = _start;
    final end = _end;
    if (start == null || end == null) return null;
    final left = min(start.dx, end.dx).clamp(0.0, _dispW);
    final top = min(start.dy, end.dy).clamp(0.0, _dispH);
    final right = max(start.dx, end.dx).clamp(0.0, _dispW);
    final bottom = max(start.dy, end.dy).clamp(0.0, _dispH);
    return Rect.fromLTRB(left, top, right, bottom);
  }

  void _finishSelection() {
    final sel = _selection();
    if (sel == null) return;
    if (sel.width < _minSelectPx || sel.height < _minSelectPx) {
      // Vùng quá nhỏ ⇒ bỏ selection, để người dùng kéo lại.
      setState(() {
        _start = null;
        _end = null;
      });
      return;
    }
    // Ánh xạ về pixel ảnh thật (clip vào biên ảnh).
    final scale = _scale;
    final x = (sel.left / scale).round().clamp(0, max(0, _imgW - 1));
    final y = (sel.top / scale).round().clamp(0, max(0, _imgH - 1));
    final w = (sel.width / scale).round().clamp(1, _imgW - x);
    final h = (sel.height / scale).round().clamp(1, _imgH - y);
    widget.onApply(Rect.fromLTWH(x.toDouble(), y.toDouble(), w.toDouble(), h.toDouble()));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: Row(
              children: [
                Text(
                  context.uiText('Crop vật chính'),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                TextButton(
                  onPressed: widget.onDismiss,
                  child: Text(context.uiText('Bỏ')),
                ),
              ],
            ),
          ),
          Text(
            context.uiText('Kéo để chọn vùng vật chính. Vùng tối là phần sẽ bỏ.'),
            textAlign: TextAlign.center,
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
          ),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, constraints) {
              final boxW = constraints.maxWidth;
              if (_imgW > 0 && _imgH > 0) {
                final scale = min(boxW / _imgW, _boxHeight / _imgH);
                _dispW = _imgW * scale;
                _dispH = _imgH * scale;
              }
              final sel = _selection();
              return Container(
                height: _boxHeight,
                width: double.infinity,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Stack(
                  children: [
                    Align(
                      alignment: Alignment.center,
                      child: SizedBox(
                        width: _dispW,
                        height: _dispH,
                        child: Image.memory(
                          widget.bytes,
                          fit: BoxFit.fill,
                          semanticLabel: context.uiText('Ảnh cần crop'),
                        ),
                      ),
                    ),
                    // Tối vùng ngoài selection.
                    if (sel != null) ...[
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        child: IgnorePointer(
                          child: Container(height: sel.top, color: Colors.black54),
                        ),
                      ),
                      Positioned(
                        bottom: 0,
                        left: 0,
                        right: 0,
                        child: IgnorePointer(
                          child: Container(
                            height: _dispH - sel.bottom,
                            color: Colors.black54,
                          ),
                        ),
                      ),
                      Positioned(
                        top: sel.top,
                        bottom: _dispH - sel.bottom,
                        left: 0,
                        child: IgnorePointer(
                          child: Container(width: sel.left, color: Colors.black54),
                        ),
                      ),
                      Positioned(
                        top: sel.top,
                        bottom: _dispH - sel.bottom,
                        right: 0,
                        child: IgnorePointer(
                          child: Container(
                            width: _dispW - sel.right,
                            color: Colors.black54,
                          ),
                        ),
                      ),
                      Positioned(
                        left: sel.left,
                        top: sel.top,
                        child: IgnorePointer(
                          child: Container(
                            width: sel.width,
                            height: sel.height,
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: scheme.primary,
                                width: 1.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onPanStart: (details) => setState(() {
                        _start = details.localPosition;
                        _end = details.localPosition;
                      }),
                      onPanUpdate: (details) => setState(() => _end = details.localPosition),
                      onPanEnd: (_) => _finishSelection(),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: FilledButton.icon(
              onPressed: _selection() == null ? null : _finishSelection,
              icon: const Icon(Icons.check, size: 18),
              label: Text(context.uiText('Áp dụng crop')),
            ),
          ),
        ],
      ),
    );
  }
}
