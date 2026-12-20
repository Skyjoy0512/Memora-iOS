import SwiftUI

/// The folders marked as favourites. A shortcut, not a separate collection:
/// selecting one opens the folder itself.
struct FavoriteFoldersView: View {
  @Environment(MemoraModel.self) private var model
  @AppStorage(MemoraModel.StorageKey.folderSortField) private var folderSortFieldRaw = FolderSortField.updated.rawValue
  @AppStorage(MemoraModel.StorageKey.folderSortAscending) private var folderSortAscending = false
  var zoomNamespace: Namespace.ID? = nil

  var body: some View {
    let summaries = model.folderSummaries()
    let field = FolderSortField(rawValue: folderSortFieldRaw) ?? .updated
    let folders = FolderSorting.sorted(model.favoriteFolders, summaries: summaries,
                                       field: field, ascending: folderSortAscending)
    ScrollView {
      LazyVStack(alignment: .leading, spacing: 0) {
        if folders.isEmpty {
          MemoraEmptyState(
            icon: .starFill,
            title: "お気に入りはありません",
            message: "フォルダのメニューから「お気に入り」を選ぶと、ここからすぐ開けます。"
          )
          .padding(.top, MemoraSpacing.section)
        } else {
          ForEach(folders) { folder in
            NavigationLink(value: LibraryRoute.space(folder.id)) {
              HStack(spacing: MemoraSpacing.md) {
                MemoraProjectCover(projectID: folder.id, width: 44, height: 25,
                                   coverStyle: folder.coverStyle)
                VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
                  Text(folder.name)
                    .font(MemoraTypography.body.weight(.medium))
                    .foregroundStyle(MemoraPalette.textPrimary)
                  Text(model.folderLocationName(folder.id))
                    .font(MemoraTypography.metadata)
                    .foregroundStyle(MemoraPalette.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(icon: .chevronRight, size: 12)
                  .foregroundStyle(MemoraPalette.textSecondary)
              }
              .frame(minHeight: 56, alignment: .leading)
              .contentShape(Rectangle())
              .matchedTransitionSourceIfAvailable(id: AnyHashable(folder.id), in: zoomNamespace)
            }
            .buttonStyle(.plain)
            .contextMenu {
              Button("お気に入りを解除", icon: .starFill) {
                model.setFolderFavorite(folder.id, isFavorite: false)
              }
            }
          }
        }
      }
      .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
      .padding(.horizontal, MemoraSpacing.screen)
      .padding(.top, MemoraSpacing.sm)
      .padding(.bottom, model.bottomContentClearance)
      .frame(maxWidth: .infinity)
    }
    .tracksRootTabScroll()
    .background(MemoraPalette.background)
    .navigationTitle("お気に入り")
    .navigationBarTitleDisplayMode(.inline)
  }
}
