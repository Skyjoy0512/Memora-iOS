import SwiftUI
import WidgetKit

struct MemoraTodayWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: MemoraAppIdentity.todayWidgetKind, provider: TodayWidgetProvider()) { entry in
      TodayWidgetContent(entry: entry).containerBackground(for: .widget) { MemoraWidgetToneFill(tone: .suna) }
        .widgetURL(MemoraAppLink.tasks.url)
    }
    .configurationDisplayName("今日のMemora")
    .description("共有を許可した件数と次の予定の時刻を確認します。")
    .supportedFamilies([.systemSmall, .systemMedium])
  }
}

private struct TodayWidgetContent: View {
  @Environment(\.widgetFamily) private var family
  @Environment(\.colorScheme) private var colorScheme
  var entry: TodayWidgetEntry

  /// Today is sand on every surface, like the Today card in the task list.
  private var ink: MemoraToneInk { MemoraTone.suna.ink(isDark: colorScheme == .dark) }

  var body: some View {
    let dateText = entry.date
      .formatted(Date.FormatStyle().month().day().weekday().locale(Locale(identifier: "ja_JP")))
      .replacingOccurrences(of: "(", with: " ")
      .replacingOccurrences(of: ")", with: "")
    VStack(alignment: .leading, spacing: 0) {
      HStack(alignment: .top, spacing: 6) {
        Text(dateText)
          .font(.caption)
          .foregroundStyle(ink.sub)
        Spacer(minLength: 0)
        MemoraWidgetMark(width: 24, tint: ink.text)
      }
      if let snapshot = entry.snapshot {
        Spacer(minLength: 0)
        if family == .systemMedium {
          HStack(alignment: .bottom, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
              Text("未完了タスク")
                .font(MemoraWidgetInk.heading)
              Text(snapshot.openTaskCount, format: .number)
                .font(MemoraWidgetInk.count.weight(.medium))
                .privacySensitive()
            }
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 2) {
              Text("今日の記録 \(snapshot.recordCount)件")
              if let next = snapshot.nextEventAt, next > entry.date {
                Text("次の予定 \(next.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(Locale(identifier: "ja_JP"))))")
              }
            }
            .font(.caption)
            .foregroundStyle(ink.sub)
            .privacySensitive()
          }
        } else {
          Text("未完了タスク")
            .font(MemoraWidgetInk.heading)
          Text(snapshot.openTaskCount, format: .number)
            .font(MemoraWidgetInk.count.weight(.medium))
            .privacySensitive()
        }
      } else {
        Spacer(minLength: 0)
        Text("今日のMemora")
          .font(MemoraWidgetInk.heading)
        Text(MemoraWidgetSnapshotStore.fileURL == nil ? "このバージョンではまだ表示できません" : "アプリで最新の状態を確認")
          .font(.caption)
          .foregroundStyle(ink.sub)
      }
    }
    .foregroundStyle(ink.text)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
  }
}

private struct TodayWidgetEntry: TimelineEntry { var date: Date; var snapshot: MemoraWidgetSnapshot? }
private struct TodayWidgetProvider: TimelineProvider {
  func placeholder(in context: Context) -> TodayWidgetEntry { .init(date: .now) }
  func getSnapshot(in context: Context, completion: @escaping (TodayWidgetEntry) -> Void) { completion(.init(date: .now, snapshot: MemoraWidgetSnapshotStore.read())) }
  func getTimeline(in context: Context, completion: @escaping (Timeline<TodayWidgetEntry>) -> Void) {
    completion(Timeline(entries: [.init(date: .now, snapshot: MemoraWidgetSnapshotStore.read())], policy: .after(.now.addingTimeInterval(15 * 60))))
  }
}
