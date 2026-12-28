import SwiftUI

/// The real context a selected model is given, and a place to correct it for a
/// custom endpoint or a model whose published limits changed. Values are stored
/// locally; nothing here contacts a provider.
struct ModelCapabilitiesView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var contextText = ""
  @State private var outputText = ""
  @State private var requestText = ""
  @State private var saved = false
  @State private var showsDetails = false

  private var llm: LLMSelection { model.askAIConfiguration.llm }
  private var capabilities: ModelCapabilities { ModelCapabilityRegistry.capabilities(for: llm) }
  private var overrideKey: String { ModelCapabilityOverrides.key(provider: llm.provider, modelID: llm.modelID) }

  var body: some View {
    MemoraForm {
      Section {
        VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
          Text("長い会議もそのまま読めます")
            .font(MemoraTypography.rowTitle)
            .foregroundStyle(MemoraPalette.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
          Text("選んだモデルに合わせて、参照できる長さを自動で整えます。")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
          Button {
            InteractionFeedback.shared.send(.tap)
            withAnimation(reduceMotion ? nil : MemoraMotion.control) {
              showsDetails.toggle()
            }
          } label: {
            HStack(spacing: MemoraSpacing.sm) {
              Text("くわしく")
                .font(MemoraTypography.secondary.weight(.semibold))
                .foregroundStyle(MemoraPalette.textPrimary)
              Spacer(minLength: MemoraSpacing.sm)
              MemoraOpenArrow(isOpen: showsDetails)
            }
            .frame(minHeight: MemoraSpacing.touchTarget)
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .accessibilityLabel("くわしく")
          .accessibilityValue(showsDetails ? "開いています" : "閉じています")
          .accessibilityIdentifier("modelCapabilities.details")
        }
        .memoraFormRow()
      } header: {
        MemoraFormHeader {
          SettingsSectionTitle("選択中のモデル")
        }
      }

      if showsDetails {
        Section {
          labeled("モデル", llm.modelLabel)
          labeled("一度に読める長さ", "\(capabilities.contextWindowTokens.formatted()) tokens")
          labeled("一度に書ける長さ", "\(capabilities.maximumOutputTokens.formatted()) tokens")
          labeled("依頼の上限", ByteCountFormatter.string(fromByteCount: Int64(capabilities.maximumRequestBytes), countStyle: .file))
          labeled("情報の出どころ", sourceLabel(capabilities.source))
        } header: {
          MemoraFormHeader {
            SettingsSectionTitle("このモデルの数値")
          }
        } footer: {
          MemoraFormFooter {
            Text("提供元の資料をもとにした目安です。実際の上限は変わることがあります。")
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
              .fixedSize(horizontal: false, vertical: true)
          }
        }

        Section {
          ForEach(ContextTaskKind.allCases, id: \.rawValue) { task in
            let budget = TokenBudgetManager.budget(capabilities: capabilities, task: task)
            VStack(alignment: .leading, spacing: 2) {
              HStack {
                Text(task.label)
                Spacer()
                Text("入力 \(budget.inputTokens.formatted()) / 出力 \(budget.outputTokens.formatted()) tokens")
                  .foregroundStyle(.secondary)
              }
              if let cost = budget.estimatedCostUSD {
                Text("目安 $\(String(format: "%.3f", cost))")
                  .font(MemoraTypography.metadata)
                  .foregroundStyle(.tertiary)
              }
            }.memoraFormRow()
          }
        } header: {
          MemoraFormHeader {
            SettingsSectionTitle("このモデルで使う予算")
          }
        } footer: {
          MemoraFormFooter {
            Text("入力できる量は、一度に読める長さから出力の分と余白を引いた範囲です。日本語は1文字を1トークンとして安全側に見積もります。")
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
              .fixedSize(horizontal: false, vertical: true)
          }
        }

        Section {
          numberField("コンテキスト（tokens）", text: $contextText)
          numberField("最大出力（tokens）", text: $outputText)
          numberField("リクエスト上限（bytes）", text: $requestText)
          Button("このモデルに適用") { apply() }
            .disabled(contextText.isEmpty && outputText.isEmpty && requestText.isEmpty)
          Button("既定に戻す", role: .destructive) { reset() }
            .disabled(!ModelCapabilityOverrides.stored().keys.contains(overrideKey))
          if saved { Text("保存しました。次の依頼から使います。").foregroundStyle(.secondary) }
        } header: {
          MemoraFormHeader {
            SettingsSectionTitle("上限を調整")
          }
        } footer: {
          MemoraFormFooter {
            Text("自分で登録したモデルや独自の接続先は、ここで読める長さを決められます。値を上げても上限は有限のままです。")
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
              .fixedSize(horizontal: false, vertical: true)
          }
        }
      }
    }
    .navigationTitle("モデルの上限")
    .navigationBarTitleDisplayMode(.inline)
    .memoraBackButton()
    .onAppear(perform: load)
  }

  private func labeled(_ title: String, _ value: String) -> some View {
    HStack {
      Text(title)
      Spacer()
      Text(value).foregroundStyle(.secondary).multilineTextAlignment(.trailing)
    }
  }

  private func numberField(_ title: String, text: Binding<String>) -> some View {
    TextField(title, text: text)
      .keyboardType(.numberPad)
      .multilineTextAlignment(.trailing)
  }

  private func load() {
    if let override = ModelCapabilityOverrides.stored()[overrideKey] {
      contextText = override.contextWindowTokens.map(String.init) ?? ""
      outputText = override.maximumOutputTokens.map(String.init) ?? ""
      requestText = override.maximumRequestBytes.map(String.init) ?? ""
    } else {
      contextText = String(capabilities.contextWindowTokens)
      outputText = String(capabilities.maximumOutputTokens)
      requestText = String(capabilities.maximumRequestBytes)
    }
  }

  private func apply() {
    var overrides = ModelCapabilityOverrides.stored()
    let override = ModelCapabilityOverride(
      contextWindowTokens: Int(contextText),
      maximumOutputTokens: Int(outputText),
      maximumRequestBytes: Int(requestText))
    guard override.applying(to: capabilities) != nil else {
      saved = false
      return
    }
    overrides[overrideKey] = override
    ModelCapabilityOverrides.save(overrides)
    saved = true
    load()
  }

  private func reset() {
    var overrides = ModelCapabilityOverrides.stored()
    overrides.removeValue(forKey: overrideKey)
    ModelCapabilityOverrides.save(overrides)
    saved = true
    load()
  }

  private func sourceLabel(_ source: ModelCapabilities.Source) -> String {
    switch source {
    case .declared: "アプリの標準値"
    case .providerAPI: "提供元の資料で確認"
    case .userOverride: "このiPhoneで調整"
    case .bridgeReported: "Macから取得"
    case .conservative: "安全側の標準値"
    }
  }
}
