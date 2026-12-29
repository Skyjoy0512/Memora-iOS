import AppIntents
import SwiftUI
import WidgetKit

struct MemoraProjectWidget: Widget {
  var body: some WidgetConfiguration {
    AppIntentConfiguration(kind: MemoraAppIdentity.projectWidgetKind, intent: MemoraProjectWidgetConfiguration.self, provider: ProjectWidgetProvider()) { entry in
      Group {
        if let project = entry.project {
          MemoraWidgetToneCard(tone: entry.tone, title: project.name, detail: detail(project)) {
            MemoraFolderGlyph(symbol: project.symbol ?? "folder.folder", size: 42)
          }
          .privacySensitive()
        } else {
          MemoraWidgetToneCard(
            tone: .suna, title: "フォルダ",
            detail: MemoraWidgetSnapshotStore.fileURL == nil
              ? "このバージョンでは\nまだ表示できません" : "長く押して\nフォルダを選ぶ"
          ) {
            MemoraFolderGlyph(symbol: "folder.folder", size: 42)
          }
        }
      }
      .containerBackground(for: .widget) { MemoraWidgetToneFill(tone: entry.tone) }
      .widgetURL(entry.project.map { MemoraAppLink.project($0.id).url } ?? MemoraAppLink.projects.url)
    }
    .configurationDisplayName("フォルダ")
    .description("共有を許可したフォルダのタスクと最近の記録を確認します。")
    .supportedFamilies([.systemSmall, .systemMedium])
  }

  private func detail(_ project: MemoraWidgetSnapshot.Project) -> String {
    var lines = ["タスク \(project.openTaskCount)件"]
    if let date = project.lastRecordAt {
      lines.append(date.formatted(Date.FormatStyle().month(.defaultDigits).day()
        .locale(Locale(identifier: "ja_JP"))))
    }
    return lines.joined(separator: "\n")
  }
}

private struct ProjectWidgetEntry: TimelineEntry {
  var date: Date
  var project: MemoraWidgetSnapshot.Project?
  var tone: MemoraTone { project?.tone.flatMap(MemoraTone.init(rawValue:)) ?? .suna }
}
private struct ProjectWidgetProvider: AppIntentTimelineProvider {
  func placeholder(in context: Context) -> ProjectWidgetEntry { .init(date: .now) }
  func snapshot(for configuration: MemoraProjectWidgetConfiguration, in context: Context) async -> ProjectWidgetEntry {
    .init(date: .now, project: MemoraWidgetSnapshotStore.read()?.projects.first { $0.id == configuration.project?.id })
  }
  func timeline(for configuration: MemoraProjectWidgetConfiguration, in context: Context) async -> Timeline<ProjectWidgetEntry> {
    Timeline(entries: [await snapshot(for: configuration, in: context)], policy: .after(.now.addingTimeInterval(15 * 60)))
  }
}
