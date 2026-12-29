import SwiftUI

/// Every stored journal entry, newest first. It only lists what was saved.
struct JournalArchiveView: View {
  @Environment(MemoraModel.self) private var model
  @State private var openEntry: LifeLogEntry?

  var body: some View {
    List {
      Section {
        Text("これまでに残した記録を、新しい順に並べています。バックアップにも含まれます。")
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textSecondary)
      }

      if model.lifeLogEntries.isEmpty {
        MemoraEmptyState(
          illustration: .shelf,
          title: "保管された記録はありません",
          message: "ジャーナルに書いたものが、ここに並びます。",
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
