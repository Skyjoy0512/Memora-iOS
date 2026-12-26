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
    /// A stored exchange the person is reading, not yet continued.
    var viewedHistoryEntry: AIConversationEntry?
    /// The stored exchange whose follow-up was just sent, so its reading screen closes.
    var continuedHistoryEntryID: UUID?

    /// Only a question that clearly asks for research, about something other
    /// than the person's own records or people, offers the handoff card.
    func offeredPlan(for question: String, model: MemoraModel) -> ResearchPlan.Draft? {
      guard model.currentTeamID == nil, model.aiPersonScopeID == nil,
            !model.isRestoring, !model.isStoreProtected,
            model.composerDraftFailure == nil,
            KeychainStore.has(WebResearchClient.keyName) else { return nil }
      let trimmed = question.trimmingCharacters(in: .whitespacesAndNewlines)
      guard trimmed.count >= 6, trimmed.count <= 300 else { return nil }
      let explicitCues = ["調べて", "調べたい", "調べる", "比べて", "比べたい", "比べる", "リサーチ", "比較して", "調査して"]
      guard explicitCues.contains(where: trimmed.contains) else { return nil }
      let recordCues = ["会議", "記録", "議事録", "タスク", "予定", "決まったこと", "決定", "未決", "担当", "さん"]
      if recordCues.contains(where: trimmed.contains) { return nil }
      if model.people.contains(where: { !$0.name.isEmpty && trimmed.contains($0.name) }) { return nil }
      return ResearchPlan.draft(for: trimmed)
    }

    func offer(question: String, model: MemoraModel) -> Bool {
      guard pending == nil, var plan = offeredPlan(for: question, model: model) else { return false }
      let trimmed = question.trimmingCharacters(in: .whitespacesAndNewlines)
      plan.originConversationID = model.aiConversationID
      let visible = ResearchPlan.cleanedTopic(trimmed)
      plan.originQuestion = visible.isEmpty ? trimmed : visible
      pending = Pending(question: trimmed, plan: plan)
      return true
    }

    func takePending() -> Pending? {
      defer { pending = nil }
      return pending
    }
  }
}
