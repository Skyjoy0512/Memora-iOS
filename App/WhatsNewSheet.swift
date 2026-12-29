import SwiftUI

/// The one-time "what's new" sheet shown after an update. It can also be opened
/// from Settings › ヘルプと規約 › 新しくなったこと.
struct WhatsNewSheet: View {
  @Environment(\.dismiss) private var dismiss

  static let version = 2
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
          MemoraTonePanel(tone: .suna, illustration: .gift, title: "Memoraが\n新しくなりました", minHeight: 280)
            .padding(.top, MemoraSpacing.xl)
            .memoraEnter()

          VStack(alignment: .leading, spacing: MemoraSpacing.xl) {
            featureRow(icon: .folder, tone: .sora, title: "フォルダに色がつきました",
                       detail: "どの画面でも、同じ色と絵です")
            featureRow(icon: .mic, tone: .tsuchi, title: "録音中が見やすくなりました",
                       detail: "画面全体が、フォルダの色になります")
            featureRow(icon: .journal, tone: .ha, title: "ジャーナルに色と写真が入ります",
                       detail: "1日が、1枚の流れで見られます")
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

  private func featureRow(icon: MemoraIcon, tone: MemoraTone, title: String, detail: String) -> some View {
    HStack(alignment: .center, spacing: MemoraSpacing.lg) {
      Image(icon: icon, size: 26)
        .frame(width: 50, height: 50)
        .memoraTone(tone, radius: 14)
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
