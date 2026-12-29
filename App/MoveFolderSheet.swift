import SwiftUI

/// Moves one folder under another. The destination list leaves out the folder
/// itself and everything below it, so a cycle cannot be picked, and the remaining
/// depth is checked before saving.
struct MoveFolderSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var folder: MemoraSpace
  @State private var failure: String?
  @State private var successName: String?
  @State private var successSymbol: String?

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          Text("このフォルダの保存先を、選んだフォルダに変えます。")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, MemoraSpacing.xs)
            .memoraEnter()

          if let failure {
            Label(failure, icon: .exclamationmarkTriangle)
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.danger)
              .fixedSize(horizontal: false, vertical: true)
              .padding(.horizontal, MemoraSpacing.xs)
              .padding(.top, MemoraSpacing.md)
          }

          destinationCard
            .padding(.top, MemoraSpacing.lg)
            .memoraEnter()

          Text("フォルダを移動しても、中の議事録・資料・チャット・成果物は変わりません。")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, MemoraSpacing.xs)
            .padding(.top, MemoraSpacing.lg)
            .memoraEnter()
        }
        .padding(.horizontal, MemoraSpacing.lg)
        .padding(.top, MemoraSpacing.md)
        .padding(.bottom, MemoraSpacing.section)
      }
      .background(MemoraPalette.background)
      .scrollBounceBehavior(.basedOnSize)
      .navigationTitle("フォルダへ移動")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("やめる", icon: .xmark) { dismiss() }
        }
      }
    }
    .memoraScreenEntrance()
    .overlay {
      if let successName {
        FolderDropSuccessView(folderName: successName, symbol: successSymbol) {
          dismiss()
        }
        .transition(.opacity)
      }
    }
    .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: successName)
    .memoraSheet(MemoraSheetConfiguration(detents: [.large]))
  }

  private var destinations: [MemoraSpace] {
    let excluded = model.descendantFolderIDs(of: folder.id)
    var result: [MemoraSpace] = []
    func appendChildren(of parent: UUID?) {
      for child in model.childFolders(of: parent) where !excluded.contains(child.id) {
        result.append(child)
        appendChildren(of: child.id)
      }
    }
    appendChildren(of: nil)
    return result
  }

  private var destinationCard: some View {
    VStack(spacing: 0) {
      destinationRow(
        title: "トップレベル",
        parentID: nil,
        symbol: nil,
        icon: .tray,
        depth: 0
      )
      ForEach(destinations, id: \.id) { destination in
        destinationRow(
          title: destination.name,
          parentID: destination.id,
          symbol: destination.folderIcon.assetName,
          depth: model.folderDepth(destination.id) - 1
        )
      }
    }
    .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    .clipShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
  }

  private func destinationRow(
    title: String,
    parentID: UUID?,
    symbol: String?,
    icon: MemoraIcon = .tray,
    depth: Int = 0
  ) -> some View {
    let isCurrent = parentID == folder.parentFolderID
    return Button {
      move(to: parentID, destinationName: title, destinationSymbol: symbol)
    } label: {
      HStack(spacing: MemoraSpacing.md) {
        MinutesFolderTile(symbol: symbol, icon: icon,
                          tone: parentID.map { model.tone(forFolder: $0) })
        Text(title)
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
          .lineLimit(1)
        Spacer(minLength: MemoraSpacing.sm)
        if isCurrent {
          Text("今の場所")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .lineLimit(1)
          Image(icon: .checkmark, size: MemoraIconMetrics.glyph)
            .foregroundStyle(MemoraPalette.textPrimary)
            .accessibilityHidden(true)
        }
      }
      .padding(.leading, MemoraSpacing.lg + CGFloat(depth) * MinutesLayout.depthIndent)
      .padding(.trailing, MemoraSpacing.lg)
      .frame(maxWidth: .infinity, minHeight: MinutesLayout.rowHeight, alignment: .leading)
      .contentShape(Rectangle())
    }
    .buttonStyle(MemoraRowButtonStyle())
    .accessibilityAddTraits(isCurrent ? .isSelected : [])
  }

  private func move(to parentID: UUID?, destinationName: String, destinationSymbol: String?) {
    if model.moveFolder(folder.id, to: parentID) {
      if parentID == folder.parentFolderID {
        dismiss()
        return
      }
      if reduceMotion {
        InteractionFeedback.shared.send(.tap)
        dismiss()
      } else {
        successName = destinationName
        successSymbol = destinationSymbol
      }
    } else {
      failure = "この場所には移動できません。フォルダの階層と循環を確認してください。"
      InteractionFeedback.shared.send(.error)
    }
  }
}
