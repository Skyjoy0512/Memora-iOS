import SwiftUI

/// Files a page under a local workspace, or under none.
struct DocumentSpacePickerSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  var documentID: UUID
  @State private var moveFailed = false

  var body: some View {
    NavigationStack {
      MemoraList {
        if let message = model.persistenceFailureMessage {
          Section {
            Label(message, icon: .exclamationmarkTriangle)
              .foregroundStyle(.red)
          }
        }
        Section {
          row(title: "未分類", symbol: .tray, isSelected: currentSpaceID == nil) {
            move(to: nil)
          }
          ForEach(model.spaces) { space in
            row(title: space.name, symbol: space.icon, isSelected: currentSpaceID == space.id) {
              move(to: space.id)
            }
          }
        } footer: {
          Text("ページの所属ワークスペースを変更します。移動後もライブラリから開けます。")
        }
      }
      .navigationTitle("ワークスペース")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          ToolbarIconButton("閉じる", icon: .xmark) { dismiss() }
        }
      }
    }
    .presentationDetents([.medium, .large])
    .alert("移動できませんでした", isPresented: $moveFailed) {
      Button("閉じる", role: .cancel) {}
    } message: {
      Text("保存先の状態を確認して、もう一度お試しください。")
    }
  }

  private var currentSpaceID: UUID? {
    model.document(id: documentID)?.spaceID
  }

  private func move(to spaceID: UUID?) {
    guard model.moveDocument(documentID, to: spaceID) else {
      moveFailed = true
      return
    }
    dismiss()
  }

  private func row(title: String, symbol: MemoraIcon, isSelected: Bool,
                   action: @escaping () -> Void) -> some View {
    Button(action: action) {
      HStack(spacing: 12) {
        Image(icon: symbol)
          .frame(width: 24)
          .foregroundStyle(.primary)
        Text(title)
          .foregroundStyle(.primary)
        Spacer(minLength: 0)
        if isSelected {
          Image(icon: .checkmark, size: 17)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
      }
      .frame(minHeight: MemoraSpacing.touchTarget)
      .contentShape(Rectangle())
      .accessibilityElement(children: .combine)
      .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
    .buttonStyle(.plain)
  }
}
