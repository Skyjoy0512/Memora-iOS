import SwiftUI

struct AIChatModelSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    NavigationStack {
      List {
        Section {
          modelRow("Auto", detail: "設定したAIエンジンに合わせて選択", id: nil)
          ForEach(model.registeredLLMs.models) { registered in
            let isReady = EngineAvailability.hasKey(registered.keychainAccount)
            let provider = registered.isBridge ? "Memora Bridge" : registered.provider.label
            modelRow(registered.name, detail: isReady ? provider : "\(provider)（認証情報未設定）",
              id: registered.id, isReady: isReady)
          }
        } footer: {
          Text("次のメッセージから選択したモデルを使います。")
        }
        Section {
          MemoraMenuLink {
            RegisteredLLMsView()
          } label: {
            SettingsLabel("モデルを管理", icon: .cpu)
          }
          .listRowBackground(MemoraPalette.background)
        }
      }
      .memoraPlainList()
      .navigationTitle("モデルを選択")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("閉じる", icon: .xmark) { dismiss() }
        }
      }
    }
    .memoraSheet(MemoraSheetConfiguration(detents: [.medium, .large]))
  }

  private func modelRow(_ title: String, detail: String, id: UUID?, isReady: Bool = true) -> some View {
    Button {
      if let id {
        guard let current = model.registeredLLMs.models.first(where: { $0.id == id }),
              EngineAvailability.hasKey(current.keychainAccount) else { return }
      }
      model.registeredLLMs.select(id)
      dismiss()
    } label: {
      HStack(spacing: MemoraSpacing.md) {
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          Text(title).font(MemoraTypography.body).foregroundStyle(MemoraPalette.textPrimary)
          Text(detail).font(MemoraTypography.metadata).foregroundStyle(MemoraPalette.textSecondary)
        }.frame(maxWidth: .infinity, alignment: .leading)
        if model.registeredLLMs.selectedID == id {
          Image(icon: .checkmark, size: MemoraIconMetrics.glyph)
            .foregroundStyle(MemoraPalette.textPrimary)
            .accessibilityHidden(true)
        }
      }.frame(minHeight: MemoraSpacing.rowDetailedHeight).contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .disabled(!isReady)
    .listRowBackground(MemoraPalette.background)
    .accessibilityAddTraits(model.registeredLLMs.selectedID == id ? .isSelected : [])
  }
}
