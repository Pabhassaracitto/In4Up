import SwiftUI
import WidgetKit

// MARK: - PLAN-050 · PLAN-054 · ADR-0040 · ADR-0048 — In4Up WidgetKit Bundle Entrypoint

@main
struct In4UpWidgetsBundle: WidgetBundle {
  var body: some Widget {
    In4UpQuickBarWidget()
    In4UpContinueLearningWidget()
    In4UpFlashcardSrsWidget()
    In4UpStreakPulseWidget()
    In4UpWordSpotlightWidget()
  }
}
