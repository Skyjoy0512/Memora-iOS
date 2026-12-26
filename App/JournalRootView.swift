import SwiftUI

/// The Journal tab. This is only the way in: the day, week and month pages are
/// built on top of it in `App/Journal*.swift`.
struct JournalRootView: View {
  @Environment(MemoraModel.self) private var model
  var onOpenSidebar: () -> Void

  var body: some View {
    @Bindable var model = model
    NavigationStack(path: $model.journalPath) {
      ScrollView {
        VStack(spacing: MemoraSpacing.xl) {
          MemoraDayLine(segments: [
            .init(kind: .quiet, length: 44), .init(kind: .talk, length: 64, loop: 15),
            .init(kind: .quiet, length: 50), .init(kind: .talk, length: 84, loop: 17),
            .init(kind: .quiet, length: 48),
          ], axis: .horizontal, lineWidth: 3.2)
          VStack(spacing: MemoraSpacing.sm) {
            Text("1日が、1本の線になります")
              .memoraDrawingTitle()
              .foregroundStyle(MemoraPalette.textPrimary)
              .accessibilityAddTraits(.isHeader)
            Text("話した所だけ、線がほどけます。\n夜に、その日のことをまとめます。")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textSecondary)
          }
          .multilineTextAlignment(.center)
        }
        .padding(.horizontal, MemoraSpacing.xxl)
        .padding(.vertical, MemoraSpacing.page)
        .frame(maxWidth: .infinity)
      }
      .background(MemoraPalette.background)
      .navigationTitle("ジャーナル")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .topBarLeading) {
          ToolbarIconButton("メニュー", icon: .line3Horizontal) { onOpenSidebar() }
        }
      }
      .navigationDestination(for: LibraryRoute.self) { LibraryDestinationView(route: $0) }
    }
    .accessibilityIdentifier("journal.root")
  }
}
