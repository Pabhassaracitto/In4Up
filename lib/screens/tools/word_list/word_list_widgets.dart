// lib/screens/tools/word_list/word_list_widgets.dart
//
// PHASE-2 (OPT-001): tách các widget thuần của WordListScreen ra khỏi
// word_list_screen.dart (file > 3.6K dòng). Widget này KHÔNG phụ thuộc state
// ngoài — chỉ nhận dữ liệu qua constructor. Tên class công khai (không có _)
// vì Dart private identifier là library-scoped — không thể dùng qua import.
//
// Chỉ di chuyển UI; hành vi không đổi.

import 'package:flutter/material.dart' as material;
import 'package:flutter/services.dart'; // HapticFeedback

import 'package:provider/provider.dart';
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:in4up/core/theme/app_typography.dart';
import 'package:in4up/models/word_entry.dart';
import 'package:in4up/providers/vocabulary_provider.dart';

import '../../../models/vocabulary_type.dart';
import '../../../services/vocab_sync_service.dart' show SyncStatus;
import '../../../widgets/sync_status_badge.dart';
import '../../../core/theme/tab_palette.dart';
import 'word_list_models.dart' hide WordEntry;

class ActiveFilterBadge extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback onRemove;

  const ActiveFilterBadge({
    required this.label,
    required this.color,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(right: 6),
      padding: const EdgeInsets.fromLTRB(8, 3, 4, 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: AppTypography.captionSize,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 4),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onRemove,
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Icon(Icons.close, size: 12, color: color),
            ),
          ),
        ],
      ),
    );
  }
}

class AddChip extends StatelessWidget {
  final VoidCallback onTap;
  const AddChip({required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.add, size: 12, color: Colors.grey),
              SizedBox(width: 2),
              Text('Thêm',
                  style: TextStyle(color: Colors.grey, fontSize: 11)),
            ],
          ),
        ),
      );
}

// ══════════════════════════════════════════════════════════
// SMART GROUPS SHEET
// ══════════════════════════════════════════════════════════
class SmartGroupsSheet extends StatelessWidget {
  final VocabularyProvider provider;
  const SmartGroupsSheet({required this.provider});

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.7,
      maxChildSize: 0.9,
      minChildSize: 0.4,
      builder: (_, sc) => Container(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
        child: ListView(controller: sc, children: [
          Center(
              child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                      color: AppColors.textMuted,
                      borderRadius: BorderRadius.circular(2)))),
          const SizedBox(height: 16),
          const Text('Smart Groups',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 20),
          _gSection('📊 Trạng thái', [
            _gItem(Icons.alarm, 'Cần ôn', provider.dueCount,
                AppColors.danger, () {}),
            _gItem(Icons.star, 'Thành thạo', provider.masteredCount,
                AppColors.warning, () {}),
            _gItem(
                Icons.repeat,
                'Gặp nhiều lần',
                provider.frequentlyEncountered.length,
                AppColors.warning,
                () {}),
            _gItem(Icons.visibility_off, 'Điểm mù', provider.blindSpots,
                const Color(0xFF616161), () {}),
          ]),
          const SizedBox(height: 16),
          _gSection(
              '🏷️ Loại',
              VocabularyType.values
                  .map((t) => _gItem(t.icon, t.label(context),
                          provider.wordsByType[t]?.length ?? 0, t.color, () {
                        provider.setFilterType(t);
                        Navigator.pop(context);
                      }))
                  .toList()),
          if (provider.allSources.isNotEmpty) ...[
            const SizedBox(height: 16),
            _gSection(
                '📁 Nguồn',
                provider.allSources
                    .take(10)
                    .map((s) => _gItem(
                            _srcIcon(s),
                            s.length > 25 ? '${s.substring(0, 22)}...' : s,
                            provider.wordsBySource[s]?.length ?? 0,
                            TabPalette.read.color, () {
                          provider.setFilterSource(s);
                          Navigator.pop(context);
                        }))
                    .toList()),
          ],
          if (provider.wordsByDate.isNotEmpty) ...[
            const SizedBox(height: 16),
            _gSection(
                '📅 Thời gian',
                provider.wordsByDate.entries
                    .take(7)
                    .map((e) => _gItem(
                        Icons.calendar_today,
                        e.key,
                        e.value.length,
                        TabPalette.read.color,
                        () => Navigator.pop(context)))
                    .toList()),
          ],
          const SizedBox(height: 32),
        ]),
      ),
    );
  }

  IconData _srcIcon(String s) => s.endsWith('.pdf')
      ? Icons.picture_as_pdf
      : s.startsWith('http')
          ? Icons.language
          : Icons.edit_note;

  Widget _gSection(String title, List<Widget> children) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title,
            style: TextStyle(
                color: Colors.grey[500],
                fontSize: 12,
                fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        ...children
      ]);

  Widget _gItem(IconData icon, String label, int count, Color color,
          VoidCallback onTap) =>
      GestureDetector(
        onTap: onTap,
        child: Container(
            margin: const EdgeInsets.only(bottom: 4),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.03),
                borderRadius: BorderRadius.circular(8)),
            child: Row(children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 10),
              Expanded(
                  child: Text(label,
                      style:
                          const TextStyle(color: Colors.white, fontSize: 13))),
              Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8)),
                  child: Text('$count',
                      style: TextStyle(
                          color: color,
                          fontSize: 11,
                          fontWeight: FontWeight.w600))),
            ])),
      );
}

