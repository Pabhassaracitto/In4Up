import AppIntents
import Foundation
import WidgetKit

// MARK: - PLAN-050 · PLAN-054 · ADR-0040 · ADR-0048 — iOS 17+ Interactive Intents
//
// Enables zero-app-launch vocabulary interactions directly on the Home Screen,
// Lock Screen, and StandBy. Grading events are persisted to `pending_srs_journal_v1`
// in App Group storage and reconciled into canonical 3-skill SM-2 on app resume.

@available(iOS 17.0, iOSApplicationExtension 17.0, *)
struct FlipFlashcardIntent: AppIntent {
  static var title: LocalizedStringResource = "Flip Flashcard Meaning"
  static var description = IntentDescription("Show or hide the meaning of the current vocabulary card.")

  init() {}

  func perform() async throws -> some IntentResult {
    In4UpWidgetStore.shared.toggleFlip()
    WidgetCenter.shared.reloadTimelines(ofKind: In4UpFlashcardSrsWidget.widgetKind)
    return .result()
  }
}

@available(iOS 17.0, iOSApplicationExtension 17.0, *)
struct NextFlashcardIntent: AppIntent {
  static var title: LocalizedStringResource = "Next Flashcard"
  static var description = IntentDescription("Advance to the next due vocabulary card in the widget preview.")

  init() {}

  func perform() async throws -> some IntentResult {
    In4UpWidgetStore.shared.advanceCard()
    WidgetCenter.shared.reloadTimelines(ofKind: In4UpFlashcardSrsWidget.widgetKind)
    return .result()
  }
}

@available(iOS 17.0, iOSApplicationExtension 17.0, *)
struct GradeFlashcardAgainIntent: AppIntent {
  static var title: LocalizedStringResource = "Mark Card Again"
  static var description = IntentDescription("Reveal meaning first if hidden, then schedule card for immediate review.")

  init() {}

  func perform() async throws -> some IntentResult {
    In4UpWidgetStore.shared.gradeCurrentCard(outcome: "again")
    WidgetCenter.shared.reloadAllTimelines()
    return .result()
  }
}

@available(iOS 17.0, iOSApplicationExtension 17.0, *)
struct GradeFlashcardLaterIntent: AppIntent {
  static var title: LocalizedStringResource = "Review Card Later"
  static var description = IntentDescription("Record Good recall and advance to the next due card.")

  init() {}

  func perform() async throws -> some IntentResult {
    In4UpWidgetStore.shared.gradeCurrentCard(outcome: "later")
    WidgetCenter.shared.reloadAllTimelines()
    return .result()
  }
}

@available(iOS 17.0, iOSApplicationExtension 17.0, *)
struct GradeFlashcardMasteredIntent: AppIntent {
  static var title: LocalizedStringResource = "Master Card"
  static var description = IntentDescription("Mark word as mastered and retire it from automatic widget reminders.")

  init() {}

  func perform() async throws -> some IntentResult {
    In4UpWidgetStore.shared.gradeCurrentCard(outcome: "mastered")
    WidgetCenter.shared.reloadAllTimelines()
    return .result()
  }
}

@available(iOS 17.0, iOSApplicationExtension 17.0, *)
struct UndoFlashcardGradeIntent: AppIntent {
  static var title: LocalizedStringResource = "Undo Last Grade"
  static var description = IntentDescription("Revert the most recent vocabulary card grade on the widget.")

  init() {}

  func perform() async throws -> some IntentResult {
    In4UpWidgetStore.shared.undoLastGrade()
    WidgetCenter.shared.reloadAllTimelines()
    return .result()
  }
}

@available(iOS 17.0, iOSApplicationExtension 17.0, *)
struct NextSpotlightWordIntent: AppIntent {
  static var title: LocalizedStringResource = "Next Spotlight Word"
  static var description = IntentDescription("Rotate immediately to the next highlighted vocabulary word.")

  init() {}

  func perform() async throws -> some IntentResult {
    In4UpWidgetStore.shared.rotateSpotlight()
    WidgetCenter.shared.reloadAllTimelines()
    return .result()
  }
}

@available(iOS 17.0, iOSApplicationExtension 17.0, *)
struct MasterSpotlightWordIntent: AppIntent {
  static var title: LocalizedStringResource = "Master Spotlight Word"
  static var description = IntentDescription("Mark the current spotlight word as mastered and rotate to the next word.")

  init() {}

  func perform() async throws -> some IntentResult {
    In4UpWidgetStore.shared.masterCurrentSpotlightWord()
    WidgetCenter.shared.reloadAllTimelines()
    return .result()
  }
}
