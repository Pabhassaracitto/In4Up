// lib/screens/memory_mode/models/memory_stage.dart

import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
enum MemoryStage {
  seed,
  sprout,
  tree,
  branch,
  bud,
  bloom,
}

extension MemoryStageExtension on MemoryStage {
  // ==================== LABELS ====================
  String get label {
    switch (this) {
      case MemoryStage.seed:
        return 'Hạt giống';
      case MemoryStage.sprout:
        return 'Cây non';
      case MemoryStage.tree:
        return 'Cây lớn';
      case MemoryStage.branch:
        return 'Nhánh';
      case MemoryStage.bud:
        return 'Nụ';
      case MemoryStage.bloom:
        return 'Hoa';
    }
  }

  String get emoji {
    switch (this) {
      case MemoryStage.seed:
        return '🌰';
      case MemoryStage.sprout:
        return '🌱';
      case MemoryStage.tree:
        return '🌳';
      case MemoryStage.branch:
        return '🌿';
      case MemoryStage.bud:
        return '🌸';
      case MemoryStage.bloom:
        return '🌺';
    }
  }

  String get description {
    switch (this) {
      case MemoryStage.seed:
        return 'Vừa học, cần ôn ngay';
      case MemoryStage.sprout:
        return 'Bắt đầu nhớ, dễ quên';
      case MemoryStage.tree:
        return 'Đang củng cố';
      case MemoryStage.branch:
        return 'Mở rộng liên kết';
      case MemoryStage.bud:
        return 'Gần thuộc';
      case MemoryStage.bloom:
        return 'Đã thuộc!';
    }
  }

  // ==================== VISUAL PROPERTIES ====================
  double get fontScale {
    switch (this) {
      case MemoryStage.seed:
        return 1.6;
      case MemoryStage.sprout:
        return 1.35;
      case MemoryStage.tree:
        return 1.15;
      case MemoryStage.branch:
        return 1.0;
      case MemoryStage.bud:
        return 0.85;
      case MemoryStage.bloom:
        return 0.75;
    }
  }

  double get cardMinHeight {
    switch (this) {
      case MemoryStage.seed:
        return 100;
      case MemoryStage.sprout:
        return 85;
      case MemoryStage.tree:
        return 72;
      case MemoryStage.branch:
        return 60;
      case MemoryStage.bud:
        return 52;
      case MemoryStage.bloom:
        return 44;
    }
  }

  Color get primaryColor {
    switch (this) {
      case MemoryStage.seed:
        return const Color(0xFFFF6B6B);
      case MemoryStage.sprout:
        return AppColors.warning;
      case MemoryStage.tree:
        return const Color(0xFFFFEE58);
      case MemoryStage.branch:
        return const Color(0xFF81C784);
      case MemoryStage.bud:
        return const Color(0xFF64B5F6);
      case MemoryStage.bloom:
        return const Color(0xFFCE93D8);
    }
  }

  Color get backgroundColor {
    switch (this) {
      case MemoryStage.seed:
        return AppColors.danger.withValues(alpha: 0.20);
      case MemoryStage.sprout:
        return AppColors.warning.withValues(alpha: 0.15);
      // Bốn bậc NỞ: hạt → mầm → nụ → hoa. Một dãy ấm dần, không phải bốn
      // màu rời (GLASS-TAB-001). `#FFEB3B` cũ chroma 0.18 và quá chói cho
      // một nền 10%.
      case MemoryStage.tree:
        return AppColors.categoryPhoneme.withValues(alpha: 0.12);
      case MemoryStage.branch:
        return AppColors.categoryVideo.withValues(alpha: 0.12);
      case MemoryStage.bud:
        return AppColors.warning.withValues(alpha: 0.10);
      case MemoryStage.bloom:
        return AppColors.categoryGrammar.withValues(alpha: 0.10);
    }
  }

  /// ADR-0069 (D4): giữ độ tương phản chữ đạt chuẩn WCAG AA (>= 4.5:1) trên nền
  /// kính tối ngay cả với từ đã thuộc ở giai đoạn [bloom].
  double get textOpacity {
    switch (this) {
      case MemoryStage.seed:
        return 1.0;
      case MemoryStage.sprout:
        return 0.96;
      case MemoryStage.tree:
        return 0.94;
      case MemoryStage.branch:
        return 0.92;
      case MemoryStage.bud:
        return 0.90;
      case MemoryStage.bloom:
        return 0.88;
    }
  }

  double get borderWidth {
    switch (this) {
      case MemoryStage.seed:
        return 2.0;
      case MemoryStage.sprout:
        return 1.6;
      case MemoryStage.tree:
        return 1.3;
      case MemoryStage.branch:
        return 1.0;
      case MemoryStage.bud:
        return 0.8;
      case MemoryStage.bloom:
        return 0.75;
    }
  }

  double get elevation {
    switch (this) {
      case MemoryStage.seed:
        return 8.0;
      case MemoryStage.sprout:
        return 5.0;
      case MemoryStage.tree:
        return 3.0;
      case MemoryStage.branch:
        return 1.5;
      case MemoryStage.bud:
        return 0.5;
      case MemoryStage.bloom:
        return 0.0;
    }
  }

  // ==================== SRS INTERVALS ====================
  int get reviewIntervalHours {
    switch (this) {
      case MemoryStage.seed:
        return 1;
      case MemoryStage.sprout:
        return 8;
      case MemoryStage.tree:
        return 24;
      case MemoryStage.branch:
        return 72;
      case MemoryStage.bud:
        return 168;
      case MemoryStage.bloom:
        return 720;
    }
  }

  int get requiredCorrectReviews {
    switch (this) {
      case MemoryStage.seed:
        return 1;
      case MemoryStage.sprout:
        return 2;
      case MemoryStage.tree:
        return 3;
      case MemoryStage.branch:
        return 3;
      case MemoryStage.bud:
        return 2;
      case MemoryStage.bloom:
        return 1;
    }
  }

  MemoryStage? get next {
    final values = MemoryStage.values;
    final idx = values.indexOf(this);
    if (idx >= values.length - 1) return null;
    return values[idx + 1];
  }

  MemoryStage get demoted {
    switch (this) {
      case MemoryStage.seed:
        return MemoryStage.seed;
      case MemoryStage.sprout:
        return MemoryStage.seed;
      case MemoryStage.tree:
        return MemoryStage.sprout;
      case MemoryStage.branch:
        return MemoryStage.tree;
      case MemoryStage.bud:
        return MemoryStage.branch;
      case MemoryStage.bloom:
        return MemoryStage.bud;
    }
  }

  IconData get icon {
    switch (this) {
      case MemoryStage.seed:
        return Icons.grass;
      case MemoryStage.sprout:
        return Icons.eco;
      case MemoryStage.tree:
        return Icons.park;
      case MemoryStage.branch:
        return Icons.nature;
      case MemoryStage.bud:
        return Icons.local_florist;
      case MemoryStage.bloom:
        return Icons.filter_vintage;
    }
  }

  double get progressRatio {
    return index / (MemoryStage.values.length - 1);
  }
}
