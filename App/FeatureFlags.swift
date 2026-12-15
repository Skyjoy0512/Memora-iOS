import Foundation

/// Features that are built but held back from the screen.
enum FeatureFlags {
  // Keep the optional image preview out of the reading flow until it is wanted again.
  static let isInlineSummaryPosterEnabled = false

  /// Calling is held back until it works between Memora users inside the app
  /// (WebRTC, no phone line). The screens and the call record path stay in
  /// place; turning this on brings back ＋ › 電話をかける and its previews.
  static let isCallingEnabled = false

  static let isOnlineMeetingCaptureEnabled = false

  /// B — Flow intelligence motion is built with its DEBUG-only Motion Lab and
  /// opt-in Ask AI hook, but stays off in production until the motion review
  /// is approved by the person. Turning this on enables the existing Ask AI
  /// background hook without changing the Lab.
  static let isIntelligenceMotionEnabled = false

  /// Level 2 (semantic) knowledge extraction is built and measured, but stays
  /// off until its precision is reviewed on the fixed evaluation set. Level 1
  /// remains the only automatic producer while this is false.
  static let isKnowledgeLevel2Enabled = false

  #if DEBUG && MEMORA_ENABLE_CHATGPT_SIGN_IN
  static let isChatGPTSignInEnabled = true
  #else
  static let isChatGPTSignInEnabled = false
  #endif

  /// Live conversation is built but only compiled into explicitly enabled
  /// debug builds. Both DEBUG and MEMORA_ENABLE_LIVE_CONVERSATION are required;
  /// ordinary Debug and Release builds keep it disabled with no runtime switch.
  #if DEBUG && MEMORA_ENABLE_LIVE_CONVERSATION
  static let isLiveConversationEnabled = true
  #else
  static let isLiveConversationEnabled = false
  #endif
}
