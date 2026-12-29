import AppIntents
import SwiftUI
import WidgetKit

struct MemoraProjectWidget: Widget {
  var body: some WidgetConfiguration {
    AppIntentConfiguration(kind: MemoraAppIdentity.projectWidgetKind, intent: MemoraProjectWidgetConfiguration.self, provider: ProjectWidgetProvider()) { entry in
      VStack(alignment: .leading, spacing: 0) {
        HStack(alignment: .top, spacing: 6) {
          Image(icon: .folder, size: 20)
            .foregroundStyle(MemoraWidgetBrand.ink)
          Spacer(minLength: 0)
          MemoraWidgetMark(width: 24)
        }
        Spacer(minLength: 0)
        if let project = entry.project {
          Text(project.name)
            .font(MemoraWidgetInk.heading)
            .lineLimit(2)
            .privacySensitive()
          Text("未完了タスク \(project.openTaskCount)件")
            .font(.subheadline)
            .foregroundStyle(MemoraWidgetInk.secondaryText)
            .privacySensitive()
          if let date = project.lastRecordAt {
            Text("最近の記録 \(date.formatted(Date.FormatStyle().month().day().locale(Locale(identifier: "ja_JP"))))")
              .font(.caption)
              .foregroundStyle(MemoraWidgetInk.secondaryText)
              .privacySensitive()
          }
        } else {
          Text("フォルダ")
            .font(MemoraWidgetInk.heading)
          Text(MemoraWidgetSnapshotStore.fileURL == nil ? "このバージョンではまだ表示できません" : "ウィジェットを編集してフォルダを選択")
            .font(.caption)
            .foregroundStyle(MemoraWidgetInk.secondaryText)
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
      .containerBackground(for: .widget) { MemoraWidgetBrand.background }
      .widgetURL(entry.project.map { MemoraAppLink.project($0.id).url } ?? MemoraAppLink.projects.url)
    }
    .configurationDisplayName("フォルダ")
    .description("共有を許可したフォルダのタスクと最近の記録を確認します。")
    .supportedFamilies([.systemSmall, .systemMedium])
  }
}

private struct ProjectWidgetEntry: TimelineEntry { var date: Date; var project: MemoraWidgetSnapshot.Project? }
private struct ProjectWidgetProvider: AppIntentTimelineProvider {
  func placeholder(in context: Context) -> ProjectWidgetEntry { .init(date: .now) }
  func snapshot(for configuration: MemoraProjectWidgetConfiguration, in context: Context) async -> ProjectWidgetEntry {
    .init(date: .now, project: MemoraWidgetSnapshotStore.read()?.projects.first { $0.id == configuration.project?.id })
  }
  func timeline(for configuration: MemoraProjectWidgetConfiguration, in context: Context) async -> Timeline<ProjectWidgetEntry> {
    Timeline(entries: [await snapshot(for: configuration, in: context)], policy: .after(.now.addingTimeInterval(15 * 60)))
  }
}
