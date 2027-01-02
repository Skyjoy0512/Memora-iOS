import AppIntents
import SwiftUI
import WidgetKit

@main
struct MemoraWatchWidgets: WidgetBundle {
  var body: some Widget {
    MemoraRecordComplication()
    MemoraRecordControl()
  }
}

struct MemoraComplicationEntry: TimelineEntry {
  let date: Date
}

struct MemoraComplicationProvider: TimelineProvider {
  func placeholder(in context: Context) -> MemoraComplicationEntry {
    MemoraComplicationEntry(date: Date())
  }

  func getSnapshot(in context: Context, completion: @escaping (MemoraComplicationEntry) -> Void) {
    completion(MemoraComplicationEntry(date: Date()))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<MemoraComplicationEntry>) -> Void) {
    completion(Timeline(entries: [MemoraComplicationEntry(date: Date())], policy: .never))
  }
}

/// The round Memora mark on the watch face. Tapping it opens the app with the
/// quick-record URL, which starts recording once the app is on screen.
struct MemoraRecordComplication: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "MemoraRecordComplication", provider: MemoraComplicationProvider()) { _ in
      MemoraComplicationView()
        .containerBackground(for: .widget) { Color.black }
        .widgetURL(WatchQuickEntry.url)
    }
    .configurationDisplayName("Memora")
    .description("押すとMemoraが開き、録音を始めます。")
    .supportedFamilies([.accessoryCircular])
  }
}

struct MemoraComplicationView: View {
  var body: some View {
    ZStack {
      Circle()
        .fill(Color(red: 0x35 / 255, green: 0x35 / 255, blue: 0x35 / 255))
      VStack(spacing: 4) {
        MemoraSymbol(width: 46, style: .white, variant: .compact)
        Circle()
          .fill(Color(red: 0xD9 / 255, green: 0x50 / 255, blue: 0x3C / 255))
          .frame(width: 8, height: 8)
      }
    }
  }
}

/// Control Center, Smart Stack and Action Button entry point. It opens the
/// same quick-record URL so recording always begins while the app is visible.
struct MemoraRecordControl: ControlWidget {
  var body: some ControlWidgetConfiguration {
    StaticControlConfiguration(kind: "app.bitrig.new.811eee03-bad9-4f5e-9d1d-d2820c1e93b4.watchkitapp.record") {
      ControlWidgetButton(action: OpenURLIntent(WatchQuickEntry.url)) {
        Label("録音", systemImage: "mic.fill")
      }
    }
    .displayName("Memoraで録音")
    .description("Memoraを開いて録音を始めます。")
  }
}
