// lib/screens/settings/ai_providers_screen.dart
//
// WP0 (API-001) + Apple HIG Calm Bento Upgrade — Màn "Server & API":
// cấu hình nhà cung cấp AI (cloud: Gemini/Groq/OpenRouter/OpenAI… hoặc
// server nhà: Ollama/LM Studio) + chính sách định tuyến offline/online.
//
// Nguyên tắc:
// - Chuỗi UI 100% qua AppLocalizations / context.uiText (rule vàng #5 — 8 locale).
// - Tên preset là proper noun (không dịch).
// - KHÔNG log/hiển thị apiKey ở dạng rõ (obscure text field).
// - Chưa cấu hình gì → app hành xử y hệt trước khi có tầng API.
// - Tương thích 100% hợp đồng MODEL-PICKER-001 (`_ModelPickerField`,
//   `_ProviderPickerField`, `_SearchPickerDialog`, `_RoutingTile`).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:in4up/core/language/localized_material.dart' hide Text;
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/app_glass.dart';
import 'package:in4up/core/theme/app_radius.dart';
import 'package:in4up/core/theme/app_spacing.dart';
import 'package:in4up/l10n/app_localizations.dart';
import 'package:in4up/services/ai_settings_cloud_sync.dart';
import 'package:in4up_ai/in4up_ai.dart';

/// Preset nhà cung cấp — chỉ là gợi ý điền nhanh form (KHÔNG kèm key).
class _Preset {
  final String name;
  final String baseUrl;
  final IconData icon;
  const _Preset(this.name, this.baseUrl, this.icon);
}

const _kPresets = <_Preset>[
  _Preset(
    'OpenRouter',
    'https://openrouter.ai/api/v1',
    Icons.hub_rounded,
  ),
  _Preset(
    'Gemini',
    'https://generativelanguage.googleapis.com/v1beta/openai',
    Icons.auto_awesome_rounded,
  ),
  _Preset(
    'Groq',
    'https://api.groq.com/openai/v1',
    Icons.bolt_rounded,
  ),
  _Preset(
    'OpenAI',
    'https://api.openai.com/v1',
    Icons.psychology_rounded,
  ),
  _Preset(
    'Ollama (LAN)',
    'http://192.168.1.10:11434',
    Icons.router_rounded,
  ),
  _Preset(
    'LM Studio (LAN)',
    'http://192.168.1.10:1234',
    Icons.desktop_windows_rounded,
  ),
];

class AiProvidersScreen extends StatefulWidget {
  const AiProvidersScreen({super.key});

  @override
  State<AiProvidersScreen> createState() => _AiProvidersScreenState();
}

class _AiProvidersScreenState extends State<AiProvidersScreen> {
  final _store = AiProviderStore.instance;
  bool _cloudAdvancedExpanded = false;

  @override
  void initState() {
    super.initState();
    _store.ensureLoaded();
  }

