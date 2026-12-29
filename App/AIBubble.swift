import SwiftUI

/// The person's message bubble, on the sand colour on the right.
/// Memora's replies have no bubble; they read as text on the page.
struct AIBubble: ViewModifier {
  func body(content: Content) -> some View {
    content
      .padding(.horizontal, MemoraSpacing.lg)
      .padding(.vertical, MemoraSpacing.md)
      .memoraTone(.suna, radius: MemoraRadius.bubble)
  }
}

extension View {
  func aiBubble() -> some View {
    modifier(AIBubble())
  }
}
