import SwiftUI

/// Paste a key, and the app finds the company, checks that it works and picks
/// a model. The person never has to know a model id or an address.
struct AIKeyConnectSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.openURL) private var openURL
  @State private var key = ""
  @State private var chosen: LLMProvider?
  @State private var step = Step.editing
  @State private var failure: String?
  @State private var connection: Task<Void, Never>?

  private enum Step: Equatable {
    case editing
    case checking
    case connected(LLMProvider)
  }

  private var match: AIKeyDetector.Match { AIKeyDetector.match(key) }
  private var isKey: Bool { AIKeyDetector.looksLikeKey(key) }

  private var provider: LLMProvider? {
    if case .known(let provider) = match { return provider }
    return chosen
  }

  /// The companies to choose from, only while the app cannot tell.
  private var candidates: [LLMProvider] {
    guard isKey else { return [] }
    return switch match {
    case .known: []
    case .ambiguous(let providers): providers
    case .unknown: LLMProvider.allCases.filter { $0 != .openCodeGo }
    }
  }

  var body: some View {
    NavigationStack {
      Group {
        if case .connected(let provider) = step {
          AIKeyConnectedView(provider: provider) { dismiss() }
        } else {
          form
        }
      }
      .navigationTitle(isConnected ? "" : "キーを貼る")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        if !isConnected {
          ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
            ToolbarIconButton("やめる", icon: .xmark) { dismiss() }
          }
        }
      }
    }
    .memoraSheet(MemoraSheetConfiguration(detents: [.large]))
    .interactiveDismissDisabled(step == .checking)
    .onDisappear { connection?.cancel() }
    #if DEBUG
    .onAppear { if DebugUIPreview.isRequested("ai-connected-fixture") { step = .connected(.openCode) } }
    #endif
  }

  private var isConnected: Bool {
    if case .connected = step { return true }
    return false
  }

  private var form: some View {
    MemoraForm {
      Section {
        HStack(spacing: MemoraSpacing.sm) {
          SecureField("ここにキーを貼る", text: $key)
            .font(MemoraTypography.body)
            .textContentType(.password)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .accessibilityIdentifier("settings.ai.connect.key")
          if key.isEmpty {
            // The system's own button reads the clipboard only when tapped and
            // needs no permission question.
            PasteButton(payloadType: String.self) { strings in
              key = AIKeyDetector.clean(strings.first ?? "")
            }
            .labelStyle(.titleOnly)
            .buttonBorderShape(.capsule)
          } else {
            Button("消す") { key = "" }
              .font(MemoraTypography.secondary)
              .foregroundStyle(MemoraPalette.textSecondary)
              .buttonStyle(.plain)
              .frame(minWidth: MemoraSpacing.touchTarget, minHeight: MemoraSpacing.touchTarget)
          }
        }
        .frame(minHeight: MemoraSpacing.rowMinHeight)
        // The line under the field starts at the field, not at "消す".
        .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
        if case .known(let provider) = match, isKey {
          AIServiceRow(title: "\(provider.label)のキーです", detail: "最後の4文字 \(AIKeyDetector.clean(key).suffix(4))") {
            ProviderLogo(provider: provider, size: MemoraIconMetrics.touchTarget)
          }
          .accessibilityIdentifier("settings.ai.connect.detected")
        }
      } footer: {
        MemoraFormFooter {
          Text("キーはiPhoneの安全な場所にしまいます。料金は、キーを作った会社から請求されます。")
        }
      }
      .disabled(step == .checking)

      if !candidates.isEmpty {
        Section {
          ForEach(candidates) { option in
            Button {
              chosen = option
              failure = nil
              InteractionFeedback.shared.send(.selection)
            } label: {
              AIServiceRow(title: option.label, detail: option.company == option.label ? nil : option.company,
                           trailing: chosen == option ? .check : .none) {
                ProviderLogo(provider: option, size: MemoraIconMetrics.touchTarget)
              }
            }
            .buttonStyle(MemoraRowButtonStyle())
          }
        } header: {
          MemoraFormHeader { Text("どの会社のキーですか？") }
        } footer: {
          MemoraFormFooter {
            Text("キーの形だけでは見分けられません。ほかの会社へ送らないよう、選んでください。")
          }
        }
        .disabled(step == .checking)
      }

      Section {
        Button(action: connect) {
          HStack(spacing: MemoraSpacing.sm) {
            if step == .checking { MemoraSpinner(color: MemoraPalette.actionLabel) }
            Text(step == .checking ? "確かめています" : "つなぐ")
          }
          .frame(maxWidth: .infinity)
        }
        .buttonStyle(MemoraButtonStyle(height: 52))
        .disabled(!isKey || provider == nil || step == .checking)
        .accessibilityIdentifier("settings.ai.connect.start")
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets())
        .listRowSeparator(.hidden)
      } footer: {
        if let failure {
          MemoraFormFooter {
            Text(failure)
              .foregroundStyle(MemoraPalette.danger)
              .fixedSize(horizontal: false, vertical: true)
              .accessibilityIdentifier("settings.ai.connect.failure")
          }
        }
      }

      if !isKey {
        Section {
          ForEach([LLMProvider.openCode, .openAI, .anthropic, .google, .deepSeek]) { option in
            Button { openURL(option.keyConsoleURL) } label: {
              HStack(spacing: MemoraSpacing.md) {
                ProviderLogo(provider: option, size: MemoraIconMetrics.slot)
                Text(option.label)
                  .font(MemoraTypography.body)
                  .foregroundStyle(MemoraPalette.textPrimary)
                Spacer(minLength: MemoraSpacing.sm)
                Image(icon: .arrowUpRightSquare, size: MemoraIconMetrics.glyph)
                  .foregroundStyle(MemoraPalette.textSecondary)
                  .accessibilityHidden(true)
              }
              .frame(minHeight: MemoraSpacing.touchTarget)
              .contentShape(Rectangle())
            }
            .buttonStyle(MemoraRowButtonStyle())
            .accessibilityHint("Webの画面を開きます")
          }
        } header: {
          MemoraFormHeader { Text("キーを作る") }
        } footer: {
          MemoraFormFooter {
            Text("OpenCodeは、残高を足すか、月額のOpenCode Goを契約してからキーを作ります。")
          }
        }
      }
    }
    .onChange(of: key) { _, _ in
      chosen = nil
      failure = nil
    }
  }

  private func connect() {
    guard let provider, isKey, step != .checking else { return }
    step = .checking
    failure = nil
    connection = Task {
      do {
        let connected = try await model.connectAI(key: key, provider: provider)
        guard !Task.isCancelled else { return }
        key = ""
        InteractionFeedback.shared.send(.success)
        step = .connected(connected)
      } catch is CancellationError {
        step = .editing
      } catch {
        step = .editing
        failure = Self.message(for: error, provider: provider)
      }
    }
  }

  /// Says what to do next, in the words of this screen. A declined permission
  /// needs no message: the person just decided it.
  static func message(for error: any Error, provider: LLMProvider) -> String? {
    if error is URLError { return "通信できませんでした。電波を確かめて、もう一度押してください。" }
    guard let failure = error as? AIAnswerFailure else {
      return "確かめられませんでした。少し待って、もう一度押してください。"
    }
    switch failure {
    case .consentDenied, .cancelled:
      return nil
    case .unauthorized:
      return "このキーは使えませんでした。キーが最後まで入っているか、\(provider.company)の画面でキーを消していないかを確かめてください。"
    case .outOfCredits:
      return "\(provider.label)の残高がありません。残高を足してから、もう一度押してください。"
    case .missingKey:
      return "キーをiPhoneにしまえませんでした。ロックを外して、もう一度押してください。"
    case .modelUnavailable:
      return "このキーで使えるモデルがありませんでした。\(provider.company)の画面で、キーの設定を確かめてください。"
    default:
      return "\(provider.label)につながりませんでした。少し待って、もう一度押してください。"
    }
  }
}
