import SwiftUI
import WidgetKit

struct MemoraAskAIWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: MemoraAppIdentity.askAIWidgetKind, provider: AskAIWidgetProvider()) { _ in
      AskAIWidgetContent().containerBackground(for: .widget) { MemoraWidgetBrand.background }
        .widgetURL(MemoraAppLink.askAI.url)
    }
    .configurationDisplayName("Ask AI")
    .description("Memoraの会話を開き、すぐに質問します。")
    .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
  }
}

private struct AskAIWidgetContent: View {
  @Environment(\.widgetFamily) private var family
  var body: some View {
    if family == .accessoryCircular {
      Image(icon: .chatBubble, size: 22).accessibilityLabel("Ask AIを開く")
    } else if family == .accessoryInline {
      Label("Ask AI", icon: .chatBubble)
    } else {
      VStack(alignment: .leading, spacing: 0) {
        MemoraWidgetMark(width: family == .accessoryRectangular ? 18 : 48)
        Spacer(minLength: 0)
        Text("Ask AI")
          .font(MemoraWidgetInk.heading)
        if family != .accessoryRectangular {
          Text("Memoraに話しかける")
            .font(.caption)
            .foregroundStyle(MemoraWidgetInk.secondaryText)
        }
      }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
  }
}

private struct AskAIWidgetEntry: TimelineEntry { var date: Date }
private struct AskAIWidgetProvider: TimelineProvider {
  func placeholder(in context: Context) -> AskAIWidgetEntry { .init(date: .now) }
  func getSnapshot(in context: Context, completion: @escaping (AskAIWidgetEntry) -> Void) { completion(.init(date: .now)) }
  func getTimeline(in context: Context, completion: @escaping (Timeline<AskAIWidgetEntry>) -> Void) {
    completion(Timeline(entries: [.init(date: .now)], policy: .never))
  }
}
