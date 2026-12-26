import SwiftUI

/// Shown under a question that is better handed to work. Answering here stays
/// a normal chat answer; moving to work turns the same question into a deep
/// research plan without inventing another execution path.
struct AskAIHandoffCard: View {
  var plan: ResearchPlan.Draft
  var onAnswerHere: () -> Void
  var onMoveToWork: () -> Void

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var isPressed = false
  @State private var isFlying = false
  @State private var flightTask: Task<Void, Never>?

  var body: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      HStack(alignment: .top, spacing: MemoraSpacing.md) {
        Image(icon: .gCircle, size: 22)
          .foregroundStyle(MemoraPalette.textPrimary)
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          Text("くわしく調べる")
            .font(MemoraTypography.rowTitle)
            .foregroundStyle(MemoraPalette.textPrimary)
          Text("\(plan.steps.count)つの順で · \(plan.estimateLabel)")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
      }
      Text(plan.steps.map(\.title).joined(separator: "、"))
        .font(MemoraTypography.secondary)
        .foregroundStyle(MemoraPalette.textSecondary)
        .fixedSize(horizontal: false, vertical: true)
      HStack(spacing: MemoraSpacing.sm) {
        Button {
          InteractionFeedback.shared.send(.tap)
          onAnswerHere()
        } label: {
          Text("ここで短く答える")
            .font(MemoraTypography.rowTitle)
            .foregroundStyle(MemoraPalette.textPrimary)
            .frame(maxWidth: .infinity, minHeight: 46)
            .background(MemoraPalette.selection, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(PressableHandoffButtonStyle())

        Button {
          moveToWork()
        } label: {
          Text("ワークで進める")
            .font(MemoraTypography.rowTitle)
            .foregroundStyle(MemoraPalette.actionLabel)
            .frame(maxWidth: .infinity, minHeight: 46)
            .background(MemoraPalette.action, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(PressableHandoffButtonStyle())
      }
    }
    .padding(MemoraSpacing.lg)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    .scaleEffect(isFlying ? 0.16 : (isPressed ? 0.96 : 1), anchor: .center)
    .offset(x: isFlying ? 154 : 0, y: isFlying ? -228 : 0)
    .opacity(isFlying ? 0 : 1)
    .accessibilityElement(children: .contain)
    .onDisappear { flightTask?.cancel() }
  }

  private func moveToWork() {
    guard !isFlying else { return }
    guard !reduceMotion else {
      InteractionFeedback.shared.send(.tap)
      onMoveToWork()
      return
    }
    flightTask?.cancel()
    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.12)) { isPressed = true }
    flightTask = Task { @MainActor in
      try? await Task.sleep(for: .milliseconds(120))
      guard !Task.isCancelled else { return }
      withAnimation(reduceMotion ? nil : .easeIn(duration: 0.43)) { isFlying = true }
      try? await Task.sleep(for: .milliseconds(430))
      guard !Task.isCancelled else { return }
      InteractionFeedback.shared.send(.tap)
      onMoveToWork()
    }
  }
}

private struct PressableHandoffButtonStyle: ButtonStyle {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
      .opacity(configuration.isPressed ? 0.86 : 1)
      .animation(reduceMotion ? nil : MemoraMotion.press, value: configuration.isPressed)
  }
}

extension AskAIHandoffCard {
  struct Pending: Identifiable, Equatable {
    var id = UUID()
    var question: String
    var plan: ResearchPlan.Draft
  }

  /// Shared, ephemeral requests between the composer, the chat screen and the
  /// work screen. Nothing here is persisted; a saved conversation never shows
  /// a handoff card again.
  @MainActor
  @Observable
  final class Store {
    static let shared = Store()
    var pending: Pending?
    var workPlan: ResearchPlan.Draft?
    var reportToOpen: ResearchPlan.ReportOpen?

    /// Only a plain question that asks for real looking-up offers the card.
    func offeredPlan(for question: String, model: MemoraModel) -> ResearchPlan.Draft? {
      guard model.currentTeamID == nil, model.aiPersonScopeID == nil,
            !model.isRestoring, !model.isStoreProtected,
            model.composerDraftFailure == nil else { return nil }
      let trimmed = question.trimmingCharacters(in: .whitespacesAndNewlines)
      guard trimmed.count >= 14, trimmed.count <= 300 else { return nil }
      let cues = ["調べ", "費用", "料金", "方法", "出し方", "選び方", "比べ", "違い", "原因", "対策", "どうすれば", "かかる", "必要", "検討"]
      guard cues.contains(where: trimmed.contains) else { return nil }
      return ResearchPlan.draft(for: trimmed)
    }

    func offer(question: String, model: MemoraModel) -> Bool {
      guard pending == nil, let plan = offeredPlan(for: question, model: model) else { return false }
      pending = Pending(question: question.trimmingCharacters(in: .whitespacesAndNewlines), plan: plan)
      return true
    }

    func takePending() -> Pending? {
      defer { pending = nil }
      return pending
    }
  }
}
