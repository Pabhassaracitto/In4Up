import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/language/localized_material.dart';
import '../../core/theme/app_spacing.dart';
import '../../providers/vocabulary_provider.dart';
import 'around_me_capture.dart';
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
  });
  final Future<Uint8List?> Function(bool camera)? pickPhoto;
  final Future<Uint8List?> Function(Uint8List)? preparePhoto;
  final AroundMeCollector? collector;
  final AroundMeRecognition? recognition;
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
    final draft = AroundMeDraft(
      photo: _photo!,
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
            if (_photo != null)
              Image.memory(
                _photo!,
                height: 220,
                fit: BoxFit.contain,
                semanticLabel: context.uiText('Ảnh đã chọn'),
              ),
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
