import SwiftUI
import UIKit

/// One note photo, with a delete control and the one-time drop when it was
/// just added. A new photo falls from the upper right, settles at a slight
/// angle, and a short strip of tape stays across its top edge. Reduce Motion
/// shows the settled photo and tape immediately.
struct NotesPhotoTile: View {
  var image: UIImage
  var index: Int
  var isNew: Bool
  var showsTape: Bool
  var onDelete: () -> Void

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var dropTrigger = 0
  @State private var tapeScale: CGFloat = 1

  var body: some View {
    Image(uiImage: image)
      .resizable()
      .scaledToFill()
      .frame(width: MinutesLayout.photoSize, height: MinutesLayout.photoSize)
      .clipShape(RoundedRectangle(cornerRadius: MinutesLayout.photoRadius, style: .continuous))
      .overlay(alignment: .top) {
        if showsTape {
          RoundedRectangle(cornerRadius: MemoraSpacing.xxs, style: .continuous)
            .fill(MemoraPalette.card.opacity(0.9))
            .frame(width: 48, height: 18)
            .scaleEffect(x: tapeScale, y: 1)
            .rotationEffect(.degrees(-2))
            .offset(y: -5)
            .accessibilityHidden(true)
        }
      }
      .modifier(NotesPhotoDrop(isNew: isNew, trigger: dropTrigger, reduceMotion: reduceMotion))
      .accessibilityLabel("\(index + 1)枚目の写真")
      .overlay(alignment: .topTrailing) {
        Button(action: onDelete) {
          Image(icon: .xmark, size: MemoraIconMetrics.accessory)
            .foregroundStyle(MemoraPalette.actionLabel)
            .frame(width: 26, height: 26)
            .background(MemoraPalette.action.opacity(0.85), in: Circle())
            .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(index + 1)枚目の写真を削除")
      }
      .onAppear {
        guard isNew, !reduceMotion else {
          tapeScale = 1
          return
        }
        tapeScale = 0
        dropTrigger = 1
        withAnimation(.easeOut(duration: 0.2).delay(0.3)) {
          tapeScale = 1
        }
      }
      .onChange(of: isNew) { _, newValue in
        guard newValue, !reduceMotion else { return }
        tapeScale = 0
        withAnimation(.easeOut(duration: 0.2).delay(0.3)) {
          tapeScale = 1
        }
      }
  }
}
