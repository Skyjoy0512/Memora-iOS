import SwiftUI

/// Shows only the records actually handed to the answer while it is being
/// written. The stack turns every 0.46 s; when the answer starts, or motion is
/// reduced, it folds into one quiet chip naming the real count.
struct AIReadingSourcesView: View {
  var sources: [AIChatSource]
  var isAnswering: Bool

  @Environment(MemoraModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var cycle = 0
  @State private var folded = false

  private static let fallbackTones: [MemoraTone] = [.tsuchi, .ha, .ai, .wakaba, .nendo, .sora, .sakura]

  var body: some View {
    Group {
      if folded || isAnswering || reduceMotion {
        completed
      } else {
        stack
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .animation(reduceMotion ? nil : .timingCurve(0.3, 1.25, 0.45, 1, duration: 0.42), value: folded)
    .onChange(of: isAnswering) { _, answering in
      if answering { folded = true }
    }
    .onChange(of: reduceMotion) { _, reduced in
      if reduced { folded = true }
    }
    .task(id: isAnswering || folded || reduceMotion || sources.count < 2) {
      guard !isAnswering, !folded, !reduceMotion, sources.count > 1 else { return }
      while !Task.isCancelled {
        try? await Task.sleep(for: .milliseconds(460))
        guard !Task.isCancelled else { return }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.38)) { cycle += 1 }
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(accessibilityText)
  }

  private var visible: [(offset: Int, source: AIChatSource)] {
    let count = min(3, sources.count)
    return (0..<count).map { index in
      (index, sources[(cycle + index) % max(sources.count, 1)])
    }
  }

  private var stack: some View {
    ZStack(alignment: .topLeading) {
      ForEach(visible, id: \.source.meetingID) { entry in
        card(entry.source, index: entry.offset)
          .zIndex(Double(3 - entry.offset))
          .transition(reduceMotion ? .opacity : .asymmetric(
            insertion: .move(edge: .bottom).combined(with: .opacity),
            removal: .move(edge: .leading).combined(with: .opacity)))
      }
      Text("読んでいます")
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
        .padding(.leading, MemoraSpacing.sm)
        .padding(.top, labelTop)
        .accessibilityHidden(true)
    }
    .frame(maxWidth: .infinity, minHeight: CGFloat(min(3, sources.count)) * 54 + 34, alignment: .topLeading)
  }

  private var labelTop: CGFloat {
    CGFloat(min(3, sources.count)) * 58 + MemoraSpacing.md
  }

  private func card(_ source: AIChatSource, index: Int) -> some View {
    Text(source.title)
      .font(MemoraTypography.secondary.weight(.medium))
      .foregroundStyle(MemoraPalette.textPrimary)
      .lineLimit(2)
      .multilineTextAlignment(.leading)
      .padding(.horizontal, MemoraSpacing.md)
      .padding(.vertical, MemoraSpacing.md)
      .frame(maxWidth: 300, minHeight: 50, alignment: .leading)
      .memoraTone(tone(for: source, index: index), radius: MemoraRadius.field)
      .offset(y: CGFloat(index * -7))
      .scaleEffect(1 - CGFloat(index) * 0.07, anchor: .topLeading)
      .opacity(1 - Double(index) * 0.28)
  }

  private var completed: some View {
    HStack(spacing: MemoraSpacing.xs) {
      ForEach(Array(sources.prefix(3).enumerated()), id: \.offset) { index, source in
        MemoraToneFill(tone: tone(for: source, index: index))
          .frame(width: 12, height: 12)
          .clipShape(RoundedRectangle(cornerRadius: MemoraRadius.small, style: .continuous))
      }
      Text("\(sources.count)件を読みました")
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
        .padding(.leading, MemoraSpacing.xs)
    }
    .padding(.vertical, MemoraSpacing.xxs)
  }

  private func tone(for source: AIChatSource, index: Int) -> MemoraTone {
    if let meeting = model.meeting(id: source.meetingID) {
      return model.tone(for: meeting)
    }
    return Self.fallbackTones[index % Self.fallbackTones.count]
  }

  private var accessibilityText: String {
    if folded || isAnswering || reduceMotion { return "\(sources.count)件を読みました" }
    return "読んでいます、" + visible.map(\.source.title).joined(separator: "、")
  }
}
