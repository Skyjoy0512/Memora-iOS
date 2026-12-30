import SwiftUI

/// Scrolling in a conversation belongs to the person. A sent question moves to
/// the top once; after that nothing scrolls until the arrow is pressed, and a
/// growing answer never pulls the page along.
struct ConversationScrollFollowing: ViewModifier {
  static let bottomID = "memora-conversation-bottom"
  var proxy: ScrollViewProxy
  /// The newest question. A new value moves that question to the top once.
  var questionID: UUID?
  var isBusy = false
  var bottomInset: CGFloat = 0
  /// An existing conversation opens at its last line.
  var opensAtLatest = true
  /// The readable height, for `conversationReplySpace`.
  var visibleHeight: Binding<CGFloat>?
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var position = ConversationScrollState()
  @State private var isUserDriven = false
  @State private var jumpTask: Task<Void, Never>?
  @State private var isJumping = false
  @State private var didOpenAtLatest = false

  func body(content: Content) -> some View {
    content
      .onScrollPhaseChange { _, phase in
        isUserDriven = phase == .tracking || phase == .interacting || phase == .decelerating
      }
      .onScrollGeometryChange(for: ConversationScrollState.Viewport.self) { geometry in
        .init(offset: geometry.contentOffset.y, height: geometry.containerSize.height,
          contentHeight: geometry.contentSize.height, bottomInset: geometry.contentInsets.bottom)
      } action: { _, viewport in
        if position.update(viewport, isUserDriven: isUserDriven, isAnswering: isBusy,
                           suppressJump: isJumping) {
          scrollToLatest(animated: false)
        }
        let height = max(0, viewport.visibleHeight)
        if let visibleHeight, abs(visibleHeight.wrappedValue - height) > 1 { visibleHeight.wrappedValue = height }
      }
      .onChange(of: questionID) { old, id in
        guard let id, old != id else { return }
        // Two frames: the new question and the space under it are laid out first.
        Task { @MainActor in
          try? await Task.sleep(for: .milliseconds(40))
          withAnimation(reduceMotion ? nil : .smooth(duration: 0.45)) {
            proxy.scrollTo(id, anchor: .top)
          }
        }
      }
      .onAppear {
        guard opensAtLatest, !didOpenAtLatest else { return }
        didOpenAtLatest = true
        scrollToLatest(animated: false)
      }
      .overlay(alignment: .bottom) {
        if position.showsJump {
          ConversationJumpButton(isBusy: isBusy) {
            InteractionFeedback.shared.send(.tap)
            jumpToLatest()
          }
          .transition(reduceMotion ? .identity
            : .opacity.combined(with: .scale(scale: 0.7, anchor: .bottom)))
          .padding(.bottom, bottomInset + MemoraSpacing.sm)
        }
      }
      .animation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.72),
                 value: position.showsJump)
      .onDisappear {
        jumpTask?.cancel()
        jumpTask = nil
        isJumping = false
      }
  }

  private func jumpToLatest() {
    isJumping = true
    position.collapseJump()
    scrollToLatest(animated: true)
    jumpTask?.cancel()
    jumpTask = Task { @MainActor in
      // A tap anywhere also clears the keyboard, which can interrupt the
      // first scroll. Repeat once after that layout change has settled.
      try? await Task.sleep(for: .milliseconds(300))
      guard !Task.isCancelled else { return }
      scrollToLatest(animated: true)
      try? await Task.sleep(for: .milliseconds(550))
      guard !Task.isCancelled else { return }
      isJumping = false
      position.collapseJump()
    }
  }

  private func scrollToLatest(animated: Bool) {
    withAnimation(animated && !reduceMotion ? .smooth(duration: 0.45) : nil) {
      proxy.scrollTo(Self.bottomID, anchor: .bottom)
    }
  }
}

/// The round arrow in the middle of the screen. While an answer is still being
/// written, a short arc travels around it.
struct ConversationJumpButton: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var isBusy: Bool
  var action: () -> Void

  var body: some View {
    Button(action: action) {
      Image(icon: .arrowDown, size: 20)
        .foregroundStyle(MemoraPalette.textPrimary)
        .frame(width: 48, height: 48)
        .contentShape(Circle())
        .memoraGlass(in: Circle(), interactive: true, backed: false)
        .overlay {
          if isBusy && !reduceMotion {
            TimelineView(.animation) { context in
              let turn = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.6) / 1.6
              Circle()
                .trim(from: 0, to: 0.24)
                .stroke(MemoraPalette.textPrimary, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .rotationEffect(.degrees(turn * 360))
            }
            .accessibilityHidden(true)
          }
        }
    }
    .buttonStyle(.plain)
    .accessibilityLabel("一番下へ")
    .accessibilityHint(isBusy ? "回答はまだ続いています" : "")
    .accessibilityIdentifier("conversation.jumpToLatest")
  }
}

extension View {
  /// Room under the newest reply, so its question can stay at the top of the
  /// screen while the answer is still short.
  func conversationReplySpace(_ isNewest: Bool, visibleHeight: CGFloat) -> some View {
    frame(minHeight: isNewest ? max(0, visibleHeight - 148) : nil, alignment: .top)
  }
}
