import Combine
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
  private let turn = Timer.publish(every: 0.46, on: .main, in: .common).autoconnect()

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
    .onReceive(turn) { _ in
      guard !isAnswering, !folded, !reduceMotion, sources.count > 1 else { return }
      withAnimation(.easeInOut(duration: 0.38)) { cycle += 1 }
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
        .padding(.leading, 8)
        .padding(.top, CGFloat(min(3, sources.count)) * 58 + 12)
        .accessibilityHidden(true)
    }
    .frame(maxWidth: .infinity, minHeight: CGFloat(min(3, sources.count)) * 54 + 34, alignment: .topLeading)
  }

  private func card(_ source: AIChatSource, index: Int) -> some View {
    Text(source.title)
      .font(MemoraTypography.secondary.weight(.medium))
      .foregroundStyle(MemoraPalette.textPrimary)
      .lineLimit(2)
      .multilineTextAlignment(.leading)
      .padding(.horizontal, 14)
      .padding(.vertical, 12)
      .frame(maxWidth: 300, minHeight: 50, alignment: .leading)
      .memoraTone(tone(for: source, index: index), radius: 14)
      .offset(y: CGFloat(index * -7))
      .scaleEffect(1 - CGFloat(index) * 0.07, anchor: .topLeading)
      .opacity(1 - Double(index) * 0.28)
  }

  private var completed: some View {
    HStack(spacing: 4) {
      ForEach(Array(sources.prefix(3).enumerated()), id: \.offset) { index, source in
        MemoraToneFill(tone: tone(for: source, index: index))
          .frame(width: 12, height: 12)
          .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
      }
      Text("\(sources.count)件を読みました")
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
        .padding(.leading, 4)
    }
    .padding(.vertical, 3)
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
