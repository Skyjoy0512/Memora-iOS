import SwiftUI
import UIKit

/// だれが、いつ話したか。1人に1本の線で、話したところだけを太く書く。
/// Built from the transcript's own times. Nothing is saved or guessed.
struct MemoraTalkMap<Face: View>: View {
  var lanes: [MemoraTalkLane]
  var duration: TimeInterval
  var player: AudioPlayerService?
  /// Plays from the tapped time. Nil when the recording cannot be played.
  var onSeek: ((TimeInterval) -> Void)?
  /// The record's folder colour, so the lanes belong to the cover above.
  var tone: MemoraTone?
  @ViewBuilder var face: (String) -> Face

  @Environment(\.dynamicTypeSize) private var typeSize
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var dragTime: TimeInterval?
  @State private var snappedStart: TimeInterval?
  @State private var tagX: CGFloat = 0
  @State private var isHorizontalDrag = false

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
              MemoraTalkLine(spans: lane.spans, duration: duration, tone: tone)
                .frame(height: Self.faceSize)
                .accessibilityElement()
                .accessibilityLabel("\(lane.speaker)、合計\(MemoraFormat.duration(lane.total))")
            }
          }
          .overlay {
            if let player { MemoraTalkPlayhead(player: player, duration: duration, dragTime: dragTime) }
          }
          .overlay {
            if let onSeek {
              GeometryReader { geometry in
                let width = max(1, geometry.size.width)
                ZStack(alignment: .topLeading) {
                  TalkMapSeekSurface(
                    onTap: { x in
                      tapSeek(at: x, width: width, onSeek: onSeek)
                    },
                    onDragChanged: { x, translation in
                      dragChanged(at: x, translation: translation, width: width)
                    },
                    onDragEnded: { commit in
                      dragEnded(commit: commit, onSeek: onSeek)
                    }
                  )
                  if let dragTime {
                    timingTag(dragTime, width: width)
                  }
                }
              }
              .accessibilityHidden(true)
            }
          }
        }
        HStack {
          Text(MinutesDateFormat.clock(0))
          Spacer()
          Text(MinutesDateFormat.clock(duration))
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

  private func timingTag(_ time: TimeInterval, width: CGFloat) -> some View {
    let size = MinutesLayout.talkTagSize
    let half = size.width / 2
    let x = min(max(tagX, half), max(half, width - half))
    return Text(MinutesDateFormat.clock(time))
      .font(MemoraTypography.secondary.weight(.semibold).monospacedDigit())
      .foregroundStyle(MemoraPalette.actionLabel)
      .frame(width: size.width, height: size.height)
      .background(MemoraPalette.action,
                  in: RoundedRectangle(cornerRadius: MinutesLayout.talkTagRadius, style: .continuous))
      .position(x: x, y: -size.height / 2 - 2)
      .allowsHitTesting(false)
  }

  private func tapSeek(at x: CGFloat, width: CGFloat, onSeek: (TimeInterval) -> Void) {
    guard duration > 0 else { return }
    let clamped = min(max(0, x), width)
    let raw = TimeInterval(clamped / width) * duration
    onSeek(nearestSpeechStart(to: raw, width: width) ?? raw)
  }

  private func dragChanged(at rawX: CGFloat, translation: CGPoint, width: CGFloat) {
    guard duration > 0 else { return }
    let dx = translation.x
    let dy = translation.y
    if !isHorizontalDrag {
      // A vertical swipe belongs to the page's scroll view.
      guard abs(dx) > abs(dy) * 1.4, abs(dx) >= 8 else { return }
      isHorizontalDrag = true
    }
    let x = min(max(0, rawX), width)
    let raw = TimeInterval(x / width) * duration
    tagX = x
    if let snap = nearestSpeechStart(to: raw, width: width) {
      if snappedStart != snap {
        snappedStart = snap
        InteractionFeedback.shared.send(.selection)
      }
      if reduceMotion {
        dragTime = snap
      } else {
        withAnimation(.spring(duration: 0.18, bounce: 0.12)) {
          dragTime = snap
        }
      }
    } else {
      snappedStart = nil
      dragTime = raw
    }
  }

  private func dragEnded(commit: Bool, onSeek: (TimeInterval) -> Void) {
    defer {
      isHorizontalDrag = false
      dragTime = nil
      snappedStart = nil
    }
    guard commit, duration > 0, isHorizontalDrag, let time = dragTime else { return }
    onSeek(time)
  }

  private func nearestSpeechStart(to time: TimeInterval, width: CGFloat) -> TimeInterval? {
    guard duration > 0 else { return nil }
    var best: TimeInterval?
    var bestDistance = CGFloat.greatestFiniteMagnitude
    for span in lanes.flatMap(\.spans) {
      let start = span.start
      guard start >= 0, start <= duration else { continue }
      let distance = abs(CGFloat(start / duration) * width - CGFloat(time / duration) * width)
      if distance <= 8, distance < bestDistance {
        best = start
        bestDistance = distance
      }
    }
    return best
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
  var tone: MemoraTone?
  @Environment(\.colorScheme) private var colorScheme

  var body: some View {
    let pen = tone?.ink(isDark: colorScheme == .dark).mark ?? MemoraPalette.textPrimary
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
      context.stroke(ink, with: .color(pen), style: StrokeStyle(lineWidth: 5.2, lineCap: .round))
    }
  }
}