// ══════════════════════════════════════════════════════════
// SORT SHEET
// ══════════════════════════════════════════════════════════
class SortSheet extends StatelessWidget {
  final WordListSortMode current;
  final ValueChanged<WordListSortMode> onSelected;
  const SortSheet({required this.current, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
      child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
                child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                        color: AppColors.textMuted,
                        borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 16),
            const Text('Sắp xếp',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            ...WordListSortMode.values.map((mode) {
              final sel = current == mode;
              return GestureDetector(
                onTap: () => onSelected(mode),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  decoration: BoxDecoration(
                      color: sel
                          ? TabPalette.read.color.withValues(alpha: 0.15)
                          : Colors.white.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(10),
                      border: sel
                          ? Border.all(
                              color: TabPalette.read.color
                                  .withValues(alpha: 0.4))
                          : null),
                  child: Row(children: [
                    Icon(mode.icon,
                        size: 16,
                        color:
                            sel ? const Color(0xFF9C8FFF) : Colors.grey[500]),
                    const SizedBox(width: 12),
                    Text(mode.label,
                        style: TextStyle(
                            color: sel ? Colors.white : Colors.grey[400],
                            fontWeight:
                                sel ? FontWeight.w600 : FontWeight.normal,
                            fontSize: 13)),
                    if (sel) ...[
                      const Spacer(),
                      const Icon(Icons.check,
                          color: Color(0xFF9C8FFF), size: 16)
                    ],
                  ]),
                ),
              );
            }),
          ]),
    );
  }
}

// ══════════════════════════════════════════════════════════
// SETTINGS SHEET
// ══════════════════════════════════════════════════════════
class SettingsSheet extends StatefulWidget {
  final WordListSettings settings;
  final ValueChanged<WordListSettings> onChanged;
  const SettingsSheet({required this.settings, required this.onChanged});
  @override
  State<SettingsSheet> createState() => SettingsSheetState();
}

class SettingsSheetState extends State<SettingsSheet> {
  late WordListSettings _s;
  @override
  void initState() {
    super.initState();
    _s = widget.settings;
  }

