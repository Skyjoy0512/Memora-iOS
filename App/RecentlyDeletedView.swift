import SwiftUI

/// Records that were deleted and can still be brought back, for 30 days.
struct RecentlyDeletedView: View {
  @Environment(MemoraModel.self) private var model
  var isSheetRoot = false
  @State private var pendingDeletion: TrashedRecord?
  @State private var pendingEntryDeletion: TrashedLifeLogEntry?

  private static let deletedFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "ja_JP")
    formatter.dateFormat = "M/d(E) H:mm"
    return formatter
  }()

  var body: some View {
    List {
      if model.trashedRecords.isEmpty && model.trashedLifeLogEntries.isEmpty {
        MemoraEmptyState(
          illustration: .trash,
          title: "最近削除した項目はありません",
          message: "削除した記録は30日間ここに残り、いつでも元に戻せます。"
        )
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
      }

      if !model.trashedLifeLogEntries.isEmpty {
        Section {
          ForEach(model.trashedLifeLogEntries) { record in
            entryRow(record)
              .listRowBackground(Color.clear)
              .listRowSeparatorTint(MemoraPalette.border)
              .swipeActions(edge: .trailing) {
                Button(role: .destructive) {
                  pendingEntryDeletion = record
                } label: {
                  Label("完全に削除", icon: .trashSlash)
                }
              }
              .swipeActions(edge: .leading) {
                Button {
                  withAnimation {
                    _ = model.restoreTrashedLifeLogEntry(record.id)
                  }
                } label: {
                  Label("復元", icon: .arrowUturnBackward)
                }
                .tint(MemoraPalette.swipeAction)
              }
          }
        } header: {
          SettingsSectionTitle("ジャーナル")
        }
      }

      if !model.trashedRecords.isEmpty {
        ForEach(model.trashedRecords) { record in
          row(record)
            .listRowBackground(Color.clear)
            .listRowSeparatorTint(MemoraPalette.border)
            .swipeActions(edge: .trailing) {
              Button(role: .destructive) {
                pendingDeletion = record
              } label: {
                Label("完全に削除", icon: .trashSlash)
              }
            }
            .swipeActions(edge: .leading) {
              Button {
                withAnimation {
                  _ = model.restoreTrashedRecord(record.id)
                }
              } label: {
                Label("復元", icon: .arrowUturnBackward)
              }
              .tint(MemoraPalette.swipeAction)
            }
        }
      }
    }
    .listStyle(.plain)
    .scrollContentBackground(.hidden)
    .background(MemoraPalette.background)
    .environment(\.defaultMinListRowHeight, MemoraSpacing.rowMinHeight)
    .navigationTitle("最近削除した項目")
    .navigationBarTitleDisplayMode(.inline)
    .memoraBackButton(!isSheetRoot)
    .memoraScreenEntrance()
    .confirmationDialog(
      "完全に削除しますか？",
      isPresented: deletionBinding,
      titleVisibility: .visible,
      presenting: pendingDeletion
    ) { record in
      Button("完全に削除", role: .destructive) {
        model.permanentlyDeleteTrashedRecord(record.id)
      }
      Button("やめる", role: .cancel) {}
    } message: { record in
      Text("「\(record.meeting.displayTitle)」を音声を含めて削除します。元に戻せません。")
    }
    .confirmationDialog(
      "完全に削除しますか？",
      isPresented: entryDeletionBinding,
      titleVisibility: .visible,
      presenting: pendingEntryDeletion
    ) { record in
      Button("完全に削除", role: .destructive) {
        model.permanentlyDeleteTrashedLifeLogEntry(record.id)
      }
      Button("やめる", role: .cancel) {}
    } message: { record in
      Text("「\(record.entry.title)」を写真を含めて削除します。元に戻せません。")
    }
  }

  private func row(_ record: TrashedRecord) -> some View {
    let days = record.daysRemaining()
    return HStack(alignment: .center, spacing: MemoraSpacing.md) {
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text(record.meeting.displayTitle)
          .font(MemoraTypography.rowTitle)
          .foregroundStyle(MemoraPalette.textPrimary)
          .fixedSize(horizontal: false, vertical: true)
        Text("\(Self.deletedFormatter.string(from: record.deletedAt)) に削除")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
      }
      Spacer(minLength: MemoraSpacing.sm)
      HStack(spacing: MemoraSpacing.sm) {
        Text("残り\(days)日")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraDaysRing.isUrgent(days) ? MemoraPalette.danger : MemoraPalette.textSecondary)
        MemoraDaysRing(remaining: days, total: Int(TrashedRecord.lifetime / 86400), size: 28)
      }
    }
    .padding(.vertical, MemoraSpacing.xs)
    .accessibilityElement(children: .combine)
    .accessibilityLabel("\(record.meeting.displayTitle)、\(Self.deletedFormatter.string(from: record.deletedAt)) に削除、残り\(days)日")
    .contextMenu {
      Button("復元", icon: .arrowUturnBackward) { _ = model.restoreTrashedRecord(record.id) }
      Button("完全に削除", icon: .trashSlash, role: .destructive) { pendingDeletion = record }
    }
    .accessibilityAction(named: "復元") { _ = model.restoreTrashedRecord(record.id) }
    .accessibilityAction(named: "完全に削除") { pendingDeletion = record }
    .memoraEnter()
  }

  private var deletionBinding: Binding<Bool> {
    Binding {
      pendingDeletion != nil
    } set: { isPresented in
      if !isPresented {
        pendingDeletion = nil
      }
    }
  }

  private func entryRow(_ record: TrashedLifeLogEntry) -> some View {
    let days = record.daysRemaining()
    return HStack(alignment: .center, spacing: MemoraSpacing.md) {
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text(record.entry.title)
          .font(MemoraTypography.rowTitle)
          .foregroundStyle(MemoraPalette.textPrimary)
          .fixedSize(horizontal: false, vertical: true)
        Text("\(Self.deletedFormatter.string(from: record.deletedAt)) に削除")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
      }
      Spacer(minLength: MemoraSpacing.sm)
      HStack(spacing: MemoraSpacing.sm) {
        Text("残り\(days)日")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraDaysRing.isUrgent(days) ? MemoraPalette.danger : MemoraPalette.textSecondary)
        MemoraDaysRing(remaining: days, total: Int(TrashedRecord.lifetime / 86400), size: 28)
      }
    }
    .padding(.vertical, MemoraSpacing.xs)
    .accessibilityElement(children: .combine)
    .contextMenu {
      Button("復元", icon: .arrowUturnBackward) { _ = model.restoreTrashedLifeLogEntry(record.id) }
      Button("完全に削除", icon: .trashSlash, role: .destructive) { pendingEntryDeletion = record }
    }
    .accessibilityAction(named: "復元") { _ = model.restoreTrashedLifeLogEntry(record.id) }
    .accessibilityAction(named: "完全に削除") { pendingEntryDeletion = record }
    .memoraEnter()
  }

  private var entryDeletionBinding: Binding<Bool> {
    Binding {
      pendingEntryDeletion != nil
    } set: { isPresented in
      if !isPresented {
        pendingEntryDeletion = nil
      }
    }
  }
}
