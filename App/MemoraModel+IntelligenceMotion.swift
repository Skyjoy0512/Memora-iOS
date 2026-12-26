import Foundation

extension MemoraModel {
  /// Surfaces that replace or cover the tab canvas. Ask AI's motion and the
  /// shared status-bar canvas consult this one list instead of each screen
  /// growing its own stack of visibility booleans. Local sheet state (search,
  /// history) stays with the screen that owns it.
  var hasBlockingRootPresentation: Bool {
    isToolsPresented || isSettingsPresented || isAuthPresented || isPaywallPresented
      || isCapturePresented || isCaptureSourcePresented || isOnlineMeetingCapturePresented
      || isSourceAddPresented || sourceAddProjectID != nil || isFileCreationPresented
      || isAddTaskPresented || isTeamCreationPresented || isTeamJoinPresented
      || isCallSetupPresented || isDialerPresented || activeCall != nil
      || isRecorderConnectionPresented
      || pendingAutoFilingOffer != nil || pendingMailDraft != nil || pendingSourceCitation != nil
      || isRecentlyDeletedPresented
      || isInlineEditing || isRestoring
  }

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
