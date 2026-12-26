import SwiftUI

/// The free allowance used-up sheet. It stays hidden until a server can count
/// and pay for the monthly allowance; nothing here pretends a count is live.
struct ResearchLimitSheet: View {
  var resetsAt: Date
  var monthlyCount: Int
  var webSearchRemaining: Int
  var onChat: () -> Void
  var onUseOwnKey: () -> Void

  @Environment(\.dismiss) private var dismiss

  init(resetsAt: Date = ResearchLimitSheet.nextMonthStart,
       monthlyCount: Int = 3,
       webSearchRemaining: Int = 0,
       onChat: @escaping () -> Void = {},
       onUseOwnKey: @escaping () -> Void = {}) {
    self.resetsAt = resetsAt
    self.monthlyCount = monthlyCount
    self.webSearchRemaining = webSearchRemaining
    self.onChat = onChat
    self.onUseOwnKey = onUseOwnKey
  }

  var body: some View {
    Group {
      if FeatureFlags.isFreeResearchAllowanceEnabled {
        content
      }
    }
    .presentationDetents([.fraction(0.82), .large])
    .presentationDragIndicator(.visible)
    .presentationBackground(MemoraPalette.background)
  }

  private var content: some View {
    ZStack {
      MemoraPalette.background.ignoresSafeArea()
      ScrollView {
        VStack(spacing: MemoraSpacing.xl) {
          MemoraLivingIllustration(illustration: .ink, width: 200)
            .frame(width: 200, height: 150)
          VStack(spacing: MemoraSpacing.sm) {
            Text("今月の無料分を使いました")
              .memoraDrawingTitle()
              .foregroundStyle(MemoraPalette.textPrimary)
              .multilineTextAlignment(.center)
              .accessibilityAddTraits(.isHeader)
            Text(resetText)
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textSecondary)
              .multilineTextAlignment(.center)
          }
          card
          Text("途中まで調べたものは、ワークに残っています。")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, MemoraSpacing.xs)
        }
        .padding(.horizontal, MemoraSpacing.screen)
        .padding(.top, MemoraSpacing.xl)
        .padding(.bottom, MemoraSpacing.xxl)
        .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
        .frame(maxWidth: .infinity)
      }
      .safeAreaInset(edge: .bottom, spacing: 0) {
        Button {
          InteractionFeedback.shared.send(.tap)
          dismiss()
          onChat()
        } label: {
          Text("チャットで聞く")
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(MemoraButtonStyle(height: 52))
        .padding(.horizontal, MemoraSpacing.screen)
        .padding(.top, MemoraSpacing.sm)
        .padding(.bottom, MemoraSpacing.lg)
        .background(MemoraPalette.background)
      }
    }
  }

  private var resetText: String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "ja_JP")
    formatter.calendar = Calendar(identifier: .gregorian)
    formatter.dateFormat = "M月d日"
    return "\(formatter.string(from: resetsAt))に、また\(monthlyCount)回使えます"
  }

  private var card: some View {
    VStack(spacing: 0) {
      actionRow(icon: .chatBubble, title: "チャットで短く聞く",
        subtitle: "Web検索は、あと\(webSearchRemaining)回使えます") {
        dismiss()
        onChat()
      }
      MemoraRowDivider().padding(.horizontal, MemoraSpacing.lg)
      actionRow(icon: .key, title: "自分のキーを使う",
        subtitle: "料金はキーの持ち主に請求されます") {
        dismiss()
        onUseOwnKey()
      }
      if FeatureFlags.isFreeResearchAllowanceEnabled {
        MemoraRowDivider().padding(.horizontal, MemoraSpacing.lg)
        planRow
      }
    }
    .background(MemoraPalette.card)
    .clipShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
  }

  private func actionRow(icon: MemoraIcon, title: String, subtitle: String, action: @escaping () -> Void) -> some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      action()
    } label: {
      HStack(spacing: MemoraSpacing.md) {
        Image(icon: icon, size: 22)
          .foregroundStyle(MemoraPalette.textPrimary)
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          Text(title)
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
          Text(subtitle)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        MemoraDisclosureArrow()
      }
      .padding(.horizontal, MemoraSpacing.lg)
      .padding(.vertical, MemoraSpacing.md)
      .frame(maxWidth: .infinity, minHeight: 68, alignment: .leading)
      .contentShape(Rectangle())
    }
    .buttonStyle(MemoraRowButtonStyle())
    .accessibilityLabel(title)
    .accessibilityValue(subtitle)
  }

  private var planRow: some View {
    HStack(spacing: MemoraSpacing.md) {
      Image(icon: .creditcard, size: 22)
        .foregroundStyle(MemoraPalette.textPrimary)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text("プランに入る")
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
        Text("月の回数が増えます")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      Text("準備中")
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
        .padding(.horizontal, MemoraSpacing.sm)
        .padding(.vertical, MemoraSpacing.xs)
        .background(MemoraPalette.selection, in: Capsule())
    }
    .padding(.horizontal, MemoraSpacing.lg)
    .padding(.vertical, MemoraSpacing.md)
    .frame(minHeight: 68)
    .accessibilityElement(children: .combine)
    .accessibilityLabel("プランに入る、準備中")
  }

  private static var nextMonthStart: Date {
    let calendar = Calendar(identifier: .gregorian)
    let now = Date.now
    let components = calendar.dateComponents([.year, .month], from: now)
    let start = calendar.date(from: components) ?? now
    return calendar.date(byAdding: .month, value: 1, to: start) ?? start
  }
}
