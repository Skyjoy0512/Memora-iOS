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

  /// Memora paying for some Web検索 and くわしく調べる calls each month. Needs a
  /// server that counts and pays for them; until then the allowance, its limit
  /// screen and the plan row stay hidden and a person's own key is used.
  static let isFreeResearchAllowanceEnabled = false

  /// Apple Sign-In is implemented, but OFF during development so device builds
  /// work with a Personal Team (which cannot provision Sign in with Apple).
  /// Before release: restore `com.apple.developer.applesignin` in Project.json
  /// with a paid team/provisioning profile, then turn this ON together with it.
  static let isAppleSignInEnabled = false

  /// B — Flow intelligence motion is enabled on Ask AI after review. The
  /// DEBUG-only Motion Lab remains separate. Setting this to false returns the
  /// Ask AI canvas to its plain monochrome background immediately.
  static let isIntelligenceMotionEnabled = true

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
