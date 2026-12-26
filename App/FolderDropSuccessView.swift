import SwiftUI

/// The one-time confirmation after a folder pick: a 96pt folder in the middle
/// of the sheet, a paper flying in from the upper left, and the front flap
/// opening and settling before the sheet closes itself. Tapping closes early.
struct FolderDropSuccessView: View {
  var folderName: String
  var symbol: String?
  var onClose: () -> Void

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var trigger = 0
  @State private var closeTask: Task<Void, Never>?

  var body: some View {
    let isStill = reduceMotion
    Button {
      closeNow()
    } label: {
      VStack(spacing: MemoraSpacing.xl) {
        ZStack {
          ShapeLayerFolder(symbol: symbol)
            .keyframeAnimator(initialValue: FlapMotion(), trigger: trigger) { view, motion in
              view.rotationEffect(.degrees(isStill ? 0 : motion.flap))
            } keyframes: { _ in
              KeyframeTrack(\.flap) {
                MoveKeyframe(0)
                CubicKeyframe(0, duration: 0.62)
                CubicKeyframe(-11, duration: 0.14)
                SpringKeyframe(0, duration: 0.45, spring: .bouncy)
              }
            }

          paper
            .keyframeAnimator(initialValue: PaperMotion(), trigger: trigger) { view, motion in
              view
                .offset(x: isStill ? 0 : motion.x, y: isStill ? 0 : motion.y)
                .opacity(isStill ? 0 : motion.opacity)
            } keyframes: { _ in
              KeyframeTrack(\.x) {
                MoveKeyframe(-120)
                CubicKeyframe(0, duration: 0.72)
              }
              KeyframeTrack(\.y) {
                MoveKeyframe(-150)
                CubicKeyframe(0, duration: 0.72)
              }
              KeyframeTrack(\.opacity) {
                MoveKeyframe(0)
                LinearKeyframe(1, duration: 0.12)
              }
            }
        }
        .frame(width: MinutesLayout.dropFolderSize, height: MinutesLayout.dropFolderSize)

        Text("「\(folderName)」に入れました")
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
          .multilineTextAlignment(.center)
          .fixedSize(horizontal: false, vertical: true)
      }
      .padding(MemoraSpacing.xxl)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background(MemoraPalette.background)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel("「\(folderName)」に入れました")
    .accessibilityAddTraits(.isButton)
    .onAppear {
      guard !reduceMotion else {
        closeTask = Task { @MainActor in
          try? await Task.sleep(for: .milliseconds(250))
          guard !Task.isCancelled else { return }
          closeNow()
        }
        return
      }
      trigger += 1
      closeTask = Task { @MainActor in
        try? await Task.sleep(for: .milliseconds(1_250))
        guard !Task.isCancelled else { return }
        closeNow()
      }
    }
    .onDisappear {
      closeTask?.cancel()
      closeTask = nil
    }
  }

  private var paper: some View {
    RoundedRectangle(cornerRadius: MinutesLayout.dropPaperRadius, style: .continuous)
      .fill(MemoraPalette.card)
      .overlay {
        RoundedRectangle(cornerRadius: MinutesLayout.dropPaperRadius, style: .continuous)
          .strokeBorder(MemoraPalette.textPrimary, lineWidth: 2.2)
      }
      .frame(width: MinutesLayout.dropPaperSize.width, height: MinutesLayout.dropPaperSize.height)
      .overlay {
        VStack(spacing: MemoraSpacing.xs) {
          ForEach(0..<3, id: \.self) { index in
            Capsule()
              .fill(MemoraPalette.textSecondary)
              .frame(width: index == 2 ? 20 : 28, height: 2.4)
          }
        }
      }
  }

  private func closeNow() {
    closeTask?.cancel()
    closeTask = nil
    InteractionFeedback.shared.send(.tap)
    onClose()
  }
}

private struct ShapeLayerFolder: View {
  var symbol: String?

  var body: some View {
    MinutesFolderTile(symbol: symbol, icon: .tray)
      .scaleEffect(MinutesLayout.dropFolderSize / MinutesLayout.folderTile)
  }
}

private struct PaperMotion {
  var x = -120.0
  var y = -150.0
  var opacity = 0.0
}

private struct FlapMotion {
  var flap = 0.0
}
