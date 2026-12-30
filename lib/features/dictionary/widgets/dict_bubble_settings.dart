import 'package:flutter/services.dart';
import 'package:in4up/core/language/localized_material.dart';

/// Explicit opt-in. No clipboard, accessibility, capture or auto-start.
class DictBubbleSettings extends StatefulWidget {
  const DictBubbleSettings({super.key});

  @override
  State<DictBubbleSettings> createState() => _DictBubbleSettingsState();
}

class _DictBubbleSettingsState extends State<DictBubbleSettings> with WidgetsBindingObserver {
  static const _channel = MethodChannel('in4up/dictionary_bubble');
  bool _permission = false;
  bool _running = false;
  bool _busy = true;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh({bool finish = true}) async {
    try {
      final status = await _channel.invokeMapMethod<String, dynamic>('status');
      if (!mounted) return;
      setState(() { _permission = status?['permission'] == true;
        _running = status?['running'] == true; _busy = !finish; _error = false; });
    } catch (_) {
      if (mounted) setState(() { _busy = false; _error = true; });
    }
  }

  Future<void> _permissionSettings() async {
    try {
      final ok = await _channel.invokeMethod<bool>('permission');
      if (ok != true && mounted) setState(() => _error = true);
    } catch (_) { if (mounted) setState(() => _error = true); }
  }

  Future<void> _change(bool start) async {
    setState(() { _busy = true; _error = false; });
    try {
      final ok = await _channel.invokeMethod<bool>(start ? 'start' : 'stop',
        start ? {'locale': Localizations.localeOf(context).toLanguageTag()} : null);
      if (!mounted) return;
      if (ok != true) { setState(() { _error = true; _busy = false; }); return; }
      // Starting/stopping the service is asynchronous. Keep controls disabled
      // while observing it, and report failure if it never reaches the state.
      for (var i = 0; i < 12; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 400));
        if (!mounted) return;
        await _refresh(finish: false);
        if (!mounted) return;
        if (_error) return;
        if (_running == start) {
          setState(() => _busy = false);
          return;
        }
      }
      if (mounted) setState(() { _busy = false; _error = true; });
    } catch (_) {
      if (mounted) setState(() { _error = true; _busy = false; });
    }
  }

  @override
  void dispose() { WidgetsBinding.instance.removeObserver(this); super.dispose(); }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.uiText('Bong bóng tra từ')),
    // Scrollable, and the control buttons live in the content at full width:
    // on a narrow dialog with large system text a single long button label
    // ("Mở cài đặt quyền" at 2x) is wider than the actions bar and would
    // overflow it. Full-width buttons let the label wrap instead (THƯ-50).
    content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(context.uiText('Bật bong bóng để nhập và tra từ trên ứng dụng khác. Cần quyền hiển thị trên ứng dụng khác; không đọc clipboard hoặc chụp màn hình.')),
        const SizedBox(height: 12),
        Text(_running ? context.uiText('Bong bóng đang bật.') : context.uiText('Bong bóng đang tắt.')),
        if (_error) Text(context.uiText('Không thể điều khiển bong bóng. Hãy kiểm tra quyền và thử lại.')),
        if (!_permission) ...[
          const SizedBox(height: 12),
          TextButton(onPressed: _busy ? null : _permissionSettings,
            child: Text(context.uiText('Mở cài đặt quyền'))),
        ],
        if (_permission || _running) ...[
          const SizedBox(height: 8),
          TextButton(onPressed: _busy ? null : () => _change(!_running),
            child: Text(_running ? context.uiText('Tắt bong bóng') : context.uiText('Bật bong bóng'))),
        ],
      ])),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: Text(context.uiText('Đóng'))),
    ],
  );
}
