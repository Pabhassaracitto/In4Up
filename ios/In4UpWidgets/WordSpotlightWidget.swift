import AppIntents
import SwiftUI
import WidgetKit

// MARK: - PLAN-054 · ADR-0048 — #5 Word Spotlight Widget (`in4up_word_spotlight`)
//
// Ambient zero-tap vocabulary billboard for Home Screen, Lock Screen, and StandBy:
// - Rotates priority saved words every 30 minutes at 0% background CPU cost
// - Displays word + /IPA/ + crisp meaning immediately (no tap required to read)
// - Tap card -> open exact word in In4Up Dictionary
// - iOS 17+ interactive buttons: [Next word] and [Mastered]

struct In4UpWordSpotlightWidgetView: View {
  let entry: In4UpWidgetEntry
  @Environment(\.widgetFamily) private var family

  private var fallbackDictURL: URL {
    In4UpWidgetTheme.safeURL("in4up://action/dict_search?autofocus=1&src=ios_spotlight")
  }

  private func itemURL(_ item: WidgetSpotlightItem?) -> URL {
    guard let item = item else { return fallbackDictURL }
    return In4UpWidgetTheme.safeURL(item.deepLink)
  }

  private func reasonAccent(_ reason: String) -> Color {
    switch reason {
    case "lapse":
      return In4UpWidgetTheme.amber
    case "fresh":
      return In4UpWidgetTheme.emerald
    default:
      return In4UpWidgetTheme.cyan
    }
  }

  private func reasonIcon(_ reason: String) -> String {
    switch reason {
    case "lapse":
      return "flame.fill"
    case "fresh":
      return "sparkles"
    default:
      return "Drop.fill".lowercased() == "drop.fill" ? "diamond.fill" : "sparkles"
    }
  }

