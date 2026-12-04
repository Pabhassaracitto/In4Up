import 'package:shared_preferences/shared_preferences.dart';

/// Local intent, not a curriculum or a spiritual attainment score.
enum LearningGoal { read, listen, memorize }

class LearningGoalPreference {
  final LearningGoal? goal;
  final bool skipped;
  const LearningGoalPreference({this.goal, this.skipped = false});
}

class LearningGoalStore {
  static const preferenceKey = 'home.learning_goal.v1';
  const LearningGoalStore();

  Future<LearningGoalPreference> load() async {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.get(preferenceKey);
    for (final goal in LearningGoal.values) {
      if (value == goal.name) return LearningGoalPreference(goal: goal);
    }
    return LearningGoalPreference(skipped: value == 'skipped');
  }

  Future<void> save(LearningGoal? goal) async {
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setString(preferenceKey, goal?.name ?? 'skipped');
    if (!saved) throw StateError('Learning goal was not saved');
  }
}

String learningGoalLabel(LearningGoal goal) => switch (goal) {
  LearningGoal.read => 'Đọc hiểu',
  LearningGoal.listen => 'Nghe theo',
  LearningGoal.memorize => 'Ghi nhớ',
};

String learningGoalNextStep(LearningGoal goal) => switch (goal) {
  LearningGoal.read => 'Chọn một đoạn ngắn để đọc và tự nói lại ý chính.',
  LearningGoal.listen => 'Chọn một bài nghe và nghe lại một đoạn vừa sức.',
  LearningGoal.memorize => 'Chọn một bài để thử nhớ trước khi xem đáp án.',
};
