import SwiftUI

struct AIChatModelSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    NavigationStack {
      MemoraForm {
        Section {
          modelRow("自動", detail: "設定の「使うAI」で答えます", id: nil)
          ForEach(model.registeredLLMs.models) { registered in
            let isReady = EngineAvailability.hasKey(registered.keychainAccount)
            let provider = registered.isBridge ? "Macのモデル" : registered.provider.label
            modelRow(registered.name, detail: isReady ? provider
              : "\(provider) · \(registered.isBridge ? "Macとつなぐ" : "キーを入れる")と使えます",
              id: registered.id, provider: registered.isBridge ? nil : registered.provider,
              isReady: isReady)
          }
        } footer: {
          MemoraFormFooter {
          Text("次のメッセージから、選んだモデルを使います。")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)

          }
        }
        Section {
          MemoraMenuLink {
            RegisteredLLMsView()
          } label: {
            SettingsLabel("モデルを管理", icon: .gearshape)
          }
        }
      }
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

  private func modelRow(_ title: String, detail: String, id: UUID?, provider: LLMProvider? = nil,
                        isReady: Bool = true) -> some View {
    Button {
      if let id {
        guard let current = model.registeredLLMs.models.first(where: { $0.id == id }),
              EngineAvailability.hasKey(current.keychainAccount) else { return }
      }
      InteractionFeedback.shared.send(.selection)
      model.registeredLLMs.select(id)
      dismiss()
    } label: {
      HStack(spacing: MemoraSpacing.md) {
        Group {
          if let provider {
            ProviderLogo(provider: provider, size: MemoraIconMetrics.slot)
          } else {
            SettingsIcon(icon: id == nil ? .brain : .desktopcomputer)
          }
        }
        .opacity(isReady ? 1 : 0.4)
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          Text(title).font(MemoraTypography.body).foregroundStyle(MemoraPalette.textPrimary)
          Text(detail).font(MemoraTypography.metadata).foregroundStyle(MemoraPalette.textSecondary)
        }.memoraFormRow().frame(maxWidth: .infinity, alignment: .leading)
        if model.registeredLLMs.selectedID == id {
          Image(icon: .checkmark, size: MemoraIconMetrics.glyph)
            .foregroundStyle(MemoraPalette.textPrimary)
            .accessibilityHidden(true)
        }
      }.frame(minHeight: MemoraIconMetrics.touchTarget).contentShape(Rectangle())
    }
    .buttonStyle(MemoraRowButtonStyle())
    .disabled(!isReady)
    .accessibilityAddTraits(model.registeredLLMs.selectedID == id ? .isSelected : [])
  }
}