/// Reads the ticking position in a view of its own, so the lines above are not
/// redrawn while the recording plays.
private struct MemoraTalkPlayhead: View {
  var player: AudioPlayerService
  var duration: TimeInterval
  var dragTime: TimeInterval?

  var body: some View {
    let current = dragTime ?? player.currentTime
    GeometryReader { geometry in
      Capsule()
        .fill(MemoraPalette.danger)
        .frame(width: 2)
        .offset(x: min(1, max(0, current / duration)) * geometry.size.width - 1)
        .opacity(current > 0 || dragTime != nil ? 1 : 0)
    }
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }
}

/// UIKit pan surface so vertical swipes fail immediately and stay with the
/// enclosing scroll view, while taps and horizontal drags seek the talk map.
private struct TalkMapSeekSurface: UIViewRepresentable {
  var onTap: (CGFloat) -> Void
  var onDragChanged: (CGFloat, CGPoint) -> Void
  var onDragEnded: (Bool) -> Void

  func makeCoordinator() -> Coordinator { Coordinator(self) }

  func makeUIView(context: Context) -> UIView {
    let view = UIView()
    view.backgroundColor = .clear
    let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
    let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handlePan(_:)))
    pan.delegate = context.coordinator
    pan.maximumNumberOfTouches = 1
    tap.require(toFail: pan)
    view.addGestureRecognizer(tap)
    view.addGestureRecognizer(pan)
    return view
  }

  func updateUIView(_ uiView: UIView, context: Context) {
    context.coordinator.parent = self
  }

  final class Coordinator: NSObject, UIGestureRecognizerDelegate {
    var parent: TalkMapSeekSurface

    init(_ parent: TalkMapSeekSurface) {
      self.parent = parent
    }

    @objc func handleTap(_ recognizer: UITapGestureRecognizer) {
      guard let view = recognizer.view else { return }
      parent.onTap(recognizer.location(in: view).x)
    }

    @objc func handlePan(_ recognizer: UIPanGestureRecognizer) {
      guard let view = recognizer.view else { return }
      switch recognizer.state {
      case .began, .changed:
        parent.onDragChanged(recognizer.location(in: view).x, recognizer.translation(in: view))
      case .ended:
        parent.onDragEnded(true)
      case .cancelled, .failed:
        parent.onDragEnded(false)
      default:
        break
      }
    }

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
      guard let pan = gestureRecognizer as? UIPanGestureRecognizer, let view = pan.view else { return true }
      let velocity = pan.velocity(in: view)
      return abs(velocity.x) > abs(velocity.y) * 1.4
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
      false
    }
  }
}
