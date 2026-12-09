import SwiftUI

struct ProjectsView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.scenePhase) private var scenePhase
  @Environment(\.dynamicTypeSize) private var typeSize
  @Binding var query: String
  var isSearching: Bool
  var zoomNamespace: Namespace.ID
  var order: ProjectListOrder
  var recentFirst: Bool
  @Binding var filter: ProjectListFilter
  @State private var renameTarget: MemoraSpace?
  @State private var deleteTarget: MemoraSpace?
  @State private var isShareInboxPresented = false
  @State private var isArchiveExpanded = false

  var body: some View {
    let latestDates = model.spaceAggregates.compactMapValues(\.latestDate)
    let matchingProjects = order.ordered(
      model.spaces.filter { CollectionSearch.matches(query, fields: [$0.name]) },
      latestDates: latestDates
    )
    let isAwaitingQuery = isSearching && !CollectionSearch.hasQuery(query)
    let shared = model.cloudSharing.sharedProjects.filter {
      CollectionSearch.matches(query, fields: [$0.name, $0.ownerName])
    }
    let visibleActiveProjects = isAwaitingQuery || filter == .shared
      ? [] : matchingProjects.filter { $0.archivedAt == nil }
    let visibleArchivedProjects = isAwaitingQuery || filter == .shared
      ? [] : matchingProjects.filter { $0.archivedAt != nil }
    let visibleShared = isAwaitingQuery || filter == .mine ? [] : shared
    let total = visibleActiveProjects.count + visibleArchivedProjects.count + visibleShared.count
    let pinned = visibleActiveProjects.filter { $0.pinnedAt != nil }
    let pinnedIDs = Set(pinned.map(\.id))
    let unpinned = visibleActiveProjects.filter { !pinnedIDs.contains($0.id) }
    let unpinnedByID = Dictionary(unpinned.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    let recent: [MemoraSpace] = !isSearching && recentFirst
      ? Array(model.recentProjects.compactMap { project in
          unpinnedByID[project.id]
        }.prefix(3))
      : []
    let recentIDs = Set(recent.map(\.id))
    let remaining = unpinned.filter { !recentIDs.contains($0.id) }

    ScrollView {
      LazyVStack(alignment: .leading, spacing: MemoraSpacing.lg) {
        if model.shareInboxFailure != nil {
          Button("共有からの取り込みを確認") { isShareInboxPresented = true }
            .font(MemoraTypography.secondary).frame(minHeight: 44).tint(MemoraPalette.textPrimary)
        }
        if isSearching && total > 0 {
          Text("検索結果 \(total)件")
            .font(MemoraTypography.secondary)
            .foregroundStyle(.secondary)
        } else if filter == .all && total > 0 {
          Text("プロジェクト\(total)件")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
        if filter != .all {
          HStack {
            Label("表示：\(filter.title)", icon: .line3HorizontalDecrease)
              .font(.subheadline)
            Spacer()
            Button("解除") { filter = .all }
              .frame(minWidth: 44, minHeight: 44)
          }
        }
        if !pinned.isEmpty {
          heading("ピン留め", count: nil)
          projectRows(pinned)
        }
        if !recent.isEmpty {
          heading("最近開いたプロジェクト", count: nil)
          projectRows(recent)
        }

        if !remaining.isEmpty {
          if !pinned.isEmpty || !recent.isEmpty {
            heading("その他のプロジェクト", count: nil)
          }
          projectRows(remaining)
        }
        if visibleActiveProjects.isEmpty && visibleArchivedProjects.isEmpty && visibleShared.isEmpty {
          if isAwaitingQuery {
            CollectionSearchState(title: "プロジェクトを検索",
              message: "プロジェクト名や、共有した人の名前から探せます。", isEmbedded: true)
          } else if isSearching {
            CollectionSearchState(title: "見つかりませんでした",
              message: "別の語句を入力してください。",
              clear: { query = "" }, clearTitle: "検索をやり直す", isEmbedded: true)
          } else if filter == .shared {
            VStack(alignment: .leading, spacing: 8) {
              Text(filter.emptyTitle).font(MemoraTypography.body.weight(.medium))
              Text(filter.emptyDetail)
                .font(MemoraTypography.secondary).foregroundStyle(.secondary)
            }
            .padding(.vertical, MemoraSpacing.section)
          } else {
            MemoraEmptyState(
              icon: .folder,
              title: filter.emptyTitle,
              message: "録音や資料をプロジェクトにまとめると、ここから開けます。",
              actionTitle: "プロジェクトを作成",
              actionIcon: .plus
            ) {
              model.presentProjectCreation()
            }
            .padding(.top, MemoraSpacing.xl)
          }
        }

        if !visibleArchivedProjects.isEmpty {
          archiveDisclosure(visibleArchivedProjects)
        }

        if !isSearching, !model.projectChats.isEmpty {
          NavigationLink("チャット履歴", value: LibraryRoute.projectChats(nil))
            .font(MemoraTypography.secondary).frame(minHeight: 44).tint(MemoraPalette.textPrimary)
        }

        if !visibleShared.isEmpty {
          heading("チームから共有", count: visibleShared.count)
          ForEach(visibleShared) { project in
            NavigationLink(value: LibraryRoute.sharedProject(project.id)) {
              HStack(spacing: 12) {
                MemoraInterfaceIcon(icon: project.icon)
                VStack(alignment: .leading, spacing: 4) {
                  Text(project.name).font(MemoraTypography.body.weight(.medium)).lineLimit(2)
                  SharedOwnerBadge(ownerName: project.ownerName)
                  VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
                    Text("記録 \(project.records.count)件")
                      .font(MemoraTypography.metadata)
                      .foregroundStyle(.secondary)
                    Text("閲覧のみ")
                      .font(MemoraTypography.metadata)
                      .foregroundStyle(.secondary)
                  }
                }
              }
              .foregroundStyle(.primary)
              .frame(maxWidth: .infinity, alignment: .leading)
              .frame(minHeight: ProjectLayout.minimumRowHeight)
              .padding(.vertical, MemoraSpacing.sm)
              .contentShape(Rectangle())
              .accessibilityElement(children: .combine)
            }
            .buttonStyle(.plain)
            .matchedTransitionSource(id: project.id, in: zoomNamespace)
          }
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(.horizontal, ProjectLayout.horizontalInset)
      .padding(.top, MemoraSpacing.sm)
      .padding(.bottom, model.bottomContentClearance)
    }
    .background(MemoraPalette.background)
    .sheet(item: $renameTarget) { space in RenameSpaceSheet(space: space) }
    .sheet(isPresented: $isShareInboxPresented) { NavigationStack { ShareInboxView().toolbar { ToolbarItem(placement: .cancellationAction) { Button("閉じる") { isShareInboxPresented = false } } } } }
    .confirmationDialog("このプロジェクトを削除しますか？", isPresented: Binding(
      get: { deleteTarget != nil }, set: { if !$0 { deleteTarget = nil } }), titleVisibility: .visible) {
      Button("削除", role: .destructive) {
        if let space = deleteTarget { model.deleteSpace(space.id) }
        deleteTarget = nil
      }
      Button("キャンセル", role: .cancel) { deleteTarget = nil }
    } message: {
      Text("録音・資料・ソース・チャットは削除しません。このプロジェクトだけの項目はライブラリに戻します。")
    }
    .task { await model.cloudSharing.refreshIfConfirmed() }
    .onChange(of: scenePhase) { _, phase in
      if phase == .active { Task { await model.cloudSharing.refreshIfConfirmed() } }
    }
    .refreshable {
      await model.refresh()
      await model.cloudSharing.refreshIfConfirmed()
    }
  }

  private func heading(_ title: String, count: Int?) -> some View {
    MemoraSectionHeading(title: title, detail: count.map { "\($0)件" })
  }

  private func archiveDisclosure(_ projects: [MemoraSpace]) -> some View {
    DisclosureGroup(isExpanded: archiveExpansion) {
      projectRows(projects)
    } label: {
      heading("アーカイブ", count: projects.count)
    }
  }

  private var archiveExpansion: Binding<Bool> {
    Binding(
      get: { isArchiveExpanded || (isSearching && CollectionSearch.hasQuery(query)) },
      set: { isArchiveExpanded = $0 }
    )
  }

  private func projectRows(_ projects: [MemoraSpace]) -> some View {
    LazyVStack(spacing: 0) {
      ForEach(projects) { space in projectLink(space) }
    }
  }

  private func projectLink(_ space: MemoraSpace) -> some View {
    let aggregate = model.spaceAggregates[space.id]
    let recordCount = aggregate?.meetingCount ?? 0
    let latestRecordDate = aggregate?.latestDate
    let latestActivity = latestRecordDate.map(MemoraFormat.relativeDate)
    return HStack(alignment: typeSize.isAccessibilitySize ? .top : .center, spacing: 0) {
      NavigationLink(value: LibraryRoute.space(space.id)) {
        HStack(alignment: typeSize.isAccessibilitySize ? .top : .center, spacing: MemoraSpacing.md) {
          MemoraProjectCover(
            projectID: space.id,
            width: typeSize.isAccessibilitySize ? 64 : 44,
            height: typeSize.isAccessibilitySize ? 36 : 25
          )
          VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
            Text(space.name)
              .font(.body.weight(.medium))
              .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
              .fixedSize(horizontal: false, vertical: true)
            if recordCount > 0 { projectDetail("記録\(recordCount)件") }
            if typeSize.isAccessibilitySize, let latestActivity { projectDetail(latestActivity) }
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          if !typeSize.isAccessibilitySize, let latestActivity {
            projectDetail(latestActivity).fixedSize(horizontal: true, vertical: false)
          }
        }
        .padding(.vertical, MemoraSpacing.xs)
        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
        .foregroundStyle(.primary)
        .contentShape(Rectangle())
        .matchedTransitionSource(id: space.id, in: zoomNamespace)
      }
      .buttonStyle(.plain)
      .accessibilityElement(children: .combine)
      .accessibilityLabel("\(space.name)、\(projectMetadata(recordCount: recordCount, latestActivity: latestActivity))")
      .accessibilityHint("プロジェクトを開きます")
      .contextMenu { projectActions(space) }

      Menu { projectActions(space) } label: {
        Image(icon: .ellipsis)
          .foregroundStyle(.secondary)
          .frame(width: 44, height: 44)
          .contentShape(Rectangle())
      }
      .accessibilityLabel("\(space.name)の操作")
      .tint(MemoraPalette.textPrimary)
    }
  }

  private func projectDetail(_ value: String) -> some View {
    Text(value)
      .font(MemoraTypography.metadata)
      .foregroundStyle(MemoraPalette.textSecondary)
      .fixedSize(horizontal: false, vertical: true)
  }

  private func projectMetadata(recordCount: Int, latestActivity: String?) -> String {
    guard recordCount > 0 else { return "まだ記録がありません" }
    guard let latestActivity else { return "記録\(recordCount)件" }
    return "記録\(recordCount)件、最新の記録は\(latestActivity)"
  }

  @ViewBuilder private func projectActions(_ space: MemoraSpace) -> some View {
    Button("名前を変更", icon: .pencil) { renameTarget = space }
    Button("チームで共有", icon: .personBadgePlus) {
      Task { await model.shareSpaceWithTeam(space.id) }
    }
    if space.pinnedAt == nil {
      Button("ピン留め", icon: .pin) { model.pinSpace(space.id) }
    } else {
      Button("ピン留めを解除", icon: .pin) { model.unpinSpace(space.id) }
    }
    if space.archivedAt == nil {
      Button("アーカイブ", icon: .tray) { model.archiveSpace(space.id) }
    } else {
      Button("アーカイブを解除", icon: .arrowUturnBackward) { model.unarchiveSpace(space.id) }
    }
    Divider()
    Button("削除", icon: .trash, role: .destructive) { deleteTarget = space }
  }
}