  void _update(WordListSettings s) {
    setState(() => _s = s);
    widget.onChanged(s);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 36),
      child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
                child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                        color: AppColors.textMuted,
                        borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 16),
            const Text('Hiển thị',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold)),
            const SizedBox(height: 20),
            _toggle('Từ', Icons.text_fields, _s.showWord,
                (v) => _update(_s.copyWith(showWord: v))),
            _toggle('Phiên âm', Icons.record_voice_over_outlined,
                _s.showPhonetic, (v) => _update(_s.copyWith(showPhonetic: v))),
            _toggle('Số thứ tự', Icons.format_list_numbered, _s.showNumber,
                (v) => _update(_s.copyWith(showNumber: v))),
            const Divider(color: Color(0xFF1E2A3A), height: 20),
            _toggle('Nghĩa ngắn', Icons.short_text, _s.showShortDefinition,
                (v) => _update(_s.copyWith(showShortDefinition: v))),
            _toggle(
                'Nghĩa đầy đủ',
                Icons.article_outlined,
                _s.showFullDefinition,
                (v) => _update(_s.copyWith(showFullDefinition: v))),
            _toggle('Ví dụ', Icons.format_quote_outlined, _s.showExample,
                (v) => _update(_s.copyWith(showExample: v))),
            const Divider(color: Color(0xFF1E2A3A), height: 32),
            const Text('Đồng bộ dữ liệu',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            const SyncStatusBadge(),
            const SizedBox(height: 12),
            // PSRC-262 — đối chiếu số lượng: "đã lưu trên cloud" vs "đang có
            // trên máy" vs "đang hiển thị", để người dùng thấy rõ khi nào
            // danh sách bị thiếu và có nút kéo TOÀN BỘ về.
            const VocabSyncDiagnosticRow(),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ValueListenableBuilder<SyncStatus>(
                valueListenable:
                    context.read<VocabularyProvider>().syncStatusNotifier,
                builder: (context, status, _) => OutlinedButton.icon(
                  onPressed: status == SyncStatus.syncing
                      ? null
                      : () => context
                          .read<VocabularyProvider>()
                          .syncNow(forceAll: true),
                  icon: const Icon(Icons.sync, size: 18),
                  label: const Text('Đồng bộ ngay bây giờ',
                      style: TextStyle(fontSize: 13)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: TabPalette.read.color,
                    side: BorderSide(color: TabPalette.read.color, width: 1.2),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ),
            ),
          ]),
    );
  }

  Widget _toggle(
          String label, IconData icon, bool value, ValueChanged<bool> cb) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Icon(icon, size: 16, color: Colors.grey[500]),
          const SizedBox(width: 12),
          Expanded(
              child: Text(label,
                  style: const TextStyle(color: Colors.white, fontSize: 13))),
          Switch(
              value: value,
              onChanged: cb,
              activeThumbColor: TabPalette.read.color,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap),
        ]),
      );
}

// ══════════════════════════════════════════════════════════
// PSRC-262 — DIAGNOSTIC ROW: đã lưu (cloud) vs đã có vs đang hiển thị
// ══════════════════════════════════════════════════════════

/// Hiển thị 3 con số để người dùng phân biệt rõ:
///   • "Trên máy"   = tổng từ ĐÃ LƯU cục bộ (`VocabularyProvider.total`).
///   • "Đang hiển thị" = sau lọc/tìm (`displayedCount`) — nhỏ hơn không có
///     nghĩa là mất, chỉ là đang lọc.
///   • "Trên cloud" = số document đã lưu trên tài khoản (best-effort); khi
///     lớn hơn "Trên máy" → dấu hiệu danh sách thiếu, kèm nút kéo TOÀN BỘ về.
class VocabSyncDiagnosticRow extends StatefulWidget {
  const VocabSyncDiagnosticRow();

  @override
  State<VocabSyncDiagnosticRow> createState() =>
      VocabSyncDiagnosticRowState();
}

