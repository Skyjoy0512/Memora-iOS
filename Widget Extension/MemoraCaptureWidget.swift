import SwiftUI
import WidgetKit

struct MemoraCaptureWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: MemoraAppIdentity.captureWidgetKind, provider: MemoraTimelineProvider()) { entry in
      MemoraWidgetView(entry: entry)
        .containerBackground(for: .widget) {
          MemoraWidgetToneFill(tone: .tsuchi)
        }
    }
    .configurationDisplayName("クイック記録")
    .description("Memoraを開いて、すぐに会話を記録します。")
    .supportedFamilies([.systemSmall, .systemMedium])
  }
}

private struct MemoraWidgetView: View {
  @Environment(\.widgetFamily) private var family
  @Environment(\.colorScheme) private var colorScheme
  var entry: MemoraTimelineEntry

  var body: some View {
    Link(destination: URL(string: "memora://capture")!) {
      MemoraWidgetToneCard(tone: .tsuchi, title: "録音",
                           detail: family == .systemMedium ? "タップすると、すぐ始まります" : "") {
        MemoraWidgetVoiceLine(tone: MemoraTone.tsuchi.ink(isDark: colorScheme == .dark))
          .frame(width: 120)
      }
    }
    .accessibilityLabel("録音を始める")
  }
}

private struct MemoraTimelineEntry: TimelineEntry {
  var date: Date
}

private struct MemoraTimelineProvider: TimelineProvider {
  func placeholder(in context: Context) -> MemoraTimelineEntry {
    MemoraTimelineEntry(date: .now)
  }

  func getSnapshot(in context: Context, completion: @escaping (MemoraTimelineEntry) -> Void) {
    completion(MemoraTimelineEntry(date: .now))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<MemoraTimelineEntry>) -> Void) {
    let entry = MemoraTimelineEntry(date: .now)
    completion(Timeline(entries: [entry], policy: .after(.now.addingTimeInterval(60 * 60))))
  }
}
