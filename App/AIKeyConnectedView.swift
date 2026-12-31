import SwiftUI

/// What was connected and what will run, with one way on.
struct AIKeyConnectedView: View {
  @Environment(MemoraModel.self) private var model
  var provider: LLMProvider
  var onDone: () -> Void

  var body: some View {
    MemoraForm {
      Section {
        VStack(spacing: MemoraSpacing.md) {
          ProviderLogo(provider: provider, size: MemoraSpacing.rowDetailedHeight)
            .memoraEnter()
          Text("\(provider.label)とつながりました")
            .memoraDrawingTitle()
            .foregroundStyle(MemoraPalette.textPrimary)
            .multilineTextAlignment(.center)
            .accessibilityAddTraits(.isHeader)
          Text(provider == .openCodeGo
            ? "これからの要約とAsk AIに使います。\n月額の契約の中で動きます。" : "これからの要約とAsk AIに使います。")
            .font(MemoraTypography.secondary)
            .foregroundStyle(MemoraPalette.textSecondary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, MemoraSpacing.section)
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
      }
      Section {
        MemoraMenuLink(dividerLeadingInset: 0) {
          LLMModelPickerView(selectedProvider: provider)
        } label: {
          VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
            Text(model.modelName(of: provider))
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
            Text("変えたい時だけ、押して選びます")
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
          }
        }
      } header: {
        MemoraFormHeader { Text("使うモデル") }
      }
      Section {
        Button(action: onDone) {
          Text("使いはじめる").frame(maxWidth: .infinity)
        }
        .buttonStyle(MemoraButtonStyle(height: 52))
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets())
        .listRowSeparator(.hidden)
      }
    }
  }
}