class VocabSyncDiagnosticRowState extends State<VocabSyncDiagnosticRow> {
  bool _loading = false;
  bool _resyncing = false;
  int? _cloudCount;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      final diag = await context.read<VocabularyProvider>().inspectSyncCounts();
      if (mounted) setState(() => _cloudCount = diag.cloudCount);
    } catch (_) {
      // Best-effort: không đọc được cloud → để null (phân biệt với "rỗng").
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resyncAll() async {
    if (_resyncing) return;
    setState(() => _resyncing = true);
    try {
      await context.read<VocabularyProvider>().syncNow(forceAll: true);
    } finally {
      if (mounted) {
        setState(() => _resyncing = false);
        _refresh();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<VocabularyProvider>();
    final saved = provider.total;
    final shown = provider.displayedCount;
    final cloud = _cloudCount;
    final cloudHasMore = cloud != null && cloud > saved;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              _diagStat('Trên máy', '$saved', TabPalette.read.color),
              _diagStat('Đang hiển thị', '$shown', const Color(0xFF42A5F5)),
              _diagStat(
                'Trên cloud',
                _loading ? '…' : (cloud == null ? '—' : '$cloud'),
                AppColors.success,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            context.uiText(
              cloud == null
                  ? 'Không đọc được cloud (offline/chưa đăng nhập). Số "Đang hiển thị" nhỏ hơn "Trên máy" chỉ do đang lọc/tìm.'
                  : cloudHasMore
                      ? 'Cloud có $cloud từ nhưng máy chỉ có $saved — danh sách đang thiếu. Hãy kéo toàn bộ về.'
                      : 'Cloud và máy khớp nhau. "Đang hiển thị" nhỏ hơn "Trên máy" chỉ do lọc/tìm.',
            ),
            style: TextStyle(
              fontSize: 11,
              height: 1.4,
              color: cloudHasMore
                  ? AppColors.warning
                  : Colors.grey[500],
            ),
          ),
          if (cloudHasMore) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _resyncing ? null : _resyncAll,
                icon: _resyncing
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.cloud_download_outlined, size: 16),
                label: Text(
                  context.uiText(
                    _resyncing
                        ? 'Đang kéo toàn bộ từ cloud…'
                        : 'Kéo toàn bộ $cloud từ về máy',
                  ),
                  style: const TextStyle(fontSize: 12),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.success,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _diagStat(String label, String value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(value,
            style: TextStyle(
                color: color, fontSize: 16, fontWeight: FontWeight.w800)),
        Text(context.uiText(label),
            style: TextStyle(
                color: Colors.grey[500],
                fontSize: AppTypography.captionSize)),
      ],
    );
  }
}

// ══════════════════════════════════════════════════════════
// HELPER WIDGETS
// ══════════════════════════════════════════════════════════

class CountBadge extends StatelessWidget {
  final int count;
  final Color color;
  final IconData? icon;
  final String? label;
  final VoidCallback? onTap;
  const CountBadge(
      {required this.count,
      required this.color,
      this.icon,
      this.label,
      this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: color.withValues(alpha: 0.3))),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (icon != null) ...[
                Icon(icon, size: 10, color: color),
                const SizedBox(width: 3)
              ],
              Text('$count${label != null ? ' $label' : ''}',
                  style: TextStyle(
                      color: color, fontSize: 11, fontWeight: FontWeight.w700)),
            ])),
      );
}

class DropdownChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  const DropdownChip(
      {required this.icon,
      required this.label,
      required this.color,
      required this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: color.withValues(alpha: 0.25))),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 13, color: color),
              const SizedBox(width: 5),
              Text(label,
                  style: TextStyle(
                      color: color, fontSize: 11, fontWeight: FontWeight.w600)),
              const SizedBox(width: 3),
              Icon(Icons.arrow_drop_down, size: 14, color: color),
            ])),
      );
}

class PlayAllButton extends StatelessWidget {
  final bool isPlaying;
  final VoidCallback onTap;
  const PlayAllButton({required this.isPlaying, required this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
                gradient: isPlaying
                    ? const LinearGradient(
                        colors: [AppColors.danger, AppColors.danger])
                    : LinearGradient(
                        colors: [Color(0xFF4527A0), TabPalette.read.color]),
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(
                      color: (isPlaying
                              ? AppColors.danger
                              : TabPalette.read.color)
                          .withValues(alpha: 0.35),
                      blurRadius: 8,
                      offset: const Offset(0, 2))
                ]),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(isPlaying ? Icons.stop : Icons.play_arrow,
                  color: Colors.white, size: 16),
              const SizedBox(width: 5),
              Text(isPlaying ? 'Dừng' : 'Phát tất cả',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700)),
            ])),
      );
}

