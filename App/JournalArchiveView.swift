import SwiftUI

/// The journal's stored entries, kept readable after the journal left the main
/// tabs. It lists what was already saved; it does not create new entries or
/// collect location, health or calendar data.
struct JournalArchiveView: View {
  @Environment(MemoraModel.self) private var model
  @State private var openEntry: LifeLogEntry?

  var body: some View {
    List {
      Section {
        Text("これまでに保存した記録です。新しい日記の作成と自動記録は終了しています。記録は削除されず、バックアップにも含まれます。")
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textSecondary)
      }

      if model.lifeLogEntries.isEmpty {
        MemoraEmptyState(
          illustration: .shelf,
          title: "保管された記録はありません",
          message: "以前のジャーナルは、ここに残っています。",
          verticalPadding: 0
        )
        .listRowInsets(EdgeInsets(top: MemoraSpacing.xs, leading: 0,
                                  bottom: MemoraSpacing.xs, trailing: 0))
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
      } else {
        ForEach(model.newestLifeLogEntries) { entry in
          Button {
            openEntry = entry
          } label: {
            HStack(alignment: .top, spacing: MemoraSpacing.md) {
              VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
                Text(entry.occurredAt.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).locale(Locale(identifier: "ja_JP"))))
                  .font(MemoraTypography.metadata)
                  .foregroundStyle(MemoraPalette.textSecondary)
                Text(entry.title)
                  .font(MemoraTypography.body.weight(.medium))
                  .foregroundStyle(MemoraPalette.textPrimary)
                  .lineLimit(2)
                if !entry.summary.isEmpty {
                  Text(entry.summary)
                    .font(MemoraTypography.secondary)
                    .foregroundStyle(MemoraPalette.textSecondary)
                    .lineLimit(2)
                }
              }
              .frame(maxWidth: .infinity, alignment: .leading)
              MemoraDisclosureArrow()
            }
            .padding(.vertical, MemoraSpacing.xs)
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .accessibilityElement(children: .combine)
          .accessibilityHint("記録を開きます")
        }
      }
    }
    .navigationTitle("ジャーナル（保管）")
    .navigationBarTitleDisplayMode(.inline)
    .memoraBackButton()
    .sheet(item: $openEntry) { entry in
      LifeLogEntryDetailView(entryID: entry.id)
    }
  }
}
