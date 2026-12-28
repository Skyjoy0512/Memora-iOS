import SwiftUI

struct PaywallView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @State private var selectedPlan: MemoraPlan?
  @State private var isLicensePresented = false
  @State private var savedLocalPlan: MemoraPlan?

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          freeCard
            .padding(.top, MemoraSpacing.sm)
            .memoraEnter()

          HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
            Text("これから出るプラン")
              .font(MemoraTypography.sectionHeading)
              .foregroundStyle(MemoraPalette.textPrimary)
              .accessibilityAddTraits(.isHeader)
            Spacer(minLength: MemoraSpacing.sm)
            Text("準備中")
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
              .padding(.horizontal, MemoraSpacing.sm)
              .padding(.vertical, MemoraSpacing.xxs)
              .background(MemoraPalette.selection, in: Capsule())
          }
          .padding(.top, MemoraSpacing.xl)
          .memoraEnter()

          VStack(spacing: MemoraSpacing.md) {
            ForEach(MemoraPlan.allCases) { plan in
              planCard(plan)
            }
          }
          .padding(.top, MemoraSpacing.md)

          licenseRow
            .padding(.top, MemoraSpacing.md)
            .memoraEnter()

          Text("購入・復元は準備中です。端末の設定を変えても課金されません。")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, MemoraSpacing.xs)
            .padding(.top, MemoraSpacing.lg)
            .memoraEnter()

          localPlanCard
            .padding(.top, MemoraSpacing.lg)
            .memoraEnter()

          availableNowCard
            .padding(.top, MemoraSpacing.lg)
            .memoraEnter()
        }
        .padding(.horizontal, MemoraSpacing.lg)
        .padding(.bottom, MemoraSpacing.section)
      }
      .background(MemoraPalette.background)
      .scrollBounceBehavior(.basedOnSize)
      .navigationTitle("プラン")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .topBarLeading) {
          ToolbarIconButton("戻る", icon: .chevronLeft) { dismiss() }
        }
      }
      .onAppear { selectedPlan = model.plan }
      .sheet(isPresented: $isLicensePresented) {
        NavigationStack {
          LicenseActivationView(isSheetRoot: true)
            .toolbar {
              ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
                ToolbarIconButton("閉じる", icon: .xmark) { isLicensePresented = false }
              }
            }
        }
      }
    }
    .memoraScreenEntrance()
  }

  private var currentPlan: MemoraPlan? {
    model.effectivePlan
  }

  private func isCurrent(_ plan: MemoraPlan?) -> Bool {
    currentPlan == plan
  }

  private var freeCard: some View {
    let current = isCurrent(nil)
    return VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
        Text("無料")
          .font(MemoraTypography.sectionHeading)
          .foregroundStyle(MemoraPalette.textPrimary)
        Spacer(minLength: MemoraSpacing.sm)
        Text("¥0")
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
      }
      HStack(alignment: .bottom, spacing: MemoraSpacing.sm) {
        Text("録音と文字起こし、端末内AIの要約。")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: MemoraSpacing.sm)
        if current {
          Text("今のプラン")
            .font(MemoraTypography.metadata.weight(.semibold))
            .foregroundStyle(MemoraPalette.textPrimary)
        }
      }
    }
    .padding(.horizontal, MemoraSpacing.lg)
    .padding(.vertical, MemoraSpacing.md)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    .overlay {
      if selectedPlan == nil {
        RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous)
          .strokeBorder(MemoraPalette.textPrimary, lineWidth: 1.5)
      }
    }
    .accessibilityElement(children: .combine)
  }

  private func planCard(_ plan: MemoraPlan) -> some View {
    let selected = selectedPlan == plan
    return Button {
      selectedPlan = plan
      InteractionFeedback.shared.send(.selection)
    } label: {
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
          Text(plan.label)
            .font(MemoraTypography.sectionHeading)
            .foregroundStyle(MemoraPalette.textPrimary)
          Spacer(minLength: MemoraSpacing.sm)
          Text(plan.priceLabel)
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
            .monospacedDigit()
        }
        HStack(alignment: .bottom, spacing: MemoraSpacing.sm) {
          Text(planDescription(plan))
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
          Spacer(minLength: MemoraSpacing.sm)
          if isCurrent(plan) {
            Text("今のプラン")
              .font(MemoraTypography.metadata.weight(.semibold))
              .foregroundStyle(MemoraPalette.textPrimary)
              .fixedSize(horizontal: true, vertical: false)
          }
        }
      }
      .padding(.horizontal, MemoraSpacing.lg)
      .padding(.vertical, MemoraSpacing.md)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
      .overlay {
        if selected {
          RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous)
            .strokeBorder(MemoraPalette.textPrimary, lineWidth: 1.5)
        }
      }
      .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(selected ? .isSelected : [])
    .accessibilityIdentifier("plan.option.\(plan.rawValue)")
  }

  private func planDescription(_ plan: MemoraPlan) -> String {
    switch plan {
    case .light:
      "AIの要約と質問が使える。月\(plan.monthlyCredits.formatted())クレジット"
    case .pro:
      "長い会議もクラウドで正確に。月\(plan.monthlyCredits.formatted())クレジット"
    case .unlimited:
      "会議の多い人に。月\(plan.monthlyCredits.formatted())クレジット"
    case .team:
      "チームで同じ議事録を見る"
    }
  }

  private var licenseRow: some View {
    Button {
      isLicensePresented = true
    } label: {
      MemoraMenuRowContent {
        HStack(spacing: MemoraSpacing.md) {
          Image(icon: .key, size: 22)
            .foregroundStyle(MemoraPalette.textPrimary)
            .frame(width: MemoraIconMetrics.slot)
            .accessibilityHidden(true)
          Text("会社のライセンスを入れる")
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
        }
      }
      .padding(.horizontal, MemoraSpacing.lg)
      .padding(.vertical, MemoraSpacing.xs)
      .frame(minHeight: 52)
      .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    }
    .buttonStyle(MemoraRowButtonStyle())
  }

  private var localPlanCard: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
        Text("このiPhoneの設定")
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
        Spacer(minLength: MemoraSpacing.sm)
        Text(model.plan?.label ?? "無料")
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textSecondary)
      }
      .padding(.horizontal, MemoraSpacing.lg)
      .frame(minHeight: 52)
      .accessibilityElement(children: .combine)
      .accessibilityIdentifier("plan.saved")

      if let license = model.activeLicense {
        MemoraRowDivider(leadingInset: MemoraSpacing.lg, trailingInset: MemoraSpacing.lg)
        HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
          Text("適用中の法人ライセンス")
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
          Spacer(minLength: MemoraSpacing.sm)
          Text("\(license.plan.label)（\(license.company)）")
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textSecondary)
            .multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, MemoraSpacing.lg)
        .frame(minHeight: 52)
      }

      #if DEBUG
      MemoraRowDivider(leadingInset: MemoraSpacing.lg, trailingInset: MemoraSpacing.lg)

      Button("このiPhoneの設定に保存") {
        guard let selectedPlan else { return }
        model.choosePlan(selectedPlan)
        savedLocalPlan = selectedPlan
        model.announce("このiPhoneの設定を更新しました。")
      }
      .font(MemoraTypography.rowTitle)
      .foregroundStyle(MemoraPalette.textPrimary)
      .frame(maxWidth: .infinity, minHeight: 52)
      .contentShape(Rectangle())
      .buttonStyle(MemoraRowButtonStyle())
      .disabled(selectedPlan == nil || model.plan == selectedPlan)
      .accessibilityIdentifier("plan.chooseLocal")

      if let savedLocalPlan, savedLocalPlan == selectedPlan, model.plan == selectedPlan {
        Text("このiPhoneの設定を更新しました。")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .padding(.horizontal, MemoraSpacing.lg)
          .padding(.bottom, MemoraSpacing.md)
      }

      if model.plan != nil {
        MemoraRowDivider(leadingInset: MemoraSpacing.lg, trailingInset: MemoraSpacing.lg)
        Button("無料プランに戻す", role: .destructive) {
          model.choosePlan(nil)
          selectedPlan = nil
          savedLocalPlan = nil
        }
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.danger)
        .frame(maxWidth: .infinity, minHeight: 52)
        .buttonStyle(.plain)
      }
      #endif
    }
    .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    .clipShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
  }

  private var availableNowCard: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      Text("いま利用できること")
        .font(MemoraTypography.secondary.weight(.semibold))
        .foregroundStyle(MemoraPalette.textPrimary)
        .accessibilityAddTraits(.isHeader)
      Text("録音と端末内の文字起こし")
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textPrimary)
      Text("対応端末のAI、または自分のAPIキーを使った要約・Ask AI")
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textPrimary)
        .fixedSize(horizontal: false, vertical: true)
      Text("自分のAPIキーではMemoraのクレジットを使いません。API利用料は提供元の条件に従います。AIクレジットには月間上限があります。チームの上限は1人ごとです。")
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.top, MemoraSpacing.xs)
    }
    .padding(MemoraSpacing.lg)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
  }
}