Future<void> _showRepeatCountMenu(
  BuildContext context, {
  required int current,
  required ValueChanged<int> onChanged,
  bool allowInfinite = false,
}) async {
  final box = context.findRenderObject() as RenderBox?;
  final overlay = Overlay.of(context).context.findRenderObject() as RenderBox?;
  if (box == null || overlay == null) return;

  final rect = RelativeRect.fromRect(
    Rect.fromPoints(
      box.localToGlobal(Offset.zero, ancestor: overlay),
      box.localToGlobal(box.size.bottomRight(Offset.zero), ancestor: overlay),
    ),
    Offset.zero & overlay.size,
  );

  final selected = await showMenu<int>(
    context: context,
    position: rect,
    color: AppSurfaceTone.modal,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    items: [
      if (allowInfinite)
        PopupMenuItem<int>(
          value: 0,
          child: RepeatMenuItem(label: '∞', subtitle: 'Lặp mãi', selected: current == 0),
        ),
      for (final value in [1, 2, 3, 4, 5, 7, 10])
        PopupMenuItem<int>(
          value: value,
          child: RepeatMenuItem(
            label: '$value×',
            subtitle: value == 1 ? 'Một lần' : '$value lần',
            selected: current == value,
          ),
        ),
      const PopupMenuDivider(height: 1),
      const PopupMenuItem<int>(
        value: -1,
        child: RepeatMenuItem(label: 'Tùy chỉnh...', subtitle: 'Nhập số khác'),
      ),
    ],
  );

  if (selected == null) return;
  if (selected == -1) {
    final ctrl = TextEditingController(text: current > 0 ? '$current' : '');
    final custom = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A2235),
        title: const Text('Nhập số lần lặp', style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
              hintText: context.uiText('VD: 12'),
            hintStyle: TextStyle(color: Colors.grey[600]),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            onPressed: () {
              final value = int.tryParse(ctrl.text.trim());
              Navigator.pop(ctx, value);
            },
            child: const Text('OK'),
          ),
        ],
      ),
    );
    if (custom != null && custom >= 0) {
      HapticFeedback.selectionClick();
      onChanged(custom);
    }
    return;
  }

  HapticFeedback.selectionClick();
  onChanged(selected);
}

class RepeatMenuItem extends StatelessWidget {
  final String label;
  final String subtitle;
  final bool selected;

  const RepeatMenuItem({
    required this.label,
    required this.subtitle,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (selected)
          const Padding(
            padding: EdgeInsets.only(right: 8),
            child: Icon(Icons.check, size: 14, color: AppColors.warning),
          )
        else
          const SizedBox(width: 22),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.uiText(label),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                context.uiText(subtitle),
                style: const TextStyle(color: Colors.white70, fontSize: 11),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class ListRepeatButton extends StatelessWidget {
  final int count, current;
  final ValueChanged<int> onChanged;
  const ListRepeatButton(
      {required this.count, required this.current, required this.onChanged});
  @override
  Widget build(BuildContext context) {
    final label = count == 0 ? '∞' : '$count×';
    return GestureDetector(
      onTap: () => _showRepeatCountMenu(
        context,
        current: count,
        allowInfinite: true,
        onChanged: onChanged,
      ),
      child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
              color: count != 1
                  ? AppColors.warning.withValues(alpha: 0.15)
                  : Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                  color: count != 1
                      ? AppColors.warning.withValues(alpha: 0.3)
                      : Colors.white.withValues(alpha: 0.1))),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.repeat,
                size: 13,
                color: count != 1 ? AppColors.warning : Colors.grey[600]),
            const SizedBox(width: 4),
            Text(current > 0 ? '$current/$label' : label,
                style: TextStyle(
                    color:
                        count != 1 ? AppColors.warning : Colors.grey[600],
                    fontSize: 11,
                    fontWeight: FontWeight.w600)),
          ])),
    );
  }
}

class PerWordRepeatBtn extends StatelessWidget {
  final int count;
  final bool isPlaying;
  final int currentRepeat;
  final ValueChanged<int> onChanged;
  const PerWordRepeatBtn(
      {required this.count,
      required this.isPlaying,
      required this.currentRepeat,
      required this.onChanged});
  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _showRepeatCountMenu(
          context,
          current: count,
          onChanged: (v) => onChanged(v.clamp(1, 999)),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
          child: Center(
            child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                decoration: BoxDecoration(
                    color: count > 1
                        ? AppColors.warning.withValues(alpha: 0.15)
                        : Colors.white.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(
                        color: count > 1
                            ? AppColors.warning.withValues(alpha: 0.4)
                            : Colors.white.withValues(alpha: 0.08))),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.repeat,
                      size: 11,
                      color: count > 1
                          ? AppColors.warning
                          : Colors.grey[500]),
                  const SizedBox(width: 2),
                  Text(
                      isPlaying && currentRepeat > 0
                          ? '$currentRepeat/$count'
                          : '$count×',
                      style: TextStyle(
                          color: count > 1
                              ? AppColors.warning
                              : Colors.grey[500],
                          fontSize: AppTypography.captionSize,
                          fontWeight: FontWeight.w700)),
                ])),
          ),
        ),
      );
}

