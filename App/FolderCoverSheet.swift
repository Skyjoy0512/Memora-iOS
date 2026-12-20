import SwiftUI

/// Native sheet for choosing one of the eight monochrome folder covers, or
/// returning to the automatic cover derived from the folder's stable ID.
struct FolderCoverSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  var space: MemoraSpace
  @State private var failed = false

  private var current: MemoraSpace {
    model.space(id: space.id) ?? space
  }

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: MemoraSpacing.xl) {
          if failed {
            Label("カバーを保存できませんでした。ストレージの空き容量を確認して、もう一度お試しください。",
                  icon: .exclamationmarkTriangle)
              .font(MemoraTypography.secondary)
              .foregroundStyle(MemoraPalette.danger)
          }
          Text("モノクロのカバーから選べます。「自動」はフォルダごとに決まる標準のカバーです。")
            .font(MemoraTypography.secondary)
            .foregroundStyle(MemoraPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
          LazyVGrid(columns: [GridItem(.adaptive(minimum: 132), spacing: MemoraSpacing.md)],
                    spacing: MemoraSpacing.lg) {
            coverOption(title: "自動", style: nil)
            ForEach(Array(MemoraProjectCover.styleRange), id: \.self) { style in
              coverOption(title: "カバー \(style)", style: style)
            }
          }
        }
        .padding(.horizontal, MemoraSpacing.screen)
        .padding(.vertical, MemoraSpacing.lg)
      }
      .background(MemoraPalette.background)
      .navigationTitle("カバーを変更")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          ToolbarIconButton("完了", icon: .xmark) { dismiss() }
        }
      }
    }
    .presentationDetents([.large])
    .presentationDragIndicator(.visible)
  }

  private func coverOption(title: String, style: Int?) -> some View {
    let selected = current.coverStyle == style
    return Button {
      guard model.setFolderCover(space.id, style: style) else {
        failed = true
        InteractionFeedback.shared.send(.error)
        return
      }
      failed = false
      InteractionFeedback.shared.send(.selection)
    } label: {
      VStack(spacing: MemoraSpacing.sm) {
        MemoraProjectCover(projectID: space.id, width: 104, height: 58,
                           coverStyle: style)
          .overlay {
            MemoraProjectCover.shape
              .strokeBorder(selected ? MemoraPalette.focus : .clear, lineWidth: 2)
              .padding(-4)
          }
        HStack(spacing: MemoraSpacing.xs) {
          Text(title)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textPrimary)
          if selected {
            Image(icon: .checkmark, size: 12)
              .foregroundStyle(MemoraPalette.textPrimary)
              .accessibilityHidden(true)
          }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.85)
      }
      .frame(maxWidth: .infinity, minHeight: 96)
      .padding(.vertical, MemoraSpacing.sm)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(title)
    .accessibilityAddTraits(selected ? [.isSelected] : [])
  }
}
