import SwiftUI

/// The number is verified; calls can be placed.
struct CallVerifiedView: View {
  var onContinue: () -> Void

  var body: some View {
    VStack(spacing: 18) {
      Spacer()
      MemoraDoneFlower(width: 232)
      Text("確認できました")
        .font(MemoraTypography.screenTitle.bold())
      Text("電話番号を確認しました。\nMemoraから電話をかけられます。")
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.center)
      Spacer()
      CallPrimaryButton(title: "続ける", action: onContinue)
    }
    .padding(MemoraSpacing.xxl)
    .background(MemoraPalette.background)
    .navigationBarTitleDisplayMode(.inline)
  }
}