class SectionHeader extends StatelessWidget {
  final IconData icon;
  final String label;
  const SectionHeader({required this.icon, required this.label});
  @override
  Widget build(BuildContext context) => Row(children: [
        Icon(icon, size: 13, color: Colors.grey[500]),
        const SizedBox(width: 6),
        Text(context.uiText(label),
            style: TextStyle(
                color: Colors.grey[400],
                fontSize: 11,
                fontWeight: FontWeight.w600)),
      ]);
}

class RelatedChip extends StatelessWidget {
  final WordEntry entry;
  final String prefix;
  const RelatedChip({required this.entry, required this.prefix});
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 4, right: 6),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
            color: entry.vocabType.bgColor,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
                color: entry.vocabType.color.withValues(alpha: 0.3))),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text('$prefix ',
              style: TextStyle(
                  color: entry.vocabType.color,
                  fontSize: AppTypography.captionSize,
                  fontWeight: FontWeight.w600)),
          Text(entry.word,
              style: TextStyle(
                  color: entry.vocabType.color,
                  fontSize: 11,
                  fontWeight: FontWeight.w600)),
        ]),
      );
}

class SkillBar extends StatelessWidget {
  final String label;
  final double value;
  final Color color;
  const SkillBar(
      {required this.label, required this.value, required this.color});
  @override
  Widget build(BuildContext context) => Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(label,
              style: TextStyle(
                  color: Colors.grey[500],
                  fontSize: AppTypography.captionSize)),
          const Spacer(),
          Text('${(value * 100).toInt()}%',
              style: TextStyle(
                  color: Colors.grey[500],
                  fontSize: AppTypography.captionSize)),
        ]),
        const SizedBox(height: 2),
        ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(
                value: value,
                minHeight: 4,
                backgroundColor: Colors.white.withValues(alpha: 0.06),
                valueColor: AlwaysStoppedAnimation(color))),
      ]));
}

class ActionBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  const ActionBtn(
      {required this.icon,
      required this.label,
      required this.color,
      required this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: color.withValues(alpha: 0.25))),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 5),
              Text(label,
                  style: TextStyle(
                      color: color, fontSize: 11, fontWeight: FontWeight.w600)),
            ])),
      );
}

class DecomposeChip extends StatelessWidget {
  final String word;
  final bool selected, exists;
  final Color color;
  final VoidCallback? onTap;
  const DecomposeChip(
      {required this.word,
      required this.selected,
      required this.exists,
      required this.color,
      this.onTap});
  @override
  Widget build(BuildContext context) {
    final active = selected;
    final canTap = onTap != null;
    return Semantics(
      button: canTap,
      selected: selected,
      label: exists
          ? '$word, ${context.uiText('Đã lưu sẵn')}'
          : word,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                  color: active
                      ? color.withValues(alpha: 0.2)
                      : exists
                          ? Colors.white.withValues(alpha: 0.06)
                          : Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                      color: active
                          ? color
                          : exists
                              ? AppColors.warning
                              : Colors.white.withValues(alpha: 0.24))),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (active)
                  Icon(Icons.check_circle, size: 14, color: color)
                else if (exists)
                  const Icon(Icons.link, size: 14, color: AppColors.warning),
                if (active || exists) const SizedBox(width: 4),
                material.Text(word,
                    style: TextStyle(
                        color: active ? Colors.white : Colors.white70,
                        fontSize: 14)),
              ])),
        ),
      ),
    );
  }
}

class FilterSegmentChip extends StatelessWidget {
  final String label;
  final Color? color;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  const FilterSegmentChip({
    required this.label,
    this.color,
    required this.isSelected,
    required this.onTap,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final chipColor = color ?? const Color(0xFF42A5F5);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? chipColor.withValues(alpha: 0.2) : Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isSelected ? chipColor.withValues(alpha: 0.5) : Colors.transparent,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                color: isSelected ? chipColor : Colors.grey[400],
                fontSize: AppTypography.captionSize,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
            if (onDelete != null) ...[
              const SizedBox(width: 4),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onDelete,
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(Icons.close, size: 12, color: Colors.grey[400]),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
