import SwiftUI

/// The models for the chosen provider: suggestions first, then the list the
/// saved key can actually call, and a free-form id for anything newer.
struct LLMModelPickerView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @State private var available: [String] = []
  @State private var isLoading = false
  @State private var loadError: String?
  @State private var customID = ""
  @State private var query = ""
  var selectedProvider: LLMProvider? = nil

  private var provider: LLMProvider { selectedProvider ?? model.aiProvider }
  private var hasKey: Bool { EngineAvailability.hasKey(provider.keychainAccount) }

  /// Loaded ids that are not already suggested, filtered by the search text.
  private var otherModels: [String] {
    let suggested = Set(provider.suggestedModels.map(\.id))
    let trimmed = query.trimmingCharacters(in: .whitespaces)
    return available.filter { id in
      !suggested.contains(id) && (trimmed.isEmpty || id.localizedCaseInsensitiveContains(trimmed))
    }
  }

  var body: some View {
    MemoraForm {
      Section {
        ForEach(provider.suggestedModels) { option in
          row(id: option.id, title: option.name, detail: option.detail.map { "\($0) · \(option.id)" } ?? option.id)
        }
      } header: {
        MemoraFormHeader {
          HStack(spacing: MemoraSpacing.sm) {
            ProviderLogo(provider: provider, size: 20)
            Text("おすすめ")
          }
        }
      } footer: {
        MemoraFormFooter {
        if !available.isEmpty,
           !provider.suggestedModels.contains(where: { available.contains($0.id) }) {
          Text("おすすめのモデルがこのキーの一覧にありません。下の一覧から選んでください。")
        }

        }
      }

      Section {
        if isLoading {
          HStack(spacing: MemoraSpacing.md) {
            MemoraSpinner(color: MemoraPalette.textSecondary)
            Text("モデル一覧を読み込み中…")
              .foregroundStyle(MemoraPalette.textSecondary)
          }
        } else if let loadError {
          Label(loadError, icon: .exclamationmarkTriangle)
            .foregroundStyle(MemoraPalette.textSecondary)
        } else if !hasKey {
          Text("APIキーを保存すると、そのキーで使えるモデルを一覧できます。")
            .foregroundStyle(MemoraPalette.textSecondary)
        }

        ForEach(otherModels, id: \.self) { id in
          row(id: id, title: id, detail: nil)
        }

        if hasKey {
          Button("一覧を更新", icon: .arrowClockwise) {
            Task { await load() }
          }
          .disabled(isLoading)
        }
      } header: {
        MemoraFormHeader {
          Text("このキーで使えるモデル")
        }
      }

      Section {
        HStack {
          TextField("モデルID（例: \(provider.defaultModelID)）", text: $customID)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .onSubmit(useCustomID)
          Button("使う", action: useCustomID)
            .disabled(customID.trimmingCharacters(in: .whitespaces).isEmpty)
        }
      } header: {
        MemoraFormHeader {
          Text("IDを直接入力")
        }
      } footer: {
        MemoraFormFooter {
        Text("新しいモデルが出たときは、各社のドキュメントにあるモデルIDをそのまま入力できます。")

        }
      }
    }
    .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .automatic), prompt: "モデルを検索")
    .navigationTitle("\(provider.label)のモデル")
    .memoraBackButton()
    .task { await load() }
  }

  private func row(id: String, title: String, detail: String?) -> some View {
    Button {
      chooseModel(id: id, name: title)
    } label: {
      HStack(spacing: MemoraSpacing.md) {
        VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
          Text(title)
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
          if let detail {
            Text(detail)
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
          }
        }
        Spacer(minLength: MemoraSpacing.sm)
        if id == model.aiModelID {
          Image(icon: .checkmark, size: MemoraIconMetrics.glyph)
            .foregroundStyle(MemoraPalette.textPrimary)
        }
      }
      .memoraFormRow()
      .frame(minHeight: detail == nil ? MemoraSpacing.rowMinHeight : MemoraSpacing.rowDetailedHeight)
      .contentShape(Rectangle())
    }
    .accessibilityAddTraits(id == model.aiModelID ? .isSelected : [])
    .disabled(!hasKey)
  }

  private func useCustomID() {
    let id = customID.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !id.isEmpty else { return }
    chooseModel(id: id, name: id)
  }

  private func chooseModel(id: String, name: String) {
    guard hasKey else { return }
    if model.aiProvider != provider { model.aiProvider = provider }
    model.aiModelID = id
    model.aiEngine = .cloud
    model.registeredLLMs.registerAndSelect(provider: provider, modelID: id, name: name,
      supportsToolCalling: MemoraModel.knownToRunTools(provider: provider, modelID: id))
    dismiss()
  }

  private func load() async {
    guard hasKey else { return }
    isLoading = true
    loadError = nil
    defer { isLoading = false }
    do {
      available = try await LLMModelListService.fetchModels(for: provider)
    } catch let failure as AIAnswerFailure {
      loadError = failure == .unauthorized ? "キーが受け付けられませんでした。キーを確認してください。" : "一覧を読み込めませんでした。"
    } catch {
      loadError = "一覧を読み込めませんでした。インターネット接続を確認してください。"
    }
  }
}
