import Foundation
import WidgetKit

// MARK: - PLAN-050 · PLAN-054 · ADR-0040 · ADR-0048 — App Group Store & TimelineProvider
//
// Reads `widget_snapshot_json` from `group.com.in4up.shared` (< 2 ms, zero
// Flutter Engine / FFI startup) and maintains the offline SRS grading journal
// (`pending_srs_journal_v1`) + optimistic completion state + 30-minute spotlight
// timeline rotation.

final class In4UpWidgetStore {
  static let shared = In4UpWidgetStore()

  static let appGroupSuiteName = "group.com.in4up.shared"
  static let snapshotKey = "widget_snapshot_json"
  static let deckIndexKey = "widget_srs_deck_index"
  static let isFlippedKey = "widget_srs_is_flipped"
  static let pendingJournalKey = "pending_srs_journal_v1"
  static let optimisticDoneIdsKey = "widget_optimistic_done_ids_v1"
  static let pendingAgainRevealIdKey = "widget_pending_again_reveal_id_v1"
  static let undoSlotKey = "widget_undo_slot_v1"
  static let spotlightOffsetKey = "widget_spotlight_offset_v1"
  private static let maxJournalEvents = 64

  private init() {}

  private var defaults: UserDefaults {
    UserDefaults(suiteName: Self.appGroupSuiteName) ?? .standard
  }

  func loadSnapshot() -> WidgetSnapshot {
    let store = defaults
    guard let raw = store.string(forKey: Self.snapshotKey),
          !raw.isEmpty,
          let data = raw.data(using: .utf8)
    else {
      return .emptyInitial
    }
    do {
      return try JSONDecoder().decode(WidgetSnapshot.self, from: data)
    } catch {
      return .emptyInitial
    }
  }

  var optimisticDoneIds: Set<String> {
    let list = defaults.stringArray(forKey: Self.optimisticDoneIdsKey) ?? []
    return Set(list)
  }

  func activeDeck(from snapshot: WidgetSnapshot) -> [WidgetFlashcardItem] {
    let done = optimisticDoneIds
    if done.isEmpty { return snapshot.srs.deck }
    return snapshot.srs.deck.filter { card in
      let key = card.id.isEmpty ? card.word : card.id
      return !done.contains(key)
    }
  }

  func activeSpotlight(from snapshot: WidgetSnapshot) -> [WidgetSpotlightItem] {
    let done = optimisticDoneIds
    if done.isEmpty { return snapshot.spotlight }
    return snapshot.spotlight.filter { item in
      let key = item.id.isEmpty ? item.word : item.id
      return !done.contains(key)
    }
  }

  func currentDeckIndex(deckCount: Int) -> Int {
    guard deckCount > 0 else { return 0 }
    let raw = defaults.integer(forKey: Self.deckIndexKey)
    return ((raw % deckCount) + deckCount) % deckCount
  }

  var isFlipped: Bool {
    defaults.bool(forKey: Self.isFlippedKey)
  }

  var pendingAgainRevealId: String? {
    let raw = defaults.string(forKey: Self.pendingAgainRevealIdKey) ?? ""
    return raw.isEmpty ? nil : raw
  }

  var undoSlot: WidgetUndoSlot? {
    guard let raw = defaults.string(forKey: Self.undoSlotKey),
          let data = raw.data(using: .utf8)
    else {
      return nil
    }
    return try? JSONDecoder().decode(WidgetUndoSlot.self, from: data)
  }

  var spotlightManualOffset: Int {
    max(defaults.integer(forKey: Self.spotlightOffsetKey), 0)
  }

  func toggleFlip() {
    let store = defaults
    store.set(!store.bool(forKey: Self.isFlippedKey), forKey: Self.isFlippedKey)
  }

  func advanceCard() {
    let snapshot = loadSnapshot()
    let count = activeDeck(from: snapshot).count
    let store = defaults
    guard count > 0 else {
      store.set(0, forKey: Self.deckIndexKey)
      store.set(false, forKey: Self.isFlippedKey)
      store.removeObject(forKey: Self.pendingAgainRevealIdKey)
      return
    }
    let next = (currentDeckIndex(deckCount: count) + 1) % count
    store.set(next, forKey: Self.deckIndexKey)
    store.set(false, forKey: Self.isFlippedKey)
    store.removeObject(forKey: Self.pendingAgainRevealIdKey)
  }

