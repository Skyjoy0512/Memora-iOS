import SwiftUI

/// Asked once after a recorded calendar meeting is filed into a folder. It
/// never decides for the person: "only this time" writes nothing.
struct AutoFilingOfferSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  var offer: AutoFilingOffer
  @State private var failure: String?

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
          VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
            Text("次回以降も、この定例会の議事録を同じフォルダに追加しますか？")
              .font(MemoraTypography.sectionHeading)
              .fixedSize(horizontal: false, vertical: true)
            Text("「\(offer.folderName)」に保存します。")
              .font(MemoraTypography.secondary)
              .foregroundStyle(MemoraPalette.textSecondary)
          }

          VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
            Label(offer.title, icon: .calendar)
            if let recurrence = offer.recurrenceSummary {
              Label(recurrence, icon: .arrowClockwise)
            }
            Label("カレンダーの同じ定例会だけを対象にします。", icon: .calendar)
          }
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)

          if let failure {
            Label(failure, icon: .exclamationmarkTriangle)
              .font(MemoraTypography.secondary)
              .foregroundStyle(MemoraPalette.danger)
          }

          VStack(spacing: MemoraSpacing.sm) {
            Button("自動追加する") { accept() }
              .buttonStyle(MemoraButtonStyle())
              .accessibilityHint("この定例会の次回以降の議事録を、このフォルダに自動で追加します")
            Button("今回のみ") { dismiss() }
              .buttonStyle(MemoraButtonStyle(emphasis: .secondary))
          }
          .frame(maxWidth: .infinity)

          Text("自動追加はフォルダの設定からいつでも確認・一時停止・解除できます。")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
        .padding(MemoraSpacing.screen)
      }
      .background(MemoraPalette.background)
      .navigationTitle("定例会の保存先")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("閉じる", icon: .xmark) { dismiss() }
        }
      }
    }
    .presentationDetents([.medium, .large])
    .presentationDragIndicator(.visible)
    .interactiveDismissDisabled(false)
  }

  private func accept() {
    guard model.acceptAutoFilingOffer(offer) else {
      failure = "自動追加を保存できませんでした。フォルダの状態を確認してください。"
      InteractionFeedback.shared.send(.error)
      return
    }
    InteractionFeedback.shared.send(.success)
    dismiss()
  }
}
