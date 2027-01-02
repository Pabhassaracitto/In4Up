import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:in4up/l10n/app_localizations.dart';

import '../engines/tts_engine.dart';
import '../tts_service.dart';
import '../tts_settings.dart';
import '../voice_metadata_display.dart';
import 'voice_picker_sheet.dart';

/// Uses the same persisted choice in the common settings and reader sheets.
///
/// ADR-0062 — Apple HIG Spoken Content row:
/// - Clean icon + reader title + single-glance Inherit/Override badge.
/// - Replaces legacy `SimpleDialog` with a polished Apple HIG modal bottom
///   sheet (`showReaderEngineOverrideSheet`) and a 44×44pt voice-picker button
///   when the overridden engine exposes selectable voices.
class ReaderVoiceTile extends StatelessWidget {
  const ReaderVoiceTile(this.reader, {super.key});
  final TtsReader reader;

  static IconData _iconForReader(TtsReader reader) {
    switch (reader) {
      case TtsReader.read:
        return Icons.menu_book_rounded;
      case TtsReader.tipitaka:
        return Icons.auto_stories_rounded;
      case TtsReader.web:
        return Icons.language_rounded;
      case TtsReader.pdf:
        return Icons.picture_as_pdf_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final service = TtsService();
    final l = AppLocalizations.of(context);
    final title = switch (reader) {
      TtsReader.read => l.read,
      TtsReader.tipitaka => 'Tipiṭaka',
      TtsReader.web => l.webReader,
      TtsReader.pdf => l.pdfReader,
    };

    return ListenableBuilder(
      listenable: service,
      builder: (context, _) {
        final pref = service.preferenceFor(reader);
        final engines = service.engineOrder;
        final info = engines.where((e) => e.id == pref?.engine).firstOrNull;
        final last =
            service.lastReader == reader ? service.lastUsedEngine : '';
        final canPickVoice = const {
          'piper_tts',
          'vieneu_tts',
          'offline_tts',
          'edge_tts',
        }.contains(pref?.engine);
        final hasOverride = info != null;

        final statusLines = <String>[
          if (!hasOverride)
            l.ttsInherit
          else
            '${l.ttsOverride}: ${context.uiText(info.name)}',
          // THƯ-45: tên hiển thị thay cho ID lưu trữ (`minh_quan_pro`).
          if (canPickVoice)
            '${l.ttsVoice}: '
                '${pref?.voice == null || pref!.voice!.trim().isEmpty ? l.ttsInherit : storedVoiceDisplayName(pref!.engine, pref.voice)}',
          if (service.lastReader == reader && service.playbackUnavailable)
            l.ttsPlaybackUnavailable,
          if (last.isNotEmpty) '${l.ttsLastPlayback}: $last',
        ];

        return Material(
          color: Colors.transparent,
          child: InkWell(
            key: Key('reader-voice-tile-${reader.name}'),
            borderRadius: BorderRadius.circular(12),
            onTap: () async {
              final id = await _showEngineOverrideSheet(
                context,
                title: title,
                inheritLabel: l.ttsInherit,
                currentEngineId: pref?.engine,
                engines: engines,
              );
              if (id == null || id == (pref?.engine ?? '')) return;
              await service.setReaderPreference(
                reader,
                id.isEmpty ? null : ReaderVoicePreference(id),
              );
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 44, minHeight: 54),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: (hasOverride
                                ? AppColors.accentRead
                                : Colors.white)
                            .withValues(alpha: hasOverride ? 0.16 : 0.06),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Icon(
                        _iconForReader(reader),
                        size: 18,
                        color: hasOverride
                            ? const Color(0xFF90CAF9)
                            : AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              if (hasOverride) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.accentRead
                                        .withValues(alpha: 0.18),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    l.ttsOverride,
                                    style: const TextStyle(
                                      color: Color(0xFF90CAF9),
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            statusLines.join(' · '),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: hasOverride
                                  ? AppColors.textSecondary
                                  : AppColors.textMuted,
                              fontSize: 12,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (canPickVoice) ...[
                      const SizedBox(width: 4),
                      IconButton(
                        key: Key('reader-voice-pick-${reader.name}'),
                        constraints: const BoxConstraints(
                          minWidth: 44,
                          minHeight: 44,
                        ),
                        icon: const Icon(
                          Icons.record_voice_over_rounded,
                          size: 19,
                          color: Color(0xFF90CAF9),
                        ),
                        tooltip: l.ttsVoice,
                        onPressed: () async {
                          final engine = pref!.engine;
                          final voices =
                              await service.readerVoiceCatalog(engine);
                          if (!context.mounted) return;
                          final choice = await showVoicePickerSheet(
                            context,
                            title: '$title · ${l.ttsVoice}',
                            engineId: engine,
                            voices: voices,
                            inheritLabel: l.ttsInherit,
                            selectedVoiceId: pref.voice,
                          );
                          if (choice != null) {
                            await service.setReaderPreference(reader, choice);
                          }
                        },
                      ),
                    ] else ...[
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: Colors.white38,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<String?> _showEngineOverrideSheet(
    BuildContext context, {
    required String title,
    required String inheritLabel,
    required String? currentEngineId,
    required List<TtsEngineInfo> engines,
  }) {
    final selectedId = currentEngineId ?? '';
    return showAppGlassModalSheet<String>(
      context: context,
      backgroundColor: AppSurfaceTone.modal,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(sheetCtx).size.height * 0.78,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 10),
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
                  child: Text(
                    title,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  child: Text(
                    sheetCtx.uiText(
                      'Chọn nguồn phát riêng cho trình đọc này hoặc kế thừa cấu hình chung.',
                    ),
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 12,
                    ),
                  ),
                ),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
                    children: [
                      _EngineChoiceTile(
                        icon: Icons.layers_outlined,
                        title: inheritLabel,
                        subtitle: sheetCtx.uiText(
                          'Tự động đi theo chế độ phát và thứ tự nguồn phát chung',
                        ),
                        selected: selectedId.isEmpty,
                        enabled: true,
                        onTap: () => Navigator.pop(sheetCtx, ''),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 6),
                        child: Divider(color: AppColors.borderSubtle, height: 1),
                      ),
                      for (final engine in engines)
                        _EngineChoiceTile(
                          icon: engine.isOnline
                              ? Icons.cloud_outlined
                              : Icons.memory_rounded,
                          title: sheetCtx.uiText(engine.name),
                          subtitle: sheetCtx.uiText(engine.description),
                          selected: selectedId == engine.id,
                          enabled: engine.isEnabled,
                          disabledBadge: engine.isEnabled
                              ? null
                              : sheetCtx.uiText('Đang tắt'),
                          onTap: engine.isEnabled
                              ? () => Navigator.pop(sheetCtx, engine.id)
                              : null,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _EngineChoiceTile extends StatelessWidget {
  const _EngineChoiceTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.enabled,
    required this.onTap,
    this.disabledBadge,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final bool enabled;
  final VoidCallback? onTap;
  final String? disabledBadge;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: selected
            ? AppColors.accentRead.withValues(alpha: 0.14)
            : Colors.white.withValues(alpha: enabled ? 0.04 : 0.02),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 44, minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Icon(
                    icon,
                    size: 19,
                    color: selected
                        ? const Color(0xFF90CAF9)
                        : (enabled ? Colors.white60 : Colors.white24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                title,
                                style: TextStyle(
                                  color: enabled
                                      ? AppColors.textPrimary
                                      : Colors.white38,
                                  fontSize: 13.5,
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                            if (disabledBadge != null) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.06),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  disabledBadge!,
                                  style: const TextStyle(
                                    color: Colors.white38,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: TextStyle(
                            color: enabled ? AppColors.textMuted : Colors.white24,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (selected)
                    Icon(
                      Icons.check_circle_rounded,
                      size: 19,
                      color: AppColors.accentRead,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The engine that supplied the audio (including cache/system fallback), not
/// the configured preference. Hidden while resolving, or for another reader.
class ReaderPlaybackLabel extends StatelessWidget {
  const ReaderPlaybackLabel(this.reader, {super.key});
  final TtsReader reader;

  @override
  Widget build(BuildContext context) {
    final service = TtsService();
    return ListenableBuilder(
        listenable: service,
        builder: (_, __) {
          final label =
              service.lastReader == reader ? service.lastUsedEngine : '';
          if (label.isEmpty) return const SizedBox.shrink();
          return Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white70, fontSize: 11));
        });
  }
}
