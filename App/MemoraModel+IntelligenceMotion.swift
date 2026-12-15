import Foundation

extension MemoraModel {
  /// The current Ask AI phase from the live reply. Reasoning and every tool
  /// step stay in the thinking state; only pure answer streaming (and waiting
  /// on the person) softens the field. No new state machine is introduced.
  var askAIProcessingState: AskAIProcessingState {
    guard isAIChatResponding,
          let reply = aiMessages.last,
          reply.role == .assistant,
          reply.isThinking else { return .idle }
    if pendingAgentApproval?.messageID == reply.id || pendingAgentQuestions?.messageID == reply.id {
      return .waitingForInput
    }
    if let reportID = reply.webResearchReportIDs.last, webResearchBusyIDs.contains(reportID),
       let report = webResearch(id: reportID) {
      return report.status == .writing ? .streaming : .toolExecution
    }
    if reply.agentSteps.contains(where: { $0.state == .running }) {
      return .toolExecution
    }
    return reply.text.isEmpty ? .thinking : .streaming
  }

  var askAIIntelligenceActivity: IntelligenceMotionActivity {
    switch askAIProcessingState {
    case .idle: .idle
    case .thinking, .toolExecution: .thinking
    case .streaming, .waitingForInput: .streaming
    }
  }
}