  var body: some View {
    Group {
      if #available(iOSApplicationExtension 16.0, *) {
        if family == .accessoryRectangular {
          accessoryRectangularView
        } else if family == .systemSmall {
          smallView
        } else {
          mediumView
        }
      } else {
        if family == .systemSmall {
          smallView
        } else {
          mediumView
        }
      }
    }
    .in4upWidgetBackground()
  }

  private var smallView: some View {
    let labels = entry.snapshot.labels
    let item = entry.activeSpotlightItem
    return VStack(alignment: .leading, spacing: 5) {
      if let item = item {
        let tint = reasonAccent(item.reason)
        HStack(spacing: 4) {
          Image(systemName: reasonIcon(item.reason))
            .font(.system(size: 9.5, weight: .bold))
            .foregroundColor(tint)
          Text(item.reasonLabel.isEmpty ? labels.spotlightHeader : item.reasonLabel)
            .font(.system(size: 9.5, weight: .bold))
            .foregroundColor(tint)
            .lineLimit(1)
          Spacer(minLength: 2)
          Text("x\(item.encounters)")
            .font(.system(size: 9.5, weight: .semibold))
            .foregroundColor(.white.opacity(0.55))
        }

        Spacer(minLength: 0)

        Text(item.word)
          .font(.system(size: 18, weight: .bold))
          .foregroundColor(.white)
          .lineLimit(1)
          .minimumScaleFactor(0.75)

        if !item.ipa.isEmpty {
          Text(item.ipa.hasPrefix("/") ? item.ipa : "/\(item.ipa)/")
            .font(.system(size: 10.5, weight: .regular))
            .foregroundColor(.white.opacity(0.62))
            .lineLimit(1)
        }

        Text(item.meaning)
          .font(.system(size: 12, weight: .medium))
          .foregroundColor(.white.opacity(0.90))
          .lineLimit(2)

        Spacer(minLength: 0)

        if #available(iOSApplicationExtension 17.0, *) {
          HStack(spacing: 6) {
            Button(intent: NextSpotlightWordIntent()) {
              Image(systemName: "arrow.triangle.2.circlepath")
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(.white.opacity(0.88))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4.5)
                .background(In4UpWidgetTheme.cardSurface)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)

            Button(intent: MasterSpotlightWordIntent()) {
              Image(systemName: "checkmark")
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(In4UpWidgetTheme.emerald)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4.5)
                .background(In4UpWidgetTheme.emerald.opacity(0.18))
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)
          }
        }
      } else {
        Text(labels.spotlightHeader)
          .font(.system(size: 10, weight: .bold))
          .foregroundColor(In4UpWidgetTheme.cyan)
          .lineLimit(1)
        Spacer(minLength: 0)
        Text(labels.spotlightEmptyHint)
          .font(.system(size: 11.5, weight: .medium))
          .foregroundColor(.white.opacity(0.78))
          .lineLimit(4)
        Spacer(minLength: 0)
      }
    }
    .padding(12)
    .widgetURL(itemURL(item))
  }

  private var mediumView: some View {
    let labels = entry.snapshot.labels
    let item = entry.activeSpotlightItem
    return VStack(alignment: .leading, spacing: 6) {
      if let item = item {
        let tint = reasonAccent(item.reason)
        HStack(spacing: 6) {
          HStack(spacing: 4) {
            Image(systemName: reasonIcon(item.reason))
              .font(.system(size: 10, weight: .bold))
            Text(item.reasonLabel.isEmpty ? labels.spotlightHeader : item.reasonLabel)
              .font(.system(size: 10, weight: .bold))
              .lineLimit(1)
          }
          .foregroundColor(tint)
          .padding(.horizontal, 8)
          .padding(.vertical, 3)
          .background(tint.opacity(0.16))
          .clipShape(Capsule())

          Spacer(minLength: 4)

          Text("x\(item.encounters)")
            .font(.system(size: 10.5, weight: .semibold))
            .foregroundColor(.white.opacity(0.60))
        }

        Link(destination: itemURL(item)) {
          VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
              Text(item.word)
                .font(.system(size: 21, weight: .bold))
                .foregroundColor(.white)
                .lineLimit(1)
              if !item.ipa.isEmpty {
                Text(item.ipa.hasPrefix("/") ? item.ipa : "/\(item.ipa)/")
                  .font(.system(size: 12, weight: .regular))
                  .foregroundColor(.white.opacity(0.62))
                  .lineLimit(1)
              }
              Spacer(minLength: 0)
            }

            Text(item.meaning)
              .font(.system(size: 13, weight: .semibold))
              .foregroundColor(.white.opacity(0.92))
              .lineLimit(2)

            if !item.example.isEmpty {
              Text(item.example)
                .font(.system(size: 11, weight: .regular))
                .foregroundColor(.white.opacity(0.60))
                .lineLimit(1)
            }
          }
        }

        Spacer(minLength: 0)

        if #available(iOSApplicationExtension 17.0, *) {
          HStack(spacing: 8) {
            Button(intent: NextSpotlightWordIntent()) {
              HStack(spacing: 4) {
                Image(systemName: "arrow.triangle.2.circlepath")
                  .font(.system(size: 10, weight: .bold))
                Text(labels.spotlightNextLabel)
                  .font(.system(size: 11, weight: .bold))
                  .lineLimit(1)
              }
              .foregroundColor(.white.opacity(0.90))
              .frame(maxWidth: .infinity)
              .padding(.vertical, 5.5)
              .background(In4UpWidgetTheme.cardSurface)
              .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(.plain)

            Button(intent: MasterSpotlightWordIntent()) {
              HStack(spacing: 4) {
                Image(systemName: "checkmark")
                  .font(.system(size: 10, weight: .bold))
                Text(labels.rateMasteredLabel)
                  .font(.system(size: 11, weight: .bold))
                  .lineLimit(1)
              }
              .foregroundColor(In4UpWidgetTheme.emerald)
              .frame(maxWidth: .infinity)
              .padding(.vertical, 5.5)
              .background(In4UpWidgetTheme.emerald.opacity(0.16))
              .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                  .stroke(In4UpWidgetTheme.emerald.opacity(0.42), lineWidth: 1)
              )
              .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(.plain)
          }
        }
      } else {
        Text(labels.spotlightHeader)
          .font(.system(size: 10.5, weight: .bold))
          .foregroundColor(In4UpWidgetTheme.cyan)
        Spacer(minLength: 0)
        Text(labels.spotlightEmptyHint)
          .font(.system(size: 12.5, weight: .medium))
          .foregroundColor(.white.opacity(0.80))
          .lineLimit(2)
        Spacer(minLength: 0)
      }
    }
    .padding(12)
    .widgetURL(itemURL(item))
  }

  @available(iOSApplicationExtension 16.0, *)
  private var accessoryRectangularView: some View {
    let labels = entry.snapshot.labels
    return VStack(alignment: .leading, spacing: 2) {
      if let item = entry.activeSpotlightItem {
        HStack(spacing: 5) {
          Image(systemName: "sparkles")
            .font(.system(size: 10, weight: .bold))
          Text(item.word)
            .font(.system(size: 13.5, weight: .bold))
            .lineLimit(1)
          if !item.ipa.isEmpty {
            Text(item.ipa)
              .font(.system(size: 10))
              .opacity(0.75)
              .lineLimit(1)
          }
        }
        Text(item.meaning)
          .font(.system(size: 11.5, weight: .medium))
          .lineLimit(2)
      } else {
        Text(labels.spotlightHeader)
          .font(.system(size: 11, weight: .bold))
          .lineLimit(1)
        Text(labels.spotlightEmptyHint)
          .font(.system(size: 11))
          .lineLimit(2)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .widgetURL(itemURL(entry.activeSpotlightItem))
  }
}

struct In4UpWordSpotlightWidget: Widget {
  static let widgetKind = "in4up_word_spotlight"

  private static var families: [WidgetFamily] {
    if #available(iOSApplicationExtension 16.0, *) {
      return [.systemSmall, .systemMedium, .accessoryRectangular]
    }
    return [.systemSmall, .systemMedium]
  }

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: Self.widgetKind, provider: In4UpTimelineProvider()) { entry in
      In4UpWordSpotlightWidgetView(entry: entry)
    }
    .configurationDisplayName("Word Spotlight")
    .description("Ambient vocabulary billboard that rotates saved words with instant meanings.")
    .supportedFamilies(Self.families)
  }
}
