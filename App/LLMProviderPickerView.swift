import SwiftUI

/// Every supported provider with its mark, and whether a key is saved for it.
struct LLMProviderPickerView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @State private var savedKeys: Set<LLMProvider> = []
  var selectedProvider: LLMProvider? = nil
  var onSelect: (LLMProvider) -> Void = { _ in }

  var body: some View {
    MemoraForm {
      Section {
        ForEach(LLMProvider.allCases) { provider in
          Button {
            onSelect(provider)
            dismiss()
          } label: {
            HStack(spacing: MemoraSpacing.md) {
              ProviderLogo(provider: provider, size: 30)
              VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
                Text(provider.label)
                  .font(MemoraTypography.body)
                  .foregroundStyle(MemoraPalette.textPrimary)
                Text(savedKeys.contains(provider) ? "\(provider.company) · キー保存済み" : provider.company)
                  .font(MemoraTypography.metadata)
                  .foregroundStyle(MemoraPalette.textSecondary)
              }
              Spacer(minLength: MemoraSpacing.sm)
              if provider == (selectedProvider ?? model.aiProvider) {
                Image(icon: .checkmark, size: MemoraIconMetrics.glyph)
                  .foregroundStyle(MemoraPalette.textPrimary)
              }
            }
            .memoraFormRow()
            .frame(minHeight: MemoraSpacing.rowDetailedHeight)
            .contentShape(Rectangle())
          }
          .accessibilityAddTraits(provider == (selectedProvider ?? model.aiProvider) ? .isSelected : [])
        }
      } footer: {
        MemoraFormFooter {
        Text("キーは各社の管理画面で作成します。料金は各社からキーの持ち主へ請求されます。")

        }
      }
    }
    .navigationTitle("AIサービス")
    .memoraBackButton()
    .onAppear {
      savedKeys = Set(LLMProvider.allCases.filter { EngineAvailability.hasKey($0.keychainAccount) })
    }
  }
}