  void _showPrivacySheet(BuildContext context, AppLocalizations l10n) {
    showAppGlassModalSheet<void>(
      context: context,
      backgroundColor: AppColors.surfaceModal,
      shape: RoundedRectangleBorder(borderRadius: AppRadius.sheetTopBorder),
      builder: (sheetCtx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  const Icon(
                    Icons.verified_user_outlined,
                    color: AppColors.accentPrimary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      l10n.aiProvidersTitle,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                l10n.aiProvidersSubtitle,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13.5,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                l10n.aiProvidersPrivacy,
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 12.5,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // GLASS-SYNC-001: AppBar kính jade + nền thủy triều khi bật gương.
    final glassOn = AppGlassSettings.activeIn(context);
    return Scaffold(
      backgroundColor: AppColors.bgBase,
      appBar: AppBar(
        backgroundColor:
            glassOn ? Colors.transparent : AppColors.surfaceElevated,
        flexibleSpace: glassOn
            ? const AppleGlassSurface(
                layer: AppGlassLayer.bar,
                solidColor: AppColors.surfaceElevated,
                accentTint: AppColors.jade,
                child: SizedBox.expand(),
              )
            : null,
        title: Text(
          l10n.aiProvidersTitle,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: context.uiText('Quyền riêng tư & nguyên tắc BYOK'),
            constraints: const BoxConstraints(
              minWidth: AppSpacing.minTouchTarget,
              minHeight: AppSpacing.minTouchTarget,
            ),
            icon: const Icon(
              Icons.shield_outlined,
              color: AppColors.textSecondary,
              size: 20,
            ),
            onPressed: () => _showPrivacySheet(context, l10n),
          ),
        ],
      ),
      body: AppGlassPageBackdrop(
        accentColor: AppColors.jade,
        child: ListenableBuilder(
          listenable: _store,
          builder: (context, _) {
            final providers = _store.providers;
            return ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
            children: [
              // ── 1. TỔNG QUAN AI ĐANG CHẠY (Hero Bento) ─────────────────
              _RuntimeReportSection(store: _store),
              const SizedBox(height: 20),

              // ── 2. DANH SÁCH NHÀ CUNG CẤP AI ───────────────────────────
              Row(
                children: [
                  Expanded(
                    child: _SectionHeader(
                      icon: Icons.dns_rounded,
                      accent: AppColors.accentPrimary,
                      title: context.uiText('Nhà cung cấp AI'),
                      subtitle: providers.length > 1
                          ? context.uiText(
                              'Kéo để sắp xếp ưu tiên. Provider trên lỗi sẽ tự '
                              'chuyển sang provider kế tiếp theo thứ tự này.',
                            )
                          : l10n.aiProvidersSubtitle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonalIcon(
                    onPressed: () => _openForm(null),
                    style: FilledButton.styleFrom(
                      backgroundColor:
                          AppColors.accentPrimary.withValues(alpha: 0.18),
                      foregroundColor: AppColors.textPrimary,
                      minimumSize: const Size(0, AppSpacing.minTouchTarget),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: AppRadius.controlBorder,
                        side: BorderSide(
                          color: AppColors.accentPrimary.withValues(alpha: 0.4),
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: Text(
                      l10n.aiProviderAdd,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              if (providers.isEmpty)
                AppleBentoCard(
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.cloud_off_outlined,
                          color: AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          l10n.aiProvidersEmpty,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                ReorderableListView.builder(
                  key: const Key('ai-provider-reorder-list'),
                  shrinkWrap: true,
                  buildDefaultDragHandles: false,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: providers.length,
                  proxyDecorator: (child, _, animation) => Material(
                    color: Colors.transparent,
                    elevation: 8 * animation.value,
                    borderRadius: AppRadius.cardBorder,
                    child: child,
                  ),
                  onReorder: (oldIndex, newIndex) {
                    final next = List<AiProviderConfig>.from(providers);
                    if (newIndex > oldIndex) newIndex--;
                    final moved = next.removeAt(oldIndex);
                    next.insert(newIndex, moved);
                    unawaited(_store.reorderProviders(
                      next.map((p) => p.id).toList(),
                    ));
                  },
                  itemBuilder: (context, index) {
                    final p = providers[index];
                    return Padding(
                      key: ValueKey('ai-provider-${p.id}'),
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _ProviderCard(
                        config: p,
                        rankIndex: index,
                        showDragHandle: providers.length > 1,
                        onChanged: (next) => _store.upsert(next),
                        onEdit: () => _openForm(p),
                        onDeleted: () => _confirmDelete(p),
                      ),
                    );
                  },
                ),

              const SizedBox(height: 18),

              // ── 3. ĐỊNH TUYẾN ONLINE / OFFLINE THEO NĂNG LỰC ───────────
              _RoutingSection(store: _store),

              const SizedBox(height: 18),

              // ── 4. ĐỒNG BỘ FIREBASE (Gập gọn theo Calm Bento) ──────────
              _CloudSyncSection(
                expanded: _cloudAdvancedExpanded,
                onToggleExpanded: () => setState(
                  () => _cloudAdvancedExpanded = !_cloudAdvancedExpanded,
                ),
              ),
            ],
          );
          },
        ),
      ),
    );
  }

  Future<void> _openForm(AiProviderConfig? existing) async {
    final saved = await showAppGlassModalSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surfaceModal,
      shape: RoundedRectangleBorder(borderRadius: AppRadius.sheetTopBorder),
      builder: (_) => _ProviderFormDialog(existing: existing),
    );
    if (saved == true && mounted) {
      await _store.ensureLoaded();
    }
  }

  Future<void> _confirmDelete(AiProviderConfig config) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surfaceModal,
        title: Text(l10n.aiProviderDelete),
        content: Text(l10n.aiProviderDeleteConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.aiProviderCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.aiProviderDelete),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _store.remove(config.id);
    }
  }
}

class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String title;
  final String? subtitle;

  const _SectionHeader({
    required this.icon,
    required this.accent,
    required this.title,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 17, color: accent),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
              ),
            ),
          ],
        ),
        if (subtitle != null && subtitle!.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            subtitle!,
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 12,
              height: 1.35,
            ),
          ),
        ],
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Card 1 provider (Apple Grouped Bento Card — không tràn trên màn 320–360dp)
// ═══════════════════════════════════════════════════════════════════════════

class _ProviderCard extends StatefulWidget {
  final AiProviderConfig config;
  final int rankIndex;
  final bool showDragHandle;
  final ValueChanged<AiProviderConfig> onChanged;
  final VoidCallback onEdit;
  final VoidCallback onDeleted;

  const _ProviderCard({
    required this.config,
    required this.rankIndex,
    required this.showDragHandle,
    required this.onChanged,
    required this.onEdit,
    required this.onDeleted,
  });

  @override
  State<_ProviderCard> createState() => _ProviderCardState();
}

class _ProviderCardState extends State<_ProviderCard> {
  AiProviderHealth? _health;
  bool _testing = false;

  AiProviderConfig get _config => widget.config;

  Widget _buildModelBadge(
    BuildContext context, {
    required IconData icon,
    required String prefix,
    required String model,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AppColors.accentPrimary),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              context.uiText('$prefix: $model'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final modelBadges = <Widget>[
      if (_config.chatModel != null)
        _buildModelBadge(
          context,
          icon: Icons.chat_bubble_outline_rounded,
          prefix: l10n.aiProviderChatModel,
          model: _config.chatModel!,
        ),
      if (_config.translationModel != null)
        _buildModelBadge(
          context,
          icon: Icons.translate_rounded,
          prefix: l10n.aiRoutingTranslation,
          model: _config.translationModel!,
        ),
      if (_config.sttModel != null)
        _buildModelBadge(
          context,
          icon: Icons.graphic_eq_rounded,
          prefix: l10n.aiProviderSttModel,
          model: _config.sttModel!,
        ),
      if (_config.ttsModel != null)
        _buildModelBadge(
          context,
          icon: Icons.record_voice_over_outlined,
          prefix: l10n.aiProviderTtsModel,
          model: _config.ttsModel!,
        ),
    ];

    final activeAccent =
        _config.enabled ? AppColors.success : AppColors.textMuted;

    return AppleBentoCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 10),
      accentTint: _config.enabled ? AppColors.accentPrimary : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (widget.showDragHandle) ...[
                ReorderableDragStartListener(
                  index: widget.rankIndex,
                  child: SizedBox(
                    width: 32,
                    height: AppSpacing.minTouchTarget,
                    child: Center(
                      child: Icon(
                        Icons.drag_indicator_rounded,
                        size: 18,
                        color: Colors.white.withValues(alpha: 0.36),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 2),
              ],
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: activeAccent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: activeAccent.withValues(alpha: 0.30),
                  ),
                ),
                child: Center(
                  child: Text(
                    '#${widget.rankIndex + 1}',
                    style: TextStyle(
                      color: activeAccent,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _config.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _config.baseUrl,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              Semantics(
                label: l10n.aiProviderEnabled,
                child: Switch.adaptive(
                  value: _config.enabled,
                  activeColor: AppColors.success,
                  onChanged: (v) =>
                      widget.onChanged(_config.copyWith(enabled: v)),
                ),
              ),
            ],
          ),
          if (modelBadges.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 6, runSpacing: 6, children: modelBadges),
          ],
          if (_health != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: (_health!.ok ? AppColors.success : AppColors.danger)
                    .withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(
                    _health!.ok
                        ? Icons.check_circle_rounded
                        : Icons.error_outline_rounded,
                    size: 15,
                    color: _health!.ok ? AppColors.success : AppColors.danger,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _healthText(l10n),
                      style: TextStyle(
                        color:
                            _health!.ok ? AppColors.success : AppColors.danger,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 8),
          const Divider(height: 1, color: AppColors.borderSubtle),
          const SizedBox(height: 4),
          // Dùng Wrap + nút xoá dạng icon 44×44 để KHÔNG BAO GIỜ tràn ngang
          // trên màn hình nhỏ 320–360dp hoặc bản dịch dài.
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 4,
                  runSpacing: 2,
                  children: [
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        foregroundColor: AppColors.textSecondary,
                      ),
                      onPressed: _testing ? null : _testConnection,
                      icon: _testing
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.wifi_tethering_rounded, size: 17),
                      label: Text(
                        l10n.aiProviderTestConnection,
                        style: const TextStyle(fontSize: 12.5),
                      ),
                    ),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        foregroundColor: AppColors.accentRead,
                      ),
                      onPressed: widget.onEdit,
                      icon: const Icon(Icons.tune_rounded, size: 17),
                      label: Text(
                        l10n.aiProviderEdit,
                        style: const TextStyle(fontSize: 12.5),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: l10n.aiProviderDelete,
                constraints: const BoxConstraints(
                  minWidth: AppSpacing.minTouchTarget,
                  minHeight: AppSpacing.minTouchTarget,
                ),
                onPressed: widget.onDeleted,
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 19,
                  color: AppColors.danger.withValues(alpha: 0.85),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _healthText(AppLocalizations l10n) {
    final h = _health!;
    if (h.ok) {
      return '${l10n.aiProviderConnectionOk} · '
          '${h.latency.inMilliseconds} ms · '
          '${h.modelCount ?? 0} ${l10n.aiProviderModelsLabel}';
    }
    final err = h.error;
    return '${l10n.aiProviderConnectionFail}'
        '${err != null ? ' (${err.code.name})' : ''}';
  }

  Future<void> _testConnection() async {
    setState(() => _testing = true);
    final client = OpenAiCompatClient(
      baseUrl: _config.baseUrl,
      apiKey: _config.apiKey,
    );
    final health = await client.healthCheck();
    if (!mounted) return;
    setState(() {
      _testing = false;
      _health = health;
    });
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Form thêm/sửa provider (Apple Bottom Sheet + Preset Pills 1 chạm)
// ═══════════════════════════════════════════════════════════════════════════

class _ProviderFormDialog extends StatefulWidget {
  final AiProviderConfig? existing;
  const _ProviderFormDialog({this.existing});

  @override
  State<_ProviderFormDialog> createState() => _ProviderFormDialogState();
}

class _ProviderFormDialogState extends State<_ProviderFormDialog> {
  late final TextEditingController _label;
  late final TextEditingController _baseUrl;
  late final TextEditingController _apiKey;
  bool _obscureKey = true;

  List<String> _models = const [];
  bool _loadingModels = false;
  String? _loadModelsError;

  String? _chatModel;
  String? _translationModel;
  String? _sttModel;
  String? _ttsModel;

  AiProviderHealth? _health;
  bool _testing = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _label = TextEditingController(text: e?.label ?? _kPresets.first.name);
    _baseUrl =
        TextEditingController(text: e?.baseUrl ?? _kPresets.first.baseUrl);
    _apiKey = TextEditingController(text: e?.apiKey ?? '');
    _chatModel = e?.chatModel;
    _translationModel = e?.translationModel;
    _sttModel = e?.sttModel;
    _ttsModel = e?.ttsModel;
  }

  @override
  void dispose() {
    _label.dispose();
    _baseUrl.dispose();
    _apiKey.dispose();
    super.dispose();
  }

  OpenAiCompatClient _clientFromFields() => OpenAiCompatClient(
        baseUrl: _baseUrl.text,
        apiKey: _apiKey.text.isEmpty ? null : _apiKey.text,
      );

  void _applyPreset(_Preset p) {
    setState(() {
      final currentLabel = _label.text.trim();
      final matchesAnyPreset =
          currentLabel.isEmpty || _kPresets.any((x) => x.name == currentLabel);
      if (matchesAnyPreset) {
        _label.text = p.name;
      }
      _baseUrl.text = p.baseUrl;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final activePresetUrl = _detectPreset();
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: DraggableScrollableSheet(
          initialChildSize: 0.88,
          minChildSize: 0.55,
          maxChildSize: 0.96,
          expand: false,
          builder: (context, scrollController) {
            return Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 12, 8),
                  child: Row(
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: Text(l10n.aiProviderCancel),
                      ),
                      Expanded(
                        child: Text(
                          widget.existing == null
                              ? l10n.aiProviderAdd
                              : l10n.aiProviderEdit,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      FilledButton(
                        onPressed: _save,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.accentPrimary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: AppRadius.controlBorder,
                          ),
                        ),
                        child: Text(l10n.aiProviderSave),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: AppColors.borderSubtle),
                Expanded(
                  child: ListView(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
                    children: [
                      // ── Preset chọn nhanh 1 chạm ─────────────────────────
                      Text(
                        l10n.aiProviderPreset,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final p in _kPresets)
                            ChoiceChip(
                              avatar: Icon(
                                p.icon,
                                size: 15,
                                color: activePresetUrl == p.baseUrl
                                    ? AppColors.accentPrimary
                                    : AppColors.textMuted,
                              ),
                              label: Text(p.name),
                              selected: activePresetUrl == p.baseUrl,
                              onSelected: (_) => _applyPreset(p),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // ── Nhóm 1: Thông tin máy chủ & API Key ──────────────
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceElevated,
                          borderRadius: AppRadius.cardBorder,
                          border: Border.all(color: AppColors.borderSubtle),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TextField(
                              controller: _label,
                              decoration: InputDecoration(
                                labelText: l10n.aiProviderLabel,
                                prefixIcon: const Icon(
                                  Icons.badge_outlined,
                                  size: 19,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: AppRadius.controlBorder,
                                ),
                                isDense: true,
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _baseUrl,
                              keyboardType: TextInputType.url,
                              onChanged: (_) => setState(() {}),
                              decoration: InputDecoration(
                                labelText: l10n.aiProviderBaseUrl,
                                prefixIcon: const Icon(
                                  Icons.link_rounded,
                                  size: 19,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: AppRadius.controlBorder,
                                ),
                                isDense: true,
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _apiKey,
                              obscureText: _obscureKey,
                              onChanged: (_) => setState(() {}),
                              decoration: InputDecoration(
                                labelText: l10n.aiProviderApiKey,
                                hintText: l10n.aiProviderApiKeyHint,
                                prefixIcon: const Icon(
                                  Icons.key_rounded,
                                  size: 19,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: AppRadius.controlBorder,
                                ),
                                isDense: true,
                                suffixIcon: IconButton(
                                  constraints: const BoxConstraints(
                                    minWidth: AppSpacing.minTouchTarget,
                                    minHeight: AppSpacing.minTouchTarget,
                                  ),
                                  icon: Icon(
                                    _obscureKey
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                  onPressed: () => setState(
                                    () => _obscureKey = !_obscureKey,
                                  ),
                                ),
                              ),
                            ),
                            if (_isBuiltinOpenRouterWithoutKey) ...[
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color:
                                      AppColors.warning.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: AppColors.warning
                                        .withValues(alpha: 0.35),
                                  ),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(
                                      Icons.info_outline_rounded,
                                      size: 16,
                                      color: AppColors.warning,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        context.uiText(
                                          'Chưa có API key cho OpenRouter. Dán key (sk-or-v1-…) vào ô trên, hoặc build lại bằng CI có secret OPENROUTER_API_KEY.',
                                        ),
                                        style: const TextStyle(
                                          color: AppColors.warning,
                                          fontSize: 11.5,
                                          height: 1.35,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: _testing ? null : _testConnection,
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(0, 40),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: AppRadius.controlBorder,
                                    ),
                                  ),
                                  icon: _testing
                                      ? const SizedBox(
                                          width: 14,
                                          height: 14,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.wifi_tethering_rounded,
                                          size: 17,
                                        ),
                                  label: Text(l10n.aiProviderTestConnection),
                                ),
                                OutlinedButton.icon(
                                  onPressed:
                                      _loadingModels ? null : _loadModels,
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(0, 40),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: AppRadius.controlBorder,
                                    ),
                                  ),
                                  icon: _loadingModels
                                      ? const SizedBox(
                                          width: 14,
                                          height: 14,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.download_outlined,
                                          size: 17,
                                        ),
                                  label: Text(l10n.aiProviderLoadModels),
                                ),
                              ],
                            ),
                            if (_health != null) ...[
                              const SizedBox(height: 8),
                              Text(
                                _healthText(l10n),
                                style: TextStyle(
                                  color: _health!.ok
                                      ? AppColors.success
                                      : AppColors.danger,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                            if (_loadModelsError != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                _loadModelsError!,
                                style: const TextStyle(
                                  color: AppColors.danger,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),

                      const SizedBox(height: 18),

                      // ── Nhóm 2: Gán Model cho từng năng lực ──────────────
                      Text(
                        context.uiText('Model theo năng lực'),
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _models.isEmpty
                            ? l10n.aiProviderNoModels
                            : '${_models.length} ${l10n.aiProviderModelsLabel}',
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 11.5,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.fromLTRB(14, 14, 14, 2),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceElevated,
                          borderRadius: AppRadius.cardBorder,
                          border: Border.all(color: AppColors.borderSubtle),
                        ),
                        child: Column(
                          children: [
                            _ModelPickerField(
                              label: l10n.aiProviderChatModel,
                              models: _models,
                              value: _chatModel,
                              noneLabel: l10n.aiProviderNone,
                              onChanged: (v) => setState(() => _chatModel = v),
                            ),
                            _ModelPickerField(
                              label: context
                                  .uiText('Model dịch (dùng cho Dịch thuật)'),
                              models: _models,
                              value: _translationModel,
                              noneLabel: context.uiText(
                                'Dùng chung chat model (chưa chọn riêng)',
                              ),
                              onChanged: (v) =>
                                  setState(() => _translationModel = v),
                            ),
                            _ModelPickerField(
                              label: l10n.aiProviderSttModel,
                              models: _models,
                              value: _sttModel,
                              noneLabel: l10n.aiProviderNone,
                              onChanged: (v) => setState(() => _sttModel = v),
                            ),
                            _ModelPickerField(
                              label: l10n.aiProviderTtsModel,
                              models: _models,
                              value: _ttsModel,
                              noneLabel: l10n.aiProviderNone,
                              onChanged: (v) => setState(() => _ttsModel = v),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  bool get _isBuiltinOpenRouterWithoutKey =>
      widget.existing?.id == kBuiltinOpenRouterId &&
      _apiKey.text.trim().isEmpty;

  String _detectPreset() {
    final normalized = OpenAiCompatClient.normalizeBaseUrl(_baseUrl.text);
    for (final p in _kPresets) {
      if (OpenAiCompatClient.normalizeBaseUrl(p.baseUrl) == normalized) {
        return p.baseUrl;
      }
    }
    return '';
  }

  String _healthText(AppLocalizations l10n) {
    final h = _health!;
    if (h.ok) {
      return '${l10n.aiProviderConnectionOk} · '
          '${h.latency.inMilliseconds} ms · '
          '${h.modelCount ?? 0} ${l10n.aiProviderModelsLabel}';
    }
    final err = h.error;
    return '${l10n.aiProviderConnectionFail}'
        '${err != null ? ' (${err.code.name})' : ''}';
  }

  Future<void> _testConnection() async {
    setState(() => _testing = true);
    final health = await _clientFromFields().healthCheck();
    if (!mounted) return;
    setState(() {
      _testing = false;
      _health = health;
    });
  }

  Future<void> _loadModels() async {
    setState(() {
      _loadingModels = true;
      _loadModelsError = null;
    });
    try {
      final models = await _clientFromFields().listModels();
      if (!mounted) return;
      setState(() {
        _models = models;
        _loadingModels = false;
      });
    } on AiApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingModels = false;
        _loadModelsError = '${e.code.name}: ${e.message}';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingModels = false;
        _loadModelsError = '$e';
      });
    }
  }

  void _save() {
    final label = _label.text.trim();
    final baseUrl = OpenAiCompatClient.normalizeBaseUrl(_baseUrl.text);
    if (label.isEmpty || baseUrl.isEmpty) {
      return;
    }
    final existing = widget.existing;
    final config = AiProviderConfig(
      id: existing?.id ?? 'provider-${DateTime.now().microsecondsSinceEpoch}',
      label: label,
      baseUrl: baseUrl,
      apiKey: _apiKey.text.isEmpty ? null : _apiKey.text,
      chatModel: _chatModel,
      translationModel: _translationModel,
      sttModel: _sttModel,
      ttsModel: _ttsModel,
      enabled: existing?.enabled ?? true,
    );
    AiProviderStore.instance.upsert(config);
    Navigator.pop(context, true);
  }
}

/// MODEL-PICKER-001 (owner 2026-10-26): thay Dropdown bằng **ô chọn có tìm kiếm**.
class _ModelPickerField extends StatelessWidget {
  final String label;
  final List<String> models;
  final String? value;
  final String noneLabel;
  final ValueChanged<String?> onChanged;

  const _ModelPickerField({
    required this.label,
    required this.models,
    required this.value,
    required this.noneLabel,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: _PickerField(
        label: label,
        value: value,
        placeholder: noneLabel,
        onTap: () async {
          final picked = await _SearchPickerDialog.show(
            context,
            title: label,
            hint: context.uiText('Tìm'),
            noneLabel: noneLabel,
            selectedId: value,
            options: [
              for (final m in models) _PickerOption(id: m, label: m),
            ],
            searchPlaceholder: context.uiText('Gõ để tìm nhanh…'),
            emptyLabel: context.uiText('Không tìm thấy'),
          );
          if (picked == null) return;
          onChanged(picked.id);
        },
      ),
    );
  }
}

/// Ô chọn provider ưu tiên cho 1 năng lực — cũng CÓ TÌM KIẾM.
class _ProviderPickerField extends StatelessWidget {
  final List<AiProviderConfig> candidates;
  final String? value;
  final String noneLabel;
  final String label;
  final ValueChanged<String?> onChanged;

  const _ProviderPickerField({
    required this.candidates,
    required this.value,
    required this.noneLabel,
    required this.label,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final current = candidates.where((p) => p.id == value).toList();
    return _PickerField(
      label: label,
      value: current.isEmpty ? null : current.first.label,
      placeholder: noneLabel,
      onTap: () async {
        final picked = await _SearchPickerDialog.show(
          context,
          title: label,
          hint: context.uiText('Tìm'),
          noneLabel: noneLabel,
          selectedId: value,
          options: [
            for (final p in candidates)
              _PickerOption(id: p.id, label: p.label, subtitle: p.baseUrl),
          ],
          searchPlaceholder: context.uiText('Gõ để tìm nhanh…'),
          emptyLabel: context.uiText('Không tìm thấy'),
        );
        if (picked == null) return;
        onChanged(picked.id);
      },
    );
  }
}

class _PickerField extends StatelessWidget {
  final String label;
  final String? value;
  final String placeholder;
  final VoidCallback onTap;

  const _PickerField({
    required this.label,
    required this.value,
    required this.placeholder,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasValue = value != null && value!.isNotEmpty;
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.controlBorder,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: OutlineInputBorder(borderRadius: AppRadius.controlBorder),
          suffixIcon: const Icon(Icons.search_rounded, size: 19),
          isDense: true,
        ),
        child: Text(
          hasValue ? value! : placeholder,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: hasValue ? AppColors.textPrimary : AppColors.textMuted,
            fontSize: 13,
            fontWeight: hasValue ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ),
    );
  }
}

class _PickerOption {
  final String id;
  final String label;
  final String? subtitle;
  const _PickerOption({required this.id, required this.label, this.subtitle});
}

class _PickerResult {
  final String? id;
  const _PickerResult(this.id);
}

/// Sheet chọn có tìm kiếm — dùng chung cho model & provider.
class _SearchPickerDialog extends StatefulWidget {
  final String title;
  final String hint;
  final String searchPlaceholder;
  final String emptyLabel;
  final String noneLabel;
  final List<_PickerOption> options;
  final String? selectedId;

  const _SearchPickerDialog({
    required this.title,
    required this.hint,
    required this.searchPlaceholder,
    required this.emptyLabel,
    required this.noneLabel,
    required this.options,
    required this.selectedId,
  });

  static Future<_PickerResult?> show(
    BuildContext context, {
    required String title,
    required String hint,
    required String searchPlaceholder,
    required String emptyLabel,
    required String noneLabel,
    required List<_PickerOption> options,
    String? selectedId,
  }) {
    return showAppGlassModalSheet<_PickerResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surfaceModal,
      shape: RoundedRectangleBorder(borderRadius: AppRadius.sheetTopBorder),
      builder: (_) => _SearchPickerDialog(
        title: title,
        hint: hint,
        searchPlaceholder: searchPlaceholder,
        emptyLabel: emptyLabel,
        noneLabel: noneLabel,
        options: options,
        selectedId: selectedId,
      ),
    );
  }

  @override
  State<_SearchPickerDialog> createState() => _SearchPickerDialogState();
}

class _SearchPickerDialogState extends State<_SearchPickerDialog> {
  late final TextEditingController _query;
  List<_PickerOption> _filtered = const [];

  @override
  void initState() {
    super.initState();
    _query = TextEditingController();
    _filtered = widget.options;
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _filter(String raw) {
    final q = raw.trim().toLowerCase();
    setState(() {
      if (q.isEmpty) {
        _filtered = widget.options;
        return;
      }
      _filtered = widget.options
          .where((o) =>
              o.label.toLowerCase().contains(q) ||
              (o.subtitle?.toLowerCase().contains(q) ?? false))
          .toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.72,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 10),
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 12, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () =>
                          Navigator.pop(context, const _PickerResult(null)),
                      child: Text(widget.noneLabel),
                    ),
                    IconButton(
                      tooltip: AppLocalizations.of(context).aiProviderCancel,
                      constraints: const BoxConstraints(
                        minWidth: AppSpacing.minTouchTarget,
                        minHeight: AppSpacing.minTouchTarget,
                      ),
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: TextField(
                  controller: _query,
                  autofocus: true,
                  onChanged: _filter,
                  decoration: InputDecoration(
                    labelText: widget.hint,
                    hintText: widget.searchPlaceholder,
                    prefixIcon: const Icon(Icons.search_rounded),
                    border: const OutlineInputBorder(),
                    isDense: true,
                    suffixIcon: _query.text.isEmpty
                        ? null
                        : IconButton(
                            constraints: const BoxConstraints(
                              minWidth: AppSpacing.minTouchTarget,
                              minHeight: AppSpacing.minTouchTarget,
                            ),
                            icon: const Icon(Icons.clear_rounded),
                            onPressed: () {
                              _query.clear();
                              _filter('');
                            },
                          ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 6),
                child: Text(
                  '${_filtered.length} / ${widget.options.length}',
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 11.5,
                  ),
                ),
              ),
              const Divider(height: 1, color: AppColors.borderSubtle),
              if (_query.text.trim().isNotEmpty &&
                  !_filtered.any((o) => o.id == _query.text.trim()))
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Card(
                    color: AppColors.surfaceElevated,
                    margin: EdgeInsets.zero,
                    child: ListTile(
                      dense: true,
                      leading: const Icon(
                        Icons.keyboard_outlined,
                        color: AppColors.accentPrimary,
                      ),
                      title: Text(
                        '${context.uiText("Dùng tên đã gõ")}: '
                        '${_query.text.trim()}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () => Navigator.pop(
                        context,
                        _PickerResult(_query.text.trim()),
                      ),
                    ),
                  ),
                ),
              Expanded(
                child: _filtered.isEmpty
                    ? Center(
                        child: Text(
                          widget.emptyLabel,
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 13,
                          ),
                        ),
                      )
                    : ListView.builder(
                        itemCount: _filtered.length,
                        itemBuilder: (context, i) {
                          final o = _filtered[i];
                          final selected = o.id == widget.selectedId;
                          return ListTile(
                            dense: true,
                            selected: selected,
                            leading: Icon(
                              selected
                                  ? Icons.check_circle_rounded
                                  : Icons.radio_button_unchecked_rounded,
                              color: selected
                                  ? AppColors.accentPrimary
                                  : AppColors.textMuted,
                              size: 20,
                            ),
                            title: Text(
                              o.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                            subtitle: o.subtitle == null
                                ? null
                                : Text(
                                    o.subtitle!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppColors.textMuted,
                                      fontSize: 11.5,
                                    ),
                                  ),
                            onTap: () =>
                                Navigator.pop(context, _PickerResult(o.id)),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Helpers nhãn dùng chung (routing + báo cáo "AI đang chạy")
// ═══════════════════════════════════════════════════════════════════════════

IconData _capabilityIconOf(AiRouteCapability cap) {
  switch (cap) {
    case AiRouteCapability.chat:
      return Icons.chat_bubble_outline_rounded;
    case AiRouteCapability.sttFile:
      return Icons.graphic_eq_rounded;
    case AiRouteCapability.translation:
      return Icons.translate_rounded;
    case AiRouteCapability.tts:
      return Icons.record_voice_over_outlined;
  }
}

String _capabilityLabelOf(AppLocalizations l10n, AiRouteCapability cap) {
  switch (cap) {
    case AiRouteCapability.chat:
      return l10n.aiRoutingChat;
    case AiRouteCapability.sttFile:
      return l10n.aiRoutingStt;
    case AiRouteCapability.translation:
      return l10n.aiRoutingTranslation;
    case AiRouteCapability.tts:
      return l10n.aiRoutingTts;
  }
}

String _routeModeLabelOf(
    BuildContext context, AppLocalizations l10n, AiRouteMode m) {
  switch (m) {
    case AiRouteMode.auto:
      return context.uiText('Tự động (theo mạng)');
    case AiRouteMode.offlineFirst:
      return l10n.aiRouteOfflineFirst;
    case AiRouteMode.onlineFirst:
      return l10n.aiRouteOnlineFirst;
    case AiRouteMode.offlineOnly:
      return l10n.aiRouteOfflineOnly;
  }
}

String _localEngineLabelOf(BuildContext context, AiLocalEngineHint hint) {
  switch (hint) {
    case AiLocalEngineHint.gemmaOrFallback:
      return context.uiText('Gemma trên máy (chưa có model thì trả lời mẫu)');
    case AiLocalEngineHint.translationChain:
      return context.uiText('Chuỗi engine dịch trên máy (HY-MT / ML Kit…)');
    case AiLocalEngineHint.whisperOrSherpa:
      return context.uiText('Whisper / sherpa (Parakeet) trên máy');
    case AiLocalEngineHint.deviceTts:
      return context.uiText('TTS trên máy (Piper / Edge / Zalo / FPT…)');
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// API-SYNC-001 — đồng bộ cấu hình lên Firebase (Progressive Disclosure)
// ═══════════════════════════════════════════════════════════════════════════

class _CloudSyncSection extends StatelessWidget {
  final bool expanded;
  final VoidCallback onToggleExpanded;

  const _CloudSyncSection({
    required this.expanded,
    required this.onToggleExpanded,
  });

  String _statusText(BuildContext context, AiSettingsSyncStatus st) {
    switch (st.state) {
      case AiSettingsSyncState.idle:
        return context.uiText('Chưa đồng bộ');
      case AiSettingsSyncState.syncing:
        return context.uiText('Đang đồng bộ…');
      case AiSettingsSyncState.ok:
        final at = st.lastSyncedAt;
        if (at == null) return context.uiText('Đã đồng bộ');
        final d = at.toLocal();
        final hh = d.hour.toString().padLeft(2, '0');
        final mm = d.minute.toString().padLeft(2, '0');
        return '${context.uiText("Đã đồng bộ")} ${d.day}/${d.month} $hh:$mm';
      case AiSettingsSyncState.error:
        final detail = st.message;
        return detail == null
            ? context.uiText('Đồng bộ lỗi')
            : '${context.uiText("Đồng bộ lỗi")}: $detail';
      case AiSettingsSyncState.signedOut:
        return context.uiText('Chưa đăng nhập — chỉ lưu trên máy');
    }
  }

  @override
  Widget build(BuildContext context) {
    final sync = AiSettingsCloudSync.instance;
    return ListenableBuilder(
      listenable: sync,
      builder: (context, _) {
        final st = sync.status;
        final busy = st.state == AiSettingsSyncState.syncing;
        final color = switch (st.state) {
          AiSettingsSyncState.ok => AppColors.success,
          AiSettingsSyncState.error => AppColors.danger,
          _ => AppColors.textMuted,
        };
        return AppleBentoCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                borderRadius: AppRadius.controlBorder,
                onTap: onToggleExpanded,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: AppColors.accentRead.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.cloud_sync_outlined,
                          color: AppColors.accentRead,
                          size: 19,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.uiText('Đồng bộ cấu hình lên Firebase'),
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _statusText(context, st),
                              style: TextStyle(
                                color: color,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        expanded
                            ? Icons.keyboard_arrow_up_rounded
                            : Icons.keyboard_arrow_down_rounded,
                        color: AppColors.textMuted,
                      ),
                    ],
                  ),
                ),
              ),
              if (expanded) ...[
                const SizedBox(height: 10),
                const Divider(height: 1, color: AppColors.borderSubtle),
                const SizedBox(height: 10),
                Text(
                  context.uiText(
                    'Đăng nhập là có sẵn cấu hình (provider, key, chế độ định tuyến) ở máy khác — không phải nhập lại. Chỉ lưu trong tài khoản của bạn.',
                  ),
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  context.uiText(
                    'Phạm vi đồng bộ: chỉ qua tài khoản đã đăng nhập (Firebase). '
                    'Thứ tự ưu tiên kéo-thả được lưu cùng cấu hình. Chưa đăng '
                    'nhập ⇒ chỉ lưu trên máy; app KHÔNG có đồng bộ xuyên thiết '
                    'bị tự động.',
                  ),
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 11.5,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    OutlinedButton.icon(
                      onPressed: busy
                          ? null
                          : () => sync.syncNow(store: AiProviderStore.instance),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 40),
                        shape: RoundedRectangleBorder(
                          borderRadius: AppRadius.controlBorder,
                        ),
                      ),
                      icon: const Icon(Icons.cloud_upload_outlined, size: 17),
                      label: Text(context.uiText('Đẩy lên Firebase')),
                    ),
                    OutlinedButton.icon(
                      onPressed: busy
                          ? null
                          : () => sync.pullNow(store: AiProviderStore.instance),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 40),
                        shape: RoundedRectangleBorder(
                          borderRadius: AppRadius.controlBorder,
                        ),
                      ),
                      icon: const Icon(Icons.cloud_download_outlined, size: 17),
                      label: Text(context.uiText('Tải từ Firebase')),
                    ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// API-DIAG-001 — Hero Bento "AI đang chạy hiện tại" + Chạy thử 1 chạm
// ═══════════════════════════════════════════════════════════════════════════

class _RuntimeReportSection extends StatefulWidget {
  final AiProviderStore store;
  const _RuntimeReportSection({required this.store});

  @override
  State<_RuntimeReportSection> createState() => _RuntimeReportSectionState();
}

class _RuntimeReportSectionState extends State<_RuntimeReportSection> {
  final Map<AiRouteCapability, AiProbeResult> _results = {};
  bool _running = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final reports = buildAiRoutingReport(
      store: widget.store,
      network: AiConnectivityRouter.instance.kind,
    );
    return AppleBentoCard(
      accentTint: AppColors.accentPrimary,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.accentPrimary.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.monitor_heart_outlined,
                  color: AppColors.accentPrimary,
                  size: 19,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.uiText('AI đang chạy hiện tại'),
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      context.uiText(
                        'Báo cáo theo cấu hình thật đang chạy: năng lực nào đi API (provider + model nào), năng lực nào chạy trên máy. Bấm "Chạy thử" để gửi một request thật, rất nhỏ, tới đúng provider/model đó.',
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 11.5,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: AppColors.borderSubtle),
          const SizedBox(height: 6),
          ...reports.map((r) => _row(context, l10n, r)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              FilledButton.tonalIcon(
                onPressed: _running ? null : () => _probe(reports),
                style: FilledButton.styleFrom(
                  backgroundColor:
                      AppColors.accentPrimary.withValues(alpha: 0.18),
                  foregroundColor: AppColors.textPrimary,
                  minimumSize: const Size(0, 40),
                  shape: RoundedRectangleBorder(
                    borderRadius: AppRadius.controlBorder,
                  ),
                ),
                icon: _running
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.play_circle_outline_rounded, size: 18),
                label: Text(
                  context.uiText('Chạy thử tất cả'),
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
              if (_results.isNotEmpty)
                TextButton.icon(
                  onPressed: () => setState(_results.clear),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    foregroundColor: AppColors.textMuted,
                  ),
                  icon: const Icon(Icons.refresh_rounded, size: 17),
                  label: Text(
                    context.uiText('Xoá kết quả thử'),
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _row(
      BuildContext context, AppLocalizations l10n, AiCapabilityReport r) {
    final probe = _results[r.capability];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                _capabilityIconOf(r.capability),
                size: 15,
                color: r.usesApi ? AppColors.success : AppColors.textMuted,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  _capabilityLabelOf(l10n, r.capability),
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  _routeModeLabelOf(context, l10n, r.effectiveMode),
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Padding(
            padding: const EdgeInsets.only(left: 22),
            child: Text(
              r.usesApi
                  ? 'API · ${r.provider!.label} · ${r.model}'
                  : '${context.uiText("Trên máy")} · '
                      '${_localEngineLabelOf(context, r.localEngine)}',
              style: TextStyle(
                color: r.usesApi ? AppColors.success : AppColors.textSecondary,
                fontSize: 12,
                fontWeight: r.usesApi ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ),
          if (r.translationFallsBackToChatModel)
            Padding(
              padding: const EdgeInsets.only(left: 22, top: 2),
              child: Text(
                context.uiText(
                  'Chưa chọn model dịch riêng ⇒ đang dùng chat model ở trên.',
                ),
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 11,
                ),
              ),
            ),
          if (r.warning != AiRouteWarning.none)
            Padding(
              padding: const EdgeInsets.only(left: 22, top: 2),
              child: Text(
                r.warning == AiRouteWarning.noProviderForCapability
                    ? context.uiText(
                        'Chưa có nhà cung cấp nào phục vụ năng lực này ⇒ sẽ chạy trên máy.',
                      )
                    : context.uiText(
                        'Provider chưa chọn model cho năng lực này ⇒ sẽ chạy trên máy.',
                      ),
                style: const TextStyle(
                  color: AppColors.warning,
                  fontSize: 11,
                ),
              ),
            ),
          if (probe != null)
            Padding(
              padding: const EdgeInsets.only(left: 22, top: 3),
              child: Text(
                _probeText(context, probe),
                style: TextStyle(
                  color: switch (probe.status) {
                    AiProbeStatus.ok => AppColors.success,
                    AiProbeStatus.failed => AppColors.danger,
                    AiProbeStatus.skipped => AppColors.textMuted,
                  },
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }

  String _probeText(BuildContext context, AiProbeResult r) {
    switch (r.status) {
      case AiProbeStatus.skipped:
        return r.skipReason == AiProbeSkipReason.noModel
            ? context.uiText('Chưa thử: provider chưa chọn model.')
            : context.uiText('Chưa thử: không có provider ⇒ chạy trên máy.');
      case AiProbeStatus.failed:
        final code = r.errorCode == null ? '' : ' · ${r.errorCode!.name}';
        final detail = r.errorDetail == null ? '' : ' · ${r.errorDetail}';
        if (r.capability == AiRouteCapability.sttFile &&
            r.modelPresentInModelList == false) {
          return context.uiText(
                'LỖI: model chưa có trong danh sách của provider ⇒ bóc băng sẽ lỗi.',
              ) +
              code;
        }
        return '${context.uiText("LỖI")}$code$detail';
      case AiProbeStatus.ok:
        final ms = r.latency.inMilliseconds;
        switch (r.capability) {
          case AiRouteCapability.translation:
            return 'OK · $ms ms · ${context.uiText("trả về")}: ${r.sample}'
                '${r.provider?.translationModel == null ? " · ${context.uiText("đang mượn chat model")}" : ""}';
          case AiRouteCapability.chat:
            return 'OK · $ms ms · ${context.uiText("trả về")}: ${r.sample}';
          case AiRouteCapability.tts:
            return 'OK · $ms ms · ${r.audioBytes ?? 0} byte audio';
          case AiRouteCapability.sttFile:
            return 'OK · $ms ms · ${r.modelCount ?? 0} model · '
                '${context.uiText("model có trong danh sách; chưa bóc băng file thật")}';
        }
    }
  }

  Future<void> _probe(List<AiCapabilityReport> reports) async {
    setState(() => _running = true);
    await probeAiCapabilities(
      targets: [
        for (final r in reports)
          AiCapabilityProbeTarget(r.capability, r.provider),
      ],
      onResult: (result) {
        if (!mounted) return;
        setState(() => _results[result.capability] = result);
      },
    );
    if (!mounted) return;
    setState(() => _running = false);
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Routing — khi nào dùng API, ưu tiên provider nào (Grouped Bento Cards)
// ═══════════════════════════════════════════════════════════════════════════

class _RoutingSection extends StatelessWidget {
  final AiProviderStore store;
  const _RoutingSection({required this.store});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          icon: Icons.alt_route_rounded,
          accent: AppColors.accentWrite,
          title: l10n.aiRoutingTitle,
        ),
        const SizedBox(height: 10),
        AppleBentoCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Column(
            children: [
              for (int i = 0; i < AiRouteCapability.values.length; i++) ...[
                if (i > 0)
                  const Divider(height: 1, color: AppColors.borderSubtle),
                _RoutingTile(
                  capability: AiRouteCapability.values[i],
                  store: store,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _RoutingTile extends StatelessWidget {
  final AiRouteCapability capability;
  final AiProviderStore store;

  const _RoutingTile({required this.capability, required this.store});

  String _capabilityLabel(AppLocalizations l10n) =>
      _capabilityLabelOf(l10n, capability);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final mode = store.routing.modeOf(capability);
    final candidates =
        store.enabledProviders.where((p) => p.supports(capability)).toList();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                _capabilityIconOf(capability),
                size: 16,
                color: AppColors.accentWrite,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _capabilityLabel(l10n),
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final m in AiRouteMode.values)
                ChoiceChip(
                  label: Text(
                    _modeLabel(context, l10n, m),
                    style: const TextStyle(fontSize: 11.5),
                  ),
                  visualDensity: VisualDensity.compact,
                  selected: mode == m,
                  onSelected: (_) => _setMode(m),
                ),
            ],
          ),
          if (mode == AiRouteMode.auto)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                _autoModeHint(context),
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 11.5,
                ),
              ),
            ),
          if (mode != AiRouteMode.offlineOnly && candidates.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  Expanded(
                    child: _ProviderPickerField(
                      label: l10n.aiRoutingProvider,
                      candidates: candidates,
                      value: _preferredValue(candidates),
                      noneLabel: l10n.aiProviderNone,
                      onChanged: _setPreferred,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  String? _preferredValue(List<AiProviderConfig> candidates) {
    final preferred = store.routing.preferredProviderOf(capability);
    if (preferred == null) return null;
    return candidates.any((p) => p.id == preferred) ? preferred : null;
  }

  String _modeLabel(BuildContext context, AppLocalizations l10n, AiRouteMode m) {
    switch (m) {
      case AiRouteMode.auto:
        return context.uiText('Tự động (theo mạng)');
      case AiRouteMode.offlineFirst:
        return l10n.aiRouteOfflineFirst;
      case AiRouteMode.onlineFirst:
        return l10n.aiRouteOnlineFirst;
      case AiRouteMode.offlineOnly:
        return l10n.aiRouteOfflineOnly;
    }
  }

  String _autoModeHint(BuildContext context) {
    final kind = AiConnectivityRouter.instance.kind;
    return switch (kind) {
      AiNetworkKind.wifi => context.uiText(
          'Đang dùng Wifi ⇒ ưu tiên trả lời từ mạng, hỏng mới chạy trên máy.',
        ),
      AiNetworkKind.mobile => context.uiText(
          'Đang dùng mạng di động ⇒ ưu tiên chạy trên máy, không được mới qua mạng.',
        ),
      AiNetworkKind.none => context.uiText('Không có mạng ⇒ chỉ chạy trên máy.'),
    };
  }

  void _setMode(AiRouteMode m) {
    final modes =
        Map<AiRouteCapability, AiRouteMode>.from(store.routing.modes);
    modes[capability] = m;
    store.updateRouting(store.routing.copyWith(modes: modes));
  }

  void _setPreferred(String? id) {
    final preferred = Map<AiRouteCapability, String>.from(
        store.routing.preferredProviderIds);
    if (id == null) {
      preferred.remove(capability);
    } else {
      preferred[capability] = id;
    }
    store.updateRouting(
        store.routing.copyWith(preferredProviderIds: preferred));
  }
}
