import SwiftUI

/// Chooses one folder for an existing item. `move` changes where the item is
/// filed; `add` keeps its current folder and adds a reference. No mode copies
/// the file itself.
struct FolderPickerSheet: View {
  enum Mode: String, CaseIterable, Identifiable {
    case add
    case move

    var id: Self { self }
    var title: String { self == .add ? "フォルダに追加" : "フォルダへ移動" }
    var actionTitle: String { self == .add ? "追加" : "移動" }
    var detail: String {
      switch self {
      case .add: "元のフォルダに残したまま、このフォルダからも開けるようにします。"
      case .move: "このファイルの保存先を、選んだフォルダに変えます。"
      }
    }
  }

  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var target: FolderTarget
  var initialMode: Mode = .move

  @State private var mode: Mode
  @State private var query = ""
  @State private var failure: String?
  @State private var successName: String?
  @State private var successSymbol: String?

  init(target: FolderTarget, initialMode: Mode = .move) {
    self.target = target
    self.initialMode = initialMode
    _mode = State(initialValue: initialMode)
  }

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          MemoraSectionPicker(
            items: Mode.allCases,
            selection: $mode,
            title: \.title,
            compact: true,
            showsTrack: true
          )
          .memoraEnter()

          Text(mode.detail)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, MemoraSpacing.xs)
            .padding(.top, MemoraSpacing.md)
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
        }
        .padding(.horizontal, MemoraSpacing.lg)
        .padding(.bottom, MemoraSpacing.section)
      }
      .background(MemoraPalette.background)
      .scrollBounceBehavior(.basedOnSize)
      .navigationTitle(mode.title)
      .navigationBarTitleDisplayMode(.inline)
      .searchable(text: $query, prompt: "フォルダを検索")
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

  private var destinationCard: some View {
    VStack(spacing: 0) {
      let primary = target.primaryFolderID(in: model)
      if mode == .move {
        destinationRow(
          title: "未分類",
          folderID: nil,
          symbol: nil,
          icon: .tray,
          depth: 0,
          isCurrent: primary == nil,
          isPrimary: primary == nil
        )
      }
      ForEach(Array(folders.enumerated()), id: \.element.id) { index, folder in
        let isPrimary = primary == folder.id
        let isCurrent = target.isInFolder(folder.id, in: model)
        destinationRow(
          title: folder.name,
          folderID: folder.id,
          symbol: folder.folderIcon.assetName,
          depth: model.folderDepth(folder.id) - 1,
          isCurrent: isCurrent,
          isPrimary: isPrimary
        )
        .id(folder.id)
      }
      if mode == .add, folders.isEmpty {
        Text("フォルダがまだありません。ライブラリで作成できます。")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .padding(MemoraSpacing.lg)
      }
    }
    .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    .clipShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
  }

  /// Flat list in tree order: a folder is followed by its children, so the
  /// indentation reads as the hierarchy without nested disclosure controls.
  private var folders: [MemoraSpace] {
    var result: [MemoraSpace] = []
    func appendChildren(of parent: UUID?) {
      for folder in model.childFolders(of: parent) {
        if query.isEmpty || folder.name.localizedStandardContains(query) {
          result.append(folder)
        }
        appendChildren(of: folder.id)
      }
    }
    appendChildren(of: nil)
    return result
  }

  private func destinationRow(
    title: String,
    folderID: UUID?,
    symbol: String?,
    icon: MemoraIcon = .tray,
    depth: Int = 0,
    isCurrent: Bool = false,
    isPrimary: Bool = false
  ) -> some View {
    let showsCheck = mode == .move ? isPrimary : isCurrent || isPrimary
    return Button {
      apply(to: folderID, title: title, symbol: symbol)
    } label: {
      HStack(spacing: MemoraSpacing.md) {
        MinutesFolderTile(symbol: symbol, icon: icon,
                          tone: folderID.map { model.tone(forFolder: $0) })
        Text(title)
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
          .lineLimit(1)
        Spacer(minLength: MemoraSpacing.sm)
        if isPrimary {
          Text("今の保存先")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .lineLimit(1)
        }
        if showsCheck {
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
    .disabled(mode == .add && isCurrent)
    .accessibilityAddTraits(showsCheck ? .isSelected : [])
  }

  private func apply(to folderID: UUID?, title: String, symbol: String?) {
    let succeeded: Bool
    switch mode {
    case .add:
      guard let folderID else { return }
      succeeded = target.add(to: folderID, in: model)
    case .move:
      succeeded = target.move(to: folderID, in: model)
    }
    if succeeded {
      if reduceMotion {
        InteractionFeedback.shared.send(.tap)
        dismiss()
      } else {
        successName = title
        successSymbol = symbol
      }
    } else {
      failure = "保存できませんでした。フォルダと保存先を確認して、もう一度お試しください。"
      InteractionFeedback.shared.send(.error)
    }
  }
}
