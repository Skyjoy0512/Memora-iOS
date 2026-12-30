import SwiftUI

/// One place on a day line that can be pointed at: when the finger is near its
/// middle, the marker settles there and the label names the record.
struct JournalLineSpot: Identifiable, Hashable {
  var id: String
  var title: String
  var time: String
  /// 0...1 along the line, from morning to evening.
  var center: CGFloat
}

/// A day line that can be traced with a finger. The red mark follows the
/// finger, springs to the middle of a spoken stretch, and swaps the time and
/// title while the finger moves. Reduce Motion keeps the mark steady.
struct JournalLineScrubber: View {
  var segments: [MemoraDayLine.Segment]
  var axis: Axis
  var lineWidth: CGFloat = 2.5
  var spots: [JournalLineSpot]
  var showsLabel: Bool = true

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.dynamicTypeSize) private var typeSize
  @State private var markerFraction: CGFloat?
  @State private var snappedSpot: JournalLineSpot?
  @State private var displayedSpot: JournalLineSpot?

  private var length: CGFloat { segments.reduce(0) { $0 + $1.length } }
  private var depth: CGFloat { (segments.map(\.loop).max() ?? 0) * 2.4 + lineWidth * 2 }
  private var isVertical: Bool { axis == .vertical }
  private var width: CGFloat { isVertical ? max(depth, 34) : length }
  private var height: CGFloat { isVertical ? length : max(depth, MemoraSpacing.touchTarget) }

  var body: some View {
    ZStack(alignment: .topLeading) {
      MemoraDayLine(segments: segments, axis: axis, lineWidth: lineWidth)
        .frame(width: isVertical ? depth : length, height: isVertical ? length : depth)
        .offset(x: isVertical ? (width - depth) / 2 : 0,
                y: isVertical ? 0 : (height - depth) / 2)

      if let markerFraction {
        marker(at: markerFraction)
          .transition(reduceMotion ? .opacity : .scale(scale: 0.4).combined(with: .opacity))
      }
    }
    .frame(width: width, height: height, alignment: .topLeading)
    .animation(reduceMotion ? nil : .interpolatingSpring(stiffness: 190, damping: 14),
               value: markerFraction != nil)
    .overlay(alignment: isVertical ? .topLeading : .top) {
      if showsLabel, let displayedSpot, markerFraction != nil {
        scrubLabel(displayedSpot)
          .transition(reduceMotion ? .opacity : .opacity)
      }
    }
    .contentShape(Rectangle())
    .gesture(
      DragGesture(minimumDistance: 6, coordinateSpace: .local)
        .onChanged { value in
          update(at: value.location)
        }
        .onEnded { _ in
          withAnimation(reduceMotion ? nil : .easeOut(duration: 0.15)) {
            markerFraction = nil
            snappedSpot = nil
            displayedSpot = nil
          }
        }
    )
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("1日の線")
    .accessibilityValue(displayedSpot.map { "\($0.time) \($0.title)" } ?? "")
  }

  private func update(at point: CGPoint) {
    let fraction = isVertical
      ? min(1, max(0, point.y / max(length, 1)))
      : min(1, max(0, point.x / max(length, 1)))
    let nearest = spots.min { abs($0.center - fraction) < abs($1.center - fraction) }
    let snap = nearest.flatMap { abs($0.center - fraction) <= 0.065 ? $0 : nil }
    if let snap {
      if snappedSpot?.id != snap.id {
        snappedSpot = snap
        InteractionFeedback.shared.send(.selection)
        withAnimation(reduceMotion ? nil : .spring(duration: 0.25)) {
          markerFraction = snap.center
        }
      }
    } else {
      snappedSpot = nil
      markerFraction = fraction
    }
    let shown = snap ?? nearest
    if shown?.id != displayedSpot?.id {
      withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.12)) {
        displayedSpot = shown
      }
    }
  }

  private func marker(at fraction: CGFloat) -> some View {
    ZStack {
      Circle()
        .stroke(MemoraPalette.danger.opacity(0.45), lineWidth: 2)
        .frame(width: 26, height: 26)
      Circle()
        .fill(MemoraPalette.danger)
        .frame(width: 9, height: 9)
    }
    .position(
      x: isVertical ? (width - depth) / 2 + lineWidth : fraction * length,
      y: isVertical ? fraction * length : (height - depth) / 2 + depth - lineWidth + MemoraSpacing.xl
    )
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }

  private func scrubLabel(_ spot: JournalLineSpot) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
      Text(spot.time)
        .font(MemoraTypography.metadata.monospacedDigit())
        .foregroundStyle(MemoraPalette.textSecondary)
      Text(spot.title)
        .font(MemoraTypography.rowTitle)
        .foregroundStyle(MemoraPalette.textPrimary)
        .lineLimit(typeSize.isAccessibilitySize ? 3 : 2)
    }
    .padding(.horizontal, MemoraSpacing.md)
    .padding(.vertical, MemoraSpacing.sm)
    .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.field, style: .continuous))
    .frame(maxWidth: 220, alignment: .leading)
    .offset(x: isVertical ? width : 0, y: isVertical ? 0 : -(MemoraSpacing.group + MemoraSpacing.sm))
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }
}
