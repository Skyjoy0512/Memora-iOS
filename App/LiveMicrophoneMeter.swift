import SwiftUI

/// Only this leaf follows microphone levels; the chat history never ticks.
struct LiveMicrophoneMeter: View {
  var session: LiveConversationSession

  var body: some View {
    MemoraVoiceLine(levels: [Double(session.inputLevel)], isPaused: !session.isRunning)
      .frame(width: 80, height: 20)
      .opacity(session.isRunning ? 1 : 0)
      .accessibilityElement(children: .ignore)
      .accessibilityLabel("マイクの入力レベル")
      .accessibilityValue(session.inputLevel > 0.1 ? "音声を受信中" : "静かです")
      .accessibilityHidden(!session.isRunning)
  }
}
