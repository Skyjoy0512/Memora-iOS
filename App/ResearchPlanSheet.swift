import SwiftUI

/// Reviews and edits a research plan before work starts. The sheet only
/// prepares a normal `WebResearchReport`; it does not add another runner.
struct ResearchPlanSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var draft: ResearchPlan.Draft
  @State private var isEditingPlan = false
  @State private var failure: String?
  @State private var isStarting = false

  init(plan: ResearchPlan.Draft) {
    _draft = State(initialValue: plan)
  }

  var body: some View {
    ZStack {
      MemoraPalette.background.ignoresSafeArea()
      ScrollView {
        VStack(alignment: .leading, spacing: MemoraSpacing.xl) {
          header
          Text(draft.query)
            .font(MemoraTypography.sectionHeading)
            .foregroundStyle(MemoraPalette.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
          planSection
          adjustSection
        }
        .padding(.horizontal, MemoraSpacing.screen)
        .padding(.top, MemoraSpacing.md)
        .padding(.bottom, MemoraSpacing.xxl)
        .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
        .frame(maxWidth: .infinity)
      }
      .safeAreaInset(edge: .bottom, spacing: 0) {
        Button {
          start()
        } label: {
          HStack(spacing: MemoraSpacing.sm) {
            if isStarting { MemoraSpinner(size: 18, color: MemoraPalette.actionLabel) }
            Text("調べ始める")
          }
          .frame(maxWidth: .infinity)
        }
        .buttonStyle(MemoraButtonStyle(height: 52))
        .disabled(isStarting)
        .padding(.horizontal, MemoraSpacing.screen)
        .padding(.top, MemoraSpacing.sm)
        .padding(.bottom, MemoraSpacing.lg)
        .background(MemoraPalette.background)
      }
    }
    .presentationDetents([.fraction(0.96), .large])
    .presentationDragIndicator(.visible)
    .presentationBackground(MemoraPalette.background)
    .alert("調べ始められませんでした", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
      Button("閉じる", role: .cancel) { failure = nil }
    } message: {
      Text(failure ?? "")
    }
  }

  private var header: some View {
    ZStack {
      Text("くわしく調べる")
        .font(MemoraTypography.rowTitle)
        .foregroundStyle(MemoraPalette.textPrimary)
        .accessibilityAddTraits(.isHeader)
      HStack {
        Button {
          InteractionFeedback.shared.send(.tap)
          dismiss()
        } label: {
          Image(icon: .xmark, size: MemoraIconMetrics.glyph)
            .foregroundStyle(MemoraPalette.textPrimary)
            .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
            .contentShape(Circle())
            .memoraGlass(in: Circle(), interactive: true, backed: false)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("閉じる")
        Spacer(minLength: MemoraSpacing.touchTarget)
      }
    }
  }

  private var planSection: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      sectionTitle("この順で調べます")
      VStack(spacing: 0) {
        ForEach(Array(draft.steps.enumerated()), id: \.element.id) { index, step in
          if isEditingPlan {
            editableStep(index: index, step: step)
          } else {
            stepRow(index: index, step: step)
          }
          if index < draft.steps.count - 1 {
            MemoraRowDivider().padding(.horizontal, MemoraSpacing.lg)
          }
        }
      }
      .background(MemoraPalette.card)
      .clipShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    }
  }

  private func stepRow(index: Int, step: ResearchPlan.Step) -> some View {
    HStack(alignment: .top, spacing: MemoraSpacing.md) {
      Text("\(index + 1)")
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textSecondary)
        .monospacedDigit()
        .frame(width: MemoraSpacing.lg, alignment: .leading)
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text(displayTitle(step, index: index))
          .font(MemoraTypography.rowTitle)
          .foregroundStyle(MemoraPalette.textPrimary)
          .fixedSize(horizontal: false, vertical: true)
        Text(step.detail)
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .padding(.horizontal, MemoraSpacing.lg)
    .padding(.vertical, MemoraSpacing.md)
    .frame(maxWidth: .infinity, minHeight: 68, alignment: .leading)
  }

  private func editableStep(index: Int, step: ResearchPlan.Step) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      HStack(spacing: MemoraSpacing.sm) {
        Text("\(index + 1)")
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textSecondary)
          .monospacedDigit()
          .frame(width: MemoraSpacing.lg, alignment: .leading)
        TextField("手順の名前", text: Binding(
          get: { draft.steps.indices.contains(index) ? displayTitle(draft.steps[index], index: index) : "" },
          set: { value in
            guard draft.steps.indices.contains(index) else { return }
            draft.steps[index].title = value
            rebuildQuery(at: index)
          }
        ))
        .font(MemoraTypography.rowTitle)
        .accessibilityLabel("手順\(index + 1)の名前")
        Button {
          moveStep(index, by: -1)
        } label: {
          Image(icon: .chevronUp, size: 14)
            .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
        }
        .buttonStyle(.plain)
        .disabled(index == 0 || index == draft.steps.count - 1)
        .accessibilityLabel("手順\(index + 1)を上へ")
        Button {
          moveStep(index, by: 1)
        } label: {
          Image(icon: .chevronDown, size: 14)
            .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
        }
        .buttonStyle(.plain)
        .disabled(index >= draft.steps.count - 2)
        .accessibilityLabel("手順\(index + 1)を下へ")
      }
      TextField("説明", text: Binding(
        get: { draft.steps.indices.contains(index) ? draft.steps[index].detail : "" },
        set: { value in
          guard draft.steps.indices.contains(index) else { return }
          draft.steps[index].detail = value
          rebuildQuery(at: index)
        }
      ))
      .font(MemoraTypography.metadata)
      .foregroundStyle(MemoraPalette.textSecondary)
      .padding(.leading, MemoraSpacing.xxl)
      .accessibilityLabel("手順\(index + 1)の説明")
    }
    .padding(.horizontal, MemoraSpacing.lg)
    .padding(.vertical, MemoraSpacing.md)
  }

  private func moveStep(_ index: Int, by offset: Int) {
    let target = index + offset
    guard draft.steps.indices.contains(index), draft.steps.indices.contains(target),
          index < draft.steps.count - 1, target < draft.steps.count - 1 else { return }
    InteractionFeedback.shared.send(.selection)
    withAnimation(reduceMotion ? nil : MemoraMotion.control) {
      draft.steps.swapAt(index, target)
    }
  }

  private func rebuildQuery(at index: Int) {
    guard draft.steps.indices.contains(index) else { return }
    let parts = [draft.query, draft.steps[index].title, draft.steps[index].detail]
      .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
      .filter { !$0.isEmpty }
    draft.steps[index].query = String(parts.joined(separator: " ").prefix(300))
  }

  private var adjustSection: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      Button {
        InteractionFeedback.shared.send(.selection)
        withAnimation(reduceMotion ? nil : MemoraMotion.control) { isEditingPlan.toggle() }
      } label: {
        Text(isEditingPlan ? "並びを整えたら閉じる" : "順番と内容を直す")
          .font(MemoraTypography.secondary.weight(.semibold))
          .foregroundStyle(MemoraPalette.textPrimary)
          .frame(minHeight: MemoraSpacing.touchTarget, alignment: .leading)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .padding(.horizontal, MemoraSpacing.xs)
      .accessibilityHint(isEditingPlan ? "編集を終えて手順を確認します" : "手順の名前・説明・順番を編集します")

      VStack(spacing: 0) {
        Toggle(isOn: $draft.usesRecords) {
          HStack(spacing: MemoraSpacing.md) {
            Image(icon: .waveform, size: 22)
              .foregroundStyle(MemoraPalette.textPrimary)
              .accessibilityHidden(true)
            Text("自分の記録も使う")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
          }
        }
        .tint(MemoraPalette.textPrimary)
        .padding(.horizontal, MemoraSpacing.lg)
        .frame(minHeight: 52)
        .accessibilityLabel("自分の記録も使う")
        MemoraRowDivider().padding(.horizontal, MemoraSpacing.lg)

        infoRow(icon: .clock, title: "目安の時間", value: draft.estimateLabel)
        if FeatureFlags.isFreeResearchAllowanceEnabled, let remaining = draft.allowanceRemaining {
          MemoraRowDivider().padding(.horizontal, MemoraSpacing.lg)
          infoRow(icon: .rectangleOnRectangleAngled, title: "今月の無料分", value: "あと\(remaining)回")
        }
      }
      .background(MemoraPalette.card)
      .clipShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    }
  }

  private func infoRow(icon: MemoraIcon, title: String, value: String) -> some View {
    HStack(spacing: MemoraSpacing.md) {
      Image(icon: icon, size: 22)
        .foregroundStyle(MemoraPalette.textPrimary)
        .accessibilityHidden(true)
      Text(title)
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textPrimary)
      Spacer(minLength: MemoraSpacing.sm)
      Text(value)
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textSecondary)
    }
    .padding(.horizontal, MemoraSpacing.lg)
    .frame(minHeight: 52)
    .accessibilityElement(children: .combine)
    .accessibilityLabel("\(title): \(value)")
  }

  private func displayTitle(_ step: ResearchPlan.Step, index: Int) -> String {
    if index == 3, !draft.usesRecords, step.title.contains("記録") { return "根拠をまとめる" }
    return step.title
  }

  private func sectionTitle(_ title: String) -> some View {
    Text(title)
      .font(MemoraTypography.secondary.weight(.semibold))
      .foregroundStyle(MemoraPalette.textPrimary)
      .padding(.horizontal, MemoraSpacing.xs)
      .accessibilityAddTraits(.isHeader)
  }

  private func start() {
    guard !isStarting else { return }
    InteractionFeedback.shared.send(.tap)
    guard KeychainStore.has(WebResearchClient.keyName) else {
      failure = WebResearchClient.Failure.noKey.errorDescription
      return
    }
    isStarting = true
    defer { isStarting = false }
    do {
      guard let id = try model.startPlannedResearch(draft) else {
        failure = "調査を開始できませんでした。もう一度お試しください。"
        return
      }
      AskAIHandoffCard.Store.shared.reportToOpen = ResearchPlan.ReportOpen(reportID: id, opensProgress: true)
      dismiss()
    } catch {
      failure = error.localizedDescription
    }
  }
}
