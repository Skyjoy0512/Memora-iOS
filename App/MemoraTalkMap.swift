import SwiftUI

/// だれが、いつ話したか。1人に1本の線で、話したところだけを太く書く。
/// Built from the transcript's own times. Nothing is saved or guessed.
struct MemoraTalkMap<Face: View>: View {
  var lanes: [MemoraTalkLane]
  var duration: TimeInterval
  var player: AudioPlayerService?
  /// Plays from the tapped time. Nil when the recording cannot be played.
  var onSeek: ((TimeInterval) -> Void)?
  @ViewBuilder var face: (String) -> Face

  @Environment(\.dynamicTypeSize) private var typeSize

  private static var faceSize: CGFloat { 28 }

  var body: some View {
    if lanes.count >= 2, duration > 0, !typeSize.isAccessibilitySize {
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        HStack(alignment: .top, spacing: MemoraSpacing.md) {
          VStack(spacing: MemoraSpacing.xs) {
            ForEach(lanes) { lane in
              face(lane.speaker).frame(width: Self.faceSize, height: Self.faceSize)
            }
          }
          VStack(spacing: MemoraSpacing.xs) {
            ForEach(lanes) { lane in
              MemoraTalkLine(spans: lane.spans, duration: duration)
                .frame(height: Self.faceSize)
                .accessibilityElement()
                .accessibilityLabel("\(lane.speaker)、合計\(MemoraFormat.duration(lane.total))")
            }
          }
          .overlay {
            if let player { MemoraTalkPlayhead(player: player, duration: duration) }
          }
          .overlay {
            if let onSeek {
              GeometryReader { geometry in
                Color.clear
                  .contentShape(Rectangle())
                  .onTapGesture { location in
                    onSeek(min(1, max(0, location.x / max(1, geometry.size.width))) * duration)
                  }
              }
              .accessibilityHidden(true)
            }
          }
        }
        HStack {
          Text(MemoraFormat.duration(0))
          Spacer()
          Text(MemoraFormat.duration(duration))
        }
        .font(MemoraTypography.metadata.monospacedDigit())
        .foregroundStyle(MemoraPalette.textSecondary)
        .padding(.leading, Self.faceSize + MemoraSpacing.md)
        .accessibilityHidden(true)
      }
      .accessibilityElement(children: .contain)
      .accessibilityLabel("だれが、いつ話したか")
    }
  }
}

struct MemoraTalkLane: Identifiable, Equatable, Sendable {
  struct Span: Equatable, Sendable {
    var start: TimeInterval
    var end: TimeInterval
  }

  var speaker: String
  var spans: [Span]
  var id: String { speaker }
  var total: TimeInterval { spans.reduce(0) { $0 + $1.end - $1.start } }

  /// Up to four people, longest first. Unnamed and overlapping lines are left
  /// out, so the map never shows a guess. Build it when the transcript changes,
  /// not on every redraw.
  static func lanes(for segments: [TranscriptSegment], duration: TimeInterval, limit: Int = 4) -> [MemoraTalkLane] {
    guard duration > 0 else { return [] }
    let timed = segments.filter { $0.timestamp.isFinite && $0.timestamp >= 0 }.sorted { $0.timestamp < $1.timestamp }
    let gap = duration * 0.004
    var spans: [String: [Span]] = [:]
    for (index, segment) in timed.enumerated() {
      let name = segment.speaker.trimmingCharacters(in: .whitespacesAndNewlines)
      guard !name.isEmpty, !name.hasPrefix("話者不明"), !name.hasPrefix("未確定") else { continue }
      let next = index + 1 < timed.count ? timed[index + 1].timestamp : duration
      let end = min(duration, segment.endTime.flatMap { $0.isFinite && $0 > segment.timestamp ? $0 : nil } ?? next)
      guard end > segment.timestamp else { continue }
      var mine = spans[name] ?? []
      if let last = mine.last, segment.timestamp - last.end <= gap {
        mine[mine.count - 1].end = max(last.end, end)
      } else {
        mine.append(Span(start: segment.timestamp, end: end))
      }
      spans[name] = mine
    }
    return spans.map { MemoraTalkLane(speaker: $0.key, spans: $0.value) }
      .sorted { $0.total == $1.total ? $0.speaker < $1.speaker : $0.total > $1.total }
      .prefix(limit).map { $0 }
  }
}

private struct MemoraTalkLine: View {
  var spans: [MemoraTalkLane.Span]
  var duration: TimeInterval

  var body: some View {
    Canvas { context, size in
      let y = size.height / 2
      var base = Path()
      base.move(to: CGPoint(x: 0, y: y))
      base.addLine(to: CGPoint(x: size.width, y: y))
      context.stroke(base, with: .color(MemoraPalette.border), lineWidth: 1)
      var ink = Path()
      for (index, span) in spans.enumerated() {
        let start = span.start / duration * size.width + 2.6
        let end = max(start + 0.1, span.end / duration * size.width - 2.6)
        let drift = CGFloat((index * 7) % 5 - 2) * 0.22
        ink.move(to: CGPoint(x: start, y: y + drift))
        ink.addQuadCurve(to: CGPoint(x: end, y: y - drift), control: CGPoint(x: (start + end) / 2, y: y + drift * 2))
      }
      context.stroke(ink, with: .color(MemoraPalette.textPrimary), style: StrokeStyle(lineWidth: 5.2, lineCap: .round))
    }
  }
}

/// Reads the ticking position in a view of its own, so the lines above are not
/// redrawn while the recording plays.
private struct MemoraTalkPlayhead: View {
  var player: AudioPlayerService
  var duration: TimeInterval

  var body: some View {
    GeometryReader { geometry in
      Capsule()
        .fill(MemoraPalette.danger)
        .frame(width: 2)
        .offset(x: min(1, max(0, player.currentTime / duration)) * geometry.size.width - 1)
        .opacity(player.currentTime > 0 ? 1 : 0)
    }
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }
}
