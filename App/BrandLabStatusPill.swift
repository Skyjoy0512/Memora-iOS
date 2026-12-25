#if DEBUG
import SwiftUI

/// A read-only status chip. The lab never stores whether a candidate was seen,
/// so these labels describe the register, not a person's approval.
struct BrandLabStatusPill: View {
  enum Emphasis {
    case neutral
    case candidate
    case held
  }

  var text: String
  var emphasis: Emphasis = .neutral

  var body: some View {
    Text(text)
      .font(MemoraTypography.metadata.weight(.semibold))
      .foregroundStyle(foreground)
      .padding(.horizontal, MemoraSpacing.sm)
      .padding(.vertical, MemoraSpacing.xxs + 1)
      .background(background, in: Capsule())
      .overlay {
        Capsule().strokeBorder(border, lineWidth: 0.5)
      }
  }

  private var foreground: Color {
    switch emphasis {
    case .neutral: .secondary
    case .candidate: MemoraPalette.warning
    case .held: MemoraPalette.danger
    }
  }

  private var background: Color {
    switch emphasis {
    case .neutral: MemoraPalette.card
    case .candidate: MemoraPalette.warning.opacity(0.1)
    case .held: MemoraPalette.danger.opacity(0.1)
    }
  }

  private var border: Color {
    switch emphasis {
    case .neutral: MemoraPalette.border
    case .candidate: MemoraPalette.warning.opacity(0.35)
    case .held: MemoraPalette.danger.opacity(0.35)
    }
  }
}
#endif
