import SwiftUI

struct PresentationPreflightRequest: Identifiable, Equatable {
  var id = UUID()
  var title: String
  var purpose: String
  var audience: String
  var slideCount: Int
}

struct PresentationPreflightDecision: Equatable {
  var purpose: String
  var audience: String
  var suppressFuture: Bool
}

enum PresentationPreflightSettings {
  static let suppressKey = "memora.presentation.preflight.suppress"
}

extension MemoraModel {
  /// One-screen confirmation before creating slides. Returning nil means cancel.
  func requestPresentationPreflight(title: String, purpose: String, audience: String,
                                    slideCount: Int) async -> PresentationPreflightDecision? {
    if UserDefaults.standard.bool(forKey: PresentationPreflightSettings.suppressKey) {
      return PresentationPreflightDecision(purpose: purpose, audience: audience, suppressFuture: true)
    }
    return await withCheckedContinuation { continuation in
      presentationPreflightContinuation = continuation
      presentationPreflightRequest = PresentationPreflightRequest(
        title: title, purpose: purpose, audience: audience, slideCount: slideCount)
    }
  }

  func finishPresentationPreflight(purpose: String, audience: String, suppressFuture: Bool) {
    if suppressFuture {
      UserDefaults.standard.set(true, forKey: PresentationPreflightSettings.suppressKey)
    }
    let continuation = presentationPreflightContinuation
    presentationPreflightContinuation = nil
    presentationPreflightRequest = nil
    continuation?.resume(returning: PresentationPreflightDecision(
      purpose: purpose.trimmingCharacters(in: .whitespacesAndNewlines),
      audience: audience.trimmingCharacters(in: .whitespacesAndNewlines),
      suppressFuture: suppressFuture))
  }

  func cancelPresentationPreflight() {
    let continuation = presentationPreflightContinuation
    presentationPreflightContinuation = nil
    presentationPreflightRequest = nil
    continuation?.resume(returning: nil)
  }
}

struct PresentationPreflightSheet: View {
  @Environment(MemoraModel.self) private var model
  let request: PresentationPreflightRequest
  @State private var purpose: String
  @State private var audience: String

  init(request: PresentationPreflightRequest) {
    self.request = request
    _purpose = State(initialValue: request.purpose)
    _audience = State(initialValue: request.audience)
  }

  var body: some View {
    NavigationStack {
      Form {
        Section("作成前の確認") {
          LabeledContent("資料名", value: request.title.isEmpty ? "無題" : request.title)
          LabeledContent("スライド枚数", value: "\(request.slideCount)枚")
        }
        Section("何を伝える資料か") {
          TextField("目的", text: $purpose, axis: .vertical)
            .lineLimit(1...4)
            .accessibilityIdentifier("presentation.preflight.purpose")
        }
        Section("誰に見せるか") {
          TextField("対象読者", text: $audience, axis: .vertical)
            .lineLimit(1...3)
            .accessibilityIdentifier("presentation.preflight.audience")
        }
        Section {
          Button("この内容で作成") {
            model.finishPresentationPreflight(purpose: purpose, audience: audience, suppressFuture: false)
          }
          .accessibilityIdentifier("presentation.preflight.proceed")
          Button("おまかせ（今後確認しない）") {
            model.finishPresentationPreflight(purpose: purpose, audience: audience, suppressFuture: true)
          }
          .accessibilityIdentifier("presentation.preflight.auto")
        } footer: {
          Text("「おまかせ」を選ぶと、次回からこの確認を省略します。内容は作成後の編集画面でも直せます。")
        }
      }
      .navigationTitle("資料を作成")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          ToolbarIconButton("キャンセル", icon: .xmark) { model.cancelPresentationPreflight() }
        }
      }
    }
    .interactiveDismissDisabled()
  }
}
