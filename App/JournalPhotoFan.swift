import SwiftUI
import UIKit

/// The record's photos as a hand of cards. Up to five fan out; "まとめる"
/// brings them back into one pile, and any extra photos stay as a count.
struct JournalPhotoFan: View {
  var names: [String]
  var onOpen: () -> Void

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var isExpanded = true

  private var shown: [String] { Array(names.prefix(5)) }
  private var extraCount: Int { max(0, names.count - 5) }

  var body: some View {
    VStack(spacing: MemoraSpacing.xxs) {
      ZStack {
        if names.isEmpty {
          Image(icon: .photo, size: 22)
            .foregroundStyle(MemoraPalette.textPrimary)
            .frame(width: 84, height: 84)
            .background(MemoraPalette.selection,
                        in: RoundedRectangle(cornerRadius: JournalRadius.tile, style: .continuous))
            .accessibilityHidden(true)
        } else {
          ForEach(Array(shown.enumerated()), id: \.offset) { index, name in
            Button(action: onOpen) {
              FanPhoto(name: name)
                .frame(width: 62, height: 82)
                .clipShape(RoundedRectangle(cornerRadius: JournalRadius.tile, style: .continuous))
                .overlay(alignment: .topTrailing) {
                  if extraCount > 0, index == shown.count - 1 {
                    Text("+\(extraCount)")
                      .font(MemoraTypography.metadata.weight(.semibold))
                      .foregroundStyle(MemoraPalette.actionLabel)
                      .padding(.horizontal, MemoraSpacing.xs)
                      .padding(.vertical, MemoraSpacing.xxs)
                      .background(MemoraPalette.action, in: Capsule())
                      .padding(MemoraSpacing.xs)
                  }
                }
                .overlay {
                  RoundedRectangle(cornerRadius: JournalRadius.tile, style: .continuous)
                    .strokeBorder(MemoraPalette.background, lineWidth: 1.5)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("記録を開く、写真\(index + 1)枚目")
            .offset(x: offsetX(index), y: offsetY(index))
            .rotationEffect(.degrees(rotation(index)))
            .zIndex(Double(index))
          }
        }
      }
      .frame(width: 116, height: 84)
      .animation(reduceMotion ? nil : .interpolatingSpring(stiffness: 200, damping: 18), value: isExpanded)

      if shown.count > 1 {
        Button {
          InteractionFeedback.shared.send(.selection)
          isExpanded.toggle()
        } label: {
          Text(isExpanded ? "まとめる" : "ひろげる")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textPrimary)
            .padding(.horizontal, MemoraSpacing.sm)
            .frame(minHeight: MemoraSpacing.touchTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isExpanded ? "写真をまとめる" : "写真をひろげる")
      }
    }
    .frame(width: 116)
  }

  private func offsetX(_ index: Int) -> CGFloat {
    guard shown.count > 1 else { return 0 }
    if isExpanded {
      let center = CGFloat(shown.count - 1) / 2
      return (CGFloat(index) - center) * 9
    }
    return CGFloat(index - shown.count + 1) * 2
  }

  private func offsetY(_ index: Int) -> CGFloat {
    guard isExpanded else { return CGFloat(shown.count - 1 - index) * 1.5 }
    let center = CGFloat(shown.count - 1) / 2
    return abs(CGFloat(index) - center) * 2
  }

  private func rotation(_ index: Int) -> Double {
    guard shown.count > 1 else { return 0 }
    if isExpanded {
      let center = CGFloat(shown.count - 1) / 2
      return Double((CGFloat(index) - center) * 6)
    }
    return Double((index % 2 == 0 ? -1 : 1) * index) * 1.4
  }
}

private struct FanPhoto: View {
  var name: String
  @State private var image: UIImage?

  var body: some View {
    Group {
      if let image {
        Image(uiImage: image)
          .resizable()
          .scaledToFill()
      } else {
        Image(icon: .photo, size: 18)
          .foregroundStyle(MemoraPalette.textPrimary)
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(MemoraPalette.selection)
    .task(id: name) {
      image = await MediaImageCache.image(named: name, maxPixelSize: 300)
    }
  }
}