  func rotateSpotlight() {
    let store = defaults
    let next = (spotlightManualOffset + 1) % 10000
    store.set(next, forKey: Self.spotlightOffsetKey)
  }

  func gradeCurrentCard(outcome: String) {
    let snapshot = loadSnapshot()
    let deck = activeDeck(from: snapshot)
    guard !deck.isEmpty else { return }

    let store = defaults
    let idx = currentDeckIndex(deckCount: deck.count)
    let card = deck[idx]
    let cardKey = card.id.isEmpty ? card.word : card.id

    // Pedagogical 2-beat behavior: tapping `Again` on an unflipped card reveals meaning first!
    if outcome == "again" && !isFlipped && pendingAgainRevealId != cardKey {
      store.set(true, forKey: Self.isFlippedKey)
      store.set(cardKey, forKey: Self.pendingAgainRevealIdKey)
      return
    }

    let eventId = UUID().uuidString
    appendJournalEvent(eventId: eventId, wordId: card.id, word: card.word, outcome: outcome)

    var done = optimisticDoneIds
    let nextIndex: Int
    if outcome == "later" || outcome == "mastered" {
      done.insert(cardKey)
      let remaining = max(deck.count - 1, 0)
      nextIndex = remaining <= 0 ? 0 : (idx % remaining)
    } else {
      nextIndex = deck.count <= 1 ? 0 : ((idx + 1) % deck.count)
    }

    let undo = WidgetUndoSlot(
      eventId: eventId,
      wordId: cardKey,
      outcome: outcome,
      prevIndex: idx
    )
    if let undoData = try? JSONEncoder().encode(undo),
       let undoRaw = String(data: undoData, encoding: .utf8) {
      store.set(undoRaw, forKey: Self.undoSlotKey)
    }

    store.set(Array(done), forKey: Self.optimisticDoneIdsKey)
    store.set(nextIndex, forKey: Self.deckIndexKey)
    store.set(false, forKey: Self.isFlippedKey)
    store.removeObject(forKey: Self.pendingAgainRevealIdKey)
  }

  func undoLastGrade() {
    guard let slot = undoSlot else { return }
    let store = defaults
    var done = optimisticDoneIds
    done.remove(slot.wordId)

    var events = loadPendingEvents()
    events.removeAll { $0.eventId == slot.eventId }
    savePendingEvents(events)

    store.set(Array(done), forKey: Self.optimisticDoneIdsKey)
    store.set(max(slot.prevIndex, 0), forKey: Self.deckIndexKey)
    store.set(false, forKey: Self.isFlippedKey)
    store.removeObject(forKey: Self.pendingAgainRevealIdKey)
    store.removeObject(forKey: Self.undoSlotKey)
  }

  func masterCurrentSpotlightWord() {
    let snapshot = loadSnapshot()
    let items = activeSpotlight(from: snapshot)
    guard !items.isEmpty else { return }
    let timeSlot = Int(Date().timeIntervalSince1970 / 1800)
    let idx = ((timeSlot + spotlightManualOffset) % items.count + items.count) % items.count
    let item = items[idx]
    let key = item.id.isEmpty ? item.word : item.id

    appendJournalEvent(
      eventId: UUID().uuidString,
      wordId: item.id,
      word: item.word,
      outcome: "mastered"
    )

    var done = optimisticDoneIds
    done.insert(key)
    defaults.set(Array(done), forKey: Self.optimisticDoneIdsKey)
  }

  private func loadPendingEvents() -> [WidgetSrsJournalEvent] {
    guard let raw = defaults.string(forKey: Self.pendingJournalKey),
          let data = raw.data(using: .utf8),
          let decoded = try? JSONDecoder().decode([WidgetSrsJournalEvent].self, from: data)
    else {
      return []
    }
    return decoded
  }

  private func savePendingEvents(_ events: [WidgetSrsJournalEvent]) {
    if let data = try? JSONEncoder().encode(events),
       let raw = String(data: data, encoding: .utf8) {
      defaults.set(raw, forKey: Self.pendingJournalKey)
    }
  }

  private func appendJournalEvent(eventId: String, wordId: String, word: String, outcome: String) {
    var events = loadPendingEvents()
    if events.count >= Self.maxJournalEvents {
      events = Array(events.suffix(Self.maxJournalEvents - 1))
    }
    events.append(
      WidgetSrsJournalEvent(
        eventId: eventId,
        wordId: wordId,
        word: word,
        outcome: outcome,
        actedAtEpochMs: Int64(Date().timeIntervalSince1970 * 1000.0)
      )
    )
    savePendingEvents(events)
  }
}

