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
      case .move: "このファイルの保存先を選んだフォルダへ変更します。追加した参照は解除されます。"
      }
    }
  }

  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  var target: FolderTarget
  var initialMode: Mode = .move

  @State private var mode: Mode
  @State private var query = ""
  @State private var failure: String?

  init(target: FolderTarget, initialMode: Mode = .move) {
    self.target = target
    self.initialMode = initialMode
    _mode = State(initialValue: initialMode)
  }

  var body: some View {
    NavigationStack {
      MemoraList {
        Section {
          Picker("操作", selection: $mode) {
            ForEach(Mode.allCases) { Text($0.title).tag($0) }
          }
          .pickerStyle(.segmented)
        } footer: {
          Text(mode.detail)
        }

        if let failure {
          Section {
            Label(failure, icon: .exclamationmarkTriangle)
              .font(MemoraTypography.secondary)
              .foregroundStyle(MemoraPalette.danger)
          }
        }

        Section {
          if mode == .move {
            destinationRow(title: "未分類", folderID: nil, icon: .tray)
          }
          ForEach(folders, id: \.id) { folder in
            destinationRow(
              title: folder.name,
              folderID: folder.id,
              icon: folder.icon,
              depth: model.folderDepth(folder.id) - 1,
              isCurrent: target.isInFolder(folder.id, in: model),
              isPrimary: target.primaryFolderID(in: model) == folder.id
            )
          }
        } header: {
          Text(mode == .add ? "追加するフォルダ" : "移動先")
        } footer: {
          if folders.isEmpty {
            Text("フォルダがまだありません。ライブラリで作成できます。")
          }
        }
      }
      .navigationTitle(mode.title)
      .navigationBarTitleDisplayMode(.inline)
      .searchable(text: $query, prompt: "フォルダを検索")
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          ToolbarIconButton("キャンセル", icon: .xmark) { dismiss() }
        }
      }
    }
    .presentationDetents([.medium, .large])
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
    icon: MemoraIcon,
    depth: Int = 0,
    isCurrent: Bool = false,
    isPrimary: Bool = false
  ) -> some View {
    Button {
      apply(to: folderID, title: title)
    } label: {
      HStack(spacing: MemoraSpacing.md) {
        Image(icon: icon)
          .frame(width: 24)
          .foregroundStyle(MemoraPalette.textSecondary)
        Text(title)
          .foregroundStyle(MemoraPalette.textPrimary)
          .lineLimit(1)
        if isPrimary {
          Text("保存先")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
        Spacer(minLength: 0)
        if isCurrent, mode == .add {
          Image(icon: .checkmark)
            .foregroundStyle(.tint)
            .accessibilityHidden(true)
        }
      }
      .padding(.leading, CGFloat(depth) * MemoraSpacing.lg)
      .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .disabled(isCurrent && mode == .add)
    .accessibilityAddTraits(isCurrent && mode == .add ? .isSelected : [])
  }

  private func apply(to folderID: UUID?, title: String) {
    let succeeded: Bool
    switch mode {
    case .add:
      guard let folderID else { return }
      succeeded = target.add(to: folderID, in: model)
    case .move:
      succeeded = target.move(to: folderID, in: model)
    }
    if succeeded {
      InteractionFeedback.shared.send(.success)
      dismiss()
    } else {
      failure = "保存できませんでした。フォルダと保存先を確認して、もう一度お試しください。"
      InteractionFeedback.shared.send(.error)
    }
  }
}
