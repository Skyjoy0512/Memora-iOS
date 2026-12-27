import SwiftUI

struct SourceMediaPlayerView: View {
  @Environment(MemoraModel.self) private var model
  var sourceID: UUID
  var start: TimeInterval?

  var body: some View {
    if let source = model.source(id: sourceID), let name = source.localFileReference,
       let url = ProjectSourceFiles.resolve(name) {
      LocalSourceMediaPlayerView(url: url, title: source.title, start: start, isSheetRoot: true)
        .navigationTitle(source.title).navigationBarTitleDisplayMode(.inline)
        .memoraBackButton()
    } else { MemoraEmptyState(illustration: .search, title: "ファイルが見つかりません") }
  }
}
