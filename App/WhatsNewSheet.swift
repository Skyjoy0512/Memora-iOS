import SwiftUI

/// The one-time "what's new" sheet shown after an update. It can also be opened
/// from Settings › ヘルプと規約 › 新しくなったこと.
struct WhatsNewSheet: View {
  @Environment(\.dismiss) private var dismiss

  static let version = 1
  static let seenVersionKey = "memora.whatsNew.seenVersion"

  /// True until this version has been shown once on this iPhone.
  static var shouldPresent: Bool {
    UserDefaults.standard.integer(forKey: seenVersionKey) < version
  }

  static func markSeen() {
    UserDefaults.standard.set(version, forKey: seenVersionKey)
  }

  var body: some View {
    VStack(spacing: 0) {
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          MemoraLivingIllustration(illustration: .gift, width: 200)
            .frame(maxWidth: .infinity)
            .padding(.top, MemoraSpacing.xl)

          Text("Memoraが新しくなりました")
            .memoraDrawingTitle()
            .foregroundStyle(MemoraPalette.textPrimary)
            .accessibilityAddTraits(.isHeader)
            .padding(.top, MemoraSpacing.xl)
            .padding(.horizontal, MemoraSpacing.sm)

          VStack(alignment: .leading, spacing: MemoraSpacing.xl) {
            featureRow(icon: .pencil, title: "絵とアイコンを描き直しました",
                       detail: "ぜんぶ、同じ手描きの線です")
            featureRow(icon: .mic, title: "録音中の画面が見やすくなりました",
                       detail: "話すと、声の線が動きます")
            featureRow(icon: .magnifyingglass, title: "検索から、そのまま聞けます",
                       detail: "言葉を入れて「Memoraに聞く」")
          }
          .padding(.top, MemoraSpacing.xl)
          .padding(.horizontal, MemoraSpacing.sm)
        }
        .padding(.horizontal, MemoraSpacing.lg)
        .padding(.bottom, MemoraSpacing.xxl)
      }
      .scrollBounceBehavior(.basedOnSize)

      Button("はじめる") {
        finish()
      }
      .buttonStyle(MemoraButtonStyle(height: 52))
      .padding(.horizontal, MemoraSpacing.xl)
      .padding(.bottom, MemoraSpacing.xxl)
    }
    .background(MemoraPalette.background)
    .memoraSheet(MemoraSheetConfiguration(detents: [.fraction(0.82)], showsDragIndicator: true))
    .onDisappear { Self.markSeen() }
  }

  private func featureRow(icon: MemoraIcon, title: String, detail: String) -> some View {
    HStack(alignment: .top, spacing: MemoraSpacing.md) {
      Image(icon: icon, size: 26)
        .foregroundStyle(MemoraPalette.textPrimary)
        .frame(width: 30, height: 30)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
        Text(title)
          .font(MemoraTypography.rowTitle)
          .foregroundStyle(MemoraPalette.textPrimary)
          .fixedSize(horizontal: false, vertical: true)
        Text(detail)
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
      }
    }
    .accessibilityElement(children: .combine)
    .memoraEnter()
  }

  private func finish() {
    Self.markSeen()
    dismiss()
  }
}
