import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:in4up/core/theme/tab_palette.dart';
import 'package:provider/provider.dart';

import '../../providers/vocabulary_provider.dart';
import 'map_tab.dart';
import 'triangle_tab.dart';
import 'venn_tab.dart';
import 'vocabulary_six_skill_view.dart';
import 'word_list/knowledge_graph_screen.dart';

enum VocabAtlasMode {
  venn,
  sixSkills,
  triangle,
  wordMap,
  knowledgeGraph,
}

/// Không gian Bản đồ Năng lực hợp nhất cho Tab Nhớ (`VocabMasteryAtlasScreen`):
/// cho phép chuyển 1 chạm giữa 5 góc nhìn bổ trợ nhau mà không phải thoát ra
/// vào lại nhiều lần:
/// 1. **Venn** (3 kỹ năng đầu vào & kéo gom nhóm 8 vùng)
/// 2. **Sáu kỹ năng** (Lục giác Input ↔ Output, Archetype, Phòng luyện Dùng/Nói/Viết, Scatter)
/// 3. **Tam giác** (Bản đồ cân bằng 3 chiều & Đánh giá nhanh)
/// 4. **Word Map** (Trục Thành thạo × Cân bằng)
/// 5. **Đồ thị** (`KnowledgeGraphScreen` — liên kết khái niệm & từ vựng)
class VocabMasteryAtlasScreen extends StatefulWidget {
  final VocabAtlasMode initialMode;

  const VocabMasteryAtlasScreen({
    super.key,
    this.initialMode = VocabAtlasMode.venn,
  });

  @override
  State<VocabMasteryAtlasScreen> createState() =>
      _VocabMasteryAtlasScreenState();
}

class _VocabMasteryAtlasScreenState extends State<VocabMasteryAtlasScreen> {
  late VocabAtlasMode _mode = widget.initialMode;

  Color _accentFor(VocabAtlasMode mode) {
    return switch (mode) {
      VocabAtlasMode.venn => TabPalette.remember.color,
      VocabAtlasMode.sixSkills => AppColors.success,
      VocabAtlasMode.triangle => AppColors.warning,
      VocabAtlasMode.wordMap => TabPalette.read.color,
      VocabAtlasMode.knowledgeGraph => AppColors.jade,
    };
  }

  String _titleFor(BuildContext context, VocabAtlasMode mode) {
    return switch (mode) {
      VocabAtlasMode.venn => context.uiText('Venn ba kỹ năng'),
      VocabAtlasMode.sixSkills => context.uiText('Sáu kỹ năng'),
      VocabAtlasMode.triangle => context.uiText('Bản đồ tam giác'),
      VocabAtlasMode.wordMap => 'Word Map',
      VocabAtlasMode.knowledgeGraph => 'Knowledge Graph',
    };
  }

  @override
  Widget build(BuildContext context) {
    final accent = _accentFor(_mode);

    return Theme(
      data: Theme.of(context).copyWith(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: AppSurfaceTone.base,
        appBarTheme: AppBarTheme(
          backgroundColor: AppSurfaceTone.elevated,
          elevation: 0,
        ),
      ),
      child: Scaffold(
        backgroundColor: AppSurfaceTone.base,
        appBar: AppBar(
          title: Text(
            _titleFor(context, _mode),
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
          ),
          leading: IconButton(
            tooltip: context.uiText('Đóng'),
            icon: Icon(Icons.arrow_back, color: accent),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: Column(
          children: [
            _buildModeSelector(context),
            Expanded(child: _buildActiveView(context)),
          ],
        ),
      ),
    );
  }

  Widget _buildModeSelector(BuildContext context) {
    final items = <(VocabAtlasMode, IconData, String)>[
      (VocabAtlasMode.venn, Icons.bubble_chart_outlined, context.uiText('Venn')),
      (
        VocabAtlasMode.sixSkills,
        Icons.hexagon_outlined,
        context.uiText('Sáu kỹ năng'),
      ),
      (
        VocabAtlasMode.triangle,
        Icons.change_history_rounded,
        context.uiText('Tam giác'),
      ),
      (VocabAtlasMode.wordMap, Icons.map_outlined, 'Word Map'),
      (
        VocabAtlasMode.knowledgeGraph,
        Icons.hub_outlined,
        context.uiText('Đồ thị từ'),
      ),
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
      decoration: BoxDecoration(
        color: AppSurfaceTone.elevated,
        border: Border(
          bottom: BorderSide(color: Colors.white.withValues(alpha: 0.07)),
        ),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final item in items)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: _AtlasPill(
                  widgetKey: ValueKey('atlas_mode_${item.$1.name}'),
                  icon: item.$2,
                  label: item.$3,
                  active: _mode == item.$1,
                  color: _accentFor(item.$1),
                  onTap: () => setState(() => _mode = item.$1),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveView(BuildContext context) {
    switch (_mode) {
      case VocabAtlasMode.venn:
        return const VennTab(
          key: ValueKey('atlas_view_venn'),
          forceInitialSixSkillMode: false,
        );
      case VocabAtlasMode.sixSkills:
        return Consumer<VocabularyProvider>(
          builder: (context, prov, _) => VocabularySixSkillView(
            key: const ValueKey('atlas_view_six_skills'),
            words: prov.allWords,
          ),
        );
      case VocabAtlasMode.triangle:
        return const TriangleTab(key: ValueKey('atlas_view_triangle'));
      case VocabAtlasMode.wordMap:
        return const MapTab(key: ValueKey('atlas_view_word_map'));
      case VocabAtlasMode.knowledgeGraph:
        return const KnowledgeGraphScreen(
          key: ValueKey('atlas_view_graph'),
          embedded: true,
        );
    }
  }
}

class _AtlasPill extends StatelessWidget {
  final Key widgetKey;
  final IconData icon;
  final String label;
  final bool active;
  final Color color;
  final VoidCallback onTap;

  const _AtlasPill({
    required this.widgetKey,
    required this.icon,
    required this.label,
    required this.active,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: widgetKey,
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: active
                ? color.withValues(alpha: 0.22)
                : Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: active ? color : Colors.white12,
              width: active ? 1.4 : 1.0,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: active ? color : Colors.white70),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: active ? Colors.white : Colors.white70,
                  fontSize: 12,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
