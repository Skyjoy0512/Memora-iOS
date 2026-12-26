import SwiftUI

/// The filled circular confirmation control used on editing sheets. Sits inside
/// `ToolbarActionItem(usesSystemBackground: false)` so it keeps the native
/// toolbar placement while drawing the dark circular face from the design.
struct MinutesConfirmButton: View {
  var title: LocalizedStringKey
  var action: () -> Void
  @State private var taps = 0
  @Environment(\.isEnabled) private var isEnabled

  init(_ title: LocalizedStringKey, action: @escaping () -> Void) {
    self.title = title
    self.action = action
  }

  var body: some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      taps += 1
      action()
    } label: {
      MemoraTapDrawing(name: "top-checkmark", size: MemoraIconMetrics.glyph, trigger: taps) {
        Image(icon: .checkmark, size: 21)
          .foregroundStyle(MemoraPalette.actionLabel)
      }
      .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
      .background(MemoraPalette.action, in: Circle())
      .contentShape(Circle())
      .opacity(isEnabled ? 1 : 0.4)
    }
    .buttonStyle(MemoraQuietButtonStyle())
    .accessibilityLabel(title)
  }
}
