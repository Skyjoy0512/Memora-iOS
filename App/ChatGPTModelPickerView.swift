import SwiftUI

/// The models the signed-in ChatGPT account offers, and a way to sign out.
struct ChatGPTModelPickerView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @State private var options: [LLMModelOption] = []
  @State private var isLoading = false
  @State private var failure: String?
  @State private var asksToSignOut = false

  private var current: RegisteredLLM? { model.registeredLLMs.models.first(where: \.isChatGPTPlan) }

  var body: some View {
    MemoraForm {
      Section {
        if isLoading {
          HStack(spacing: MemoraSpacing.md) {
            MemoraSpinner(color: MemoraPalette.textSecondary)
            Text("モデルを読み込んでいます")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textSecondary)
          }
          .frame(minHeight: MemoraSpacing.touchTarget)
        }
        if let failure {
          Text(failure)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
          Button("もう一度読み込む") { Task { await load() } }
            .font(MemoraTypography.body)
            .frame(minHeight: MemoraSpacing.touchTarget)
        }
        ForEach(options) { option in
          Button {
            model.useChatGPTPlan(option)
            InteractionFeedback.shared.send(.selection)
            dismiss()
          } label: {
            HStack(spacing: MemoraSpacing.md) {
              Text(option.name)
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textPrimary)
              Spacer(minLength: MemoraSpacing.sm)
              if option.id == current?.modelID {
                Image(icon: .checkmark, size: MemoraIconMetrics.glyph)
                  .foregroundStyle(MemoraPalette.textPrimary)
                  .accessibilityHidden(true)
              }
            }
            .frame(minHeight: MemoraSpacing.touchTarget)
            .contentShape(Rectangle())
          }
          .buttonStyle(MemoraRowButtonStyle())
          .accessibilityAddTraits(option.id == current?.modelID ? .isSelected : [])
        }
      } footer: {
        MemoraFormFooter {
          Text("使った分は、ChatGPTの契約で使える量から引かれます。連携サービスを動かす依頼には使えません。")
        }
      }
      Section {
        Button("ログアウト", role: .destructive) { asksToSignOut = true }
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.danger)
          .frame(minHeight: MemoraSpacing.touchTarget)
      }
    }
    .navigationTitle("ChatGPTのモデル")
    .navigationBarTitleDisplayMode(.inline)
    .memoraBackButton()
    .task { await load() }
    .alert("ChatGPTからログアウトしますか？", isPresented: $asksToSignOut) {
      Button("ログアウト", role: .destructive) {
        Task {
          await model.signOutOfChatGPT()
          dismiss()
        }
      }
      Button("やめる", role: .cancel) {}
    } message: {
      Text("作った要約は消えません。これからの要約は、ほかのAIで作ります。")
    }
  }

  private func load() async {
    guard !isLoading else { return }
    isLoading = true
    failure = nil
    defer { isLoading = false }
    do {
      options = try await model.loadChatGPTPlanModels()
    } catch is CancellationError {
    } catch let reason as AIAnswerFailure {
      failure = reason.message
    } catch {
      failure = AIAnswerFailure.chatGPTSignInNeeded.message
    }
  }
}