struct In4UpWidgetEntry: TimelineEntry {
  let date: Date
  let snapshot: WidgetSnapshot
  let activeDeck: [WidgetFlashcardItem]
  let activeSpotlight: [WidgetSpotlightItem]
  let currentCardIndex: Int
  let isCardFlipped: Bool
  let pendingAgainRevealId: String?
  let hasUndo: Bool
  let optimisticDoneCount: Int
  let spotlightSlotIndex: Int

  var activeCard: WidgetFlashcardItem? {
    guard !activeDeck.isEmpty else { return nil }
    let idx = min(max(currentCardIndex, 0), activeDeck.count - 1)
    return activeDeck[idx]
  }

  var isPendingAgainRevealForActiveCard: Bool {
    guard let card = activeCard, let pending = pendingAgainRevealId else { return false }
    let key = card.id.isEmpty ? card.word : card.id
    return pending == key
  }

  var activeSpotlightItem: WidgetSpotlightItem? {
    guard !activeSpotlight.isEmpty else { return nil }
    let idx = ((spotlightSlotIndex % activeSpotlight.count) + activeSpotlight.count) % activeSpotlight.count
    return activeSpotlight[idx]
  }

  var effectiveDueCount: Int {
    max(snapshot.srs.totalDueCount - optimisticDoneCount, 0)
  }

  var effectiveDueBadge: String {
    if optimisticDoneCount <= 0 {
      return snapshot.labels.dueCountBadge
    }
    let remaining = effectiveDueCount
    if remaining <= 0 {
      return snapshot.labels.allDoneBadge
    }
    return "\(remaining) \(snapshot.labels.dueUnitLabel)"
  }

  static var placeholderEntry: In4UpWidgetEntry {
    let snap = WidgetSnapshot.placeholder
    return In4UpWidgetEntry(
      date: Date(),
      snapshot: snap,
      activeDeck: snap.srs.deck,
      activeSpotlight: snap.spotlight,
      currentCardIndex: 0,
      isCardFlipped: true,
      pendingAgainRevealId: nil,
      hasUndo: false,
      optimisticDoneCount: 0,
      spotlightSlotIndex: 0
    )
  }
}

struct In4UpTimelineProvider: TimelineProvider {
  func placeholder(in context: Context) -> In4UpWidgetEntry {
    .placeholderEntry
  }

  func getSnapshot(in context: Context, completion: @escaping (In4UpWidgetEntry) -> Void) {
    if context.isPreview {
      completion(.placeholderEntry)
      return
    }
    completion(loadEntry(at: Date(), slotOffset: 0))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<In4UpWidgetEntry>) -> Void) {
    let now = Date()
    // Pre-schedule 24 timeline entries spaced every 30 minutes (12 hours total) so
    // Word Spotlight & Quick Bar ambient vocabulary rotate automatically at 0% CPU cost.
    var entries: [In4UpWidgetEntry] = []
    for step in 0..<24 {
      let entryDate = now.addingTimeInterval(TimeInterval(step * 1800))
      entries.append(loadEntry(at: entryDate, slotOffset: step))
    }
    let nextReload = now.addingTimeInterval(TimeInterval(24 * 1800))
    completion(Timeline(entries: entries, policy: .after(nextReload)))
  }

  private func loadEntry(at date: Date, slotOffset: Int) -> In4UpWidgetEntry {
    let store = In4UpWidgetStore.shared
    let snapshot = store.loadSnapshot()
    let deck = store.activeDeck(from: snapshot)
    let spotlight = store.activeSpotlight(from: snapshot)
    let index = store.currentDeckIndex(deckCount: deck.count)
    let baseSlot = Int(date.timeIntervalSince1970 / 1800) + store.spotlightManualOffset + slotOffset
    return In4UpWidgetEntry(
      date: date,
      snapshot: snapshot,
      activeDeck: deck,
      activeSpotlight: spotlight,
      currentCardIndex: index,
      isCardFlipped: store.isFlipped,
      pendingAgainRevealId: store.pendingAgainRevealId,
      hasUndo: store.undoSlot != nil,
      optimisticDoneCount: store.optimisticDoneIds.count,
      spotlightSlotIndex: baseSlot
    )
  }
}
