import SwiftUI

/// Position line inside the playback card. While dragging, it snaps to the
/// start of a speech span within 8pt and shows the time in a small dark tag
/// above the finger; releasing seeks to the shown time.
struct MeetingPlaybackScrubber: View {
  var player: AudioPlayerService
  var duration: TimeInterval
  var speechStarts: [TimeInterval]
  var isDisabled: Bool
  var togglesControls: () -> Void

  @State private var dragTime: TimeInterval?
  @State private var snappedStart: TimeInterval?
  @State private var tagX: CGFloat = 0
  @State private var isPinching = {
    #if DEBUG
    DebugUIPreview.isRequested("playback-waveform-open")
    #else
    false
    #endif
  }()
  @State private var levels: [Float] = []
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private static let snapDistance: CGFloat = 8

  var body: some View {
    let activeTime = dragTime ?? player.currentTime
    let fraction = duration > 0 ? min(1, max(0, activeTime / duration)) : 0

    HStack(spacing: MemoraSpacing.sm) {
      GeometryReader { geometry in
        let width = max(1, geometry.size.width)
        ZStack(alignment: .leading) {
          if isPinching {
            waveforms(width: width, height: geometry.size.height, fraction: fraction)
              .transition(.opacity)
          } else {
            Capsule()
              .fill(MemoraPalette.border)
              .frame(height: 3)
            Capsule()
              .fill(MemoraPalette.textPrimary)
              .frame(width: max(2, width * fraction), height: 3)
          }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .gesture(dragGesture(width: width))
        .simultaneousGesture(
          MagnifyGesture(minimumScaleDelta: 0.05)
            .onEnded { value in
              // It stays open for the finger that searches next; pinching in
              // closes it again.
              if value.magnification > 1.06 { setOpen(true) }
              if value.magnification < 0.94 { setOpen(false) }
            }
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("再生位置")
        .accessibilityValue(MinutesDateFormat.clock(activeTime))
        .accessibilityAdjustableAction { direction in
          guard !isDisabled, duration > 0 else { return }
          let step: TimeInterval = 15
          switch direction {
          case .increment: player.seek(to: min(duration, player.currentTime + step))
          case .decrement: player.seek(to: max(0, player.currentTime - step))
          @unknown default: break
          }
        }
      }
      .frame(height: isPinching ? 64 : MinutesLayout.playbackHeight)
      .animation(reduceMotion ? nil : .interpolatingSpring(stiffness: 220, damping: 20), value: isPinching)
      .overlay(alignment: .topLeading) {
        if dragTime != nil {
          Text(MinutesDateFormat.clock(activeTime))
            .font(MemoraTypography.secondary.weight(.semibold).monospacedDigit())
            .foregroundStyle(MemoraPalette.actionLabel)
            .frame(width: MinutesLayout.talkTagSize.width, height: MinutesLayout.talkTagSize.height)
            .background(
              MemoraPalette.action,
              in: RoundedRectangle(cornerRadius: MinutesLayout.talkTagRadius, style: .continuous)
            )
            .position(x: min(max(tagX, MinutesLayout.talkTagSize.width / 2), max(MinutesLayout.talkTagSize.width / 2, 1)), y: -MinutesLayout.talkTagSize.height / 2 - 2)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
      }
      .accessibilityHidden(false)

      Button(action: togglesControls) {
        Text(timeText)
          .font(MemoraTypography.metadata.monospacedDigit())
          .foregroundStyle(MemoraPalette.textSecondary)
          .lineLimit(1)
          .fixedSize(horizontal: true, vertical: false)
          .frame(minHeight: MemoraSpacing.touchTarget)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel("再生位置")
      .accessibilityValue(timeText)
      .accessibilityHint("タップして再生速度と15秒送りを開きます")
    }
  }

  private var timeText: String {
    let current = dragTime ?? player.currentTime
    return "\(MinutesDateFormat.clock(current)) / \(MinutesDateFormat.clock(duration))"
  }

  private func dragGesture(width: CGFloat) -> some Gesture {
    DragGesture(minimumDistance: 0)
      .onChanged { value in
        guard !isDisabled, duration > 0 else { return }
        let x = min(max(0, value.location.x), width)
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
      .onEnded { _ in
        guard !isDisabled, duration > 0 else { return }
        if let time = dragTime { player.seek(to: time) }
        dragTime = nil
        snappedStart = nil
      }
  }

  private func setOpen(_ open: Bool) {
    guard open != isPinching else { return }
    withAnimation(reduceMotion ? nil : .interpolatingSpring(stiffness: 220, damping: 20)) { isPinching = open }
  }

  private func waveforms(width: CGFloat, height: CGFloat, fraction: Double) -> some View {
    Canvas { context, size in
      let centerY = size.height * 0.5
      let count = levels.count
      for index in levels.indices {
        let place = (CGFloat(index) + 0.5) / CGFloat(max(count, 1))
        let barHeight = max(3, CGFloat(levels[index]) * size.height * 0.72)
        let rect = CGRect(x: place * size.width - 1.1, y: centerY - barHeight / 2, width: 2.2, height: barHeight)
        context.fill(Path(roundedRect: rect, cornerRadius: rect.width * 0.5),
                     with: .color(MemoraPalette.textPrimary.opacity(Double(place) <= fraction ? 1 : 0.25)))
      }
      let playX = CGFloat(fraction) * size.width
      context.fill(Path(CGRect(x: playX - 0.75, y: size.height * 0.08, width: 1.5, height: size.height * 0.84)),
                   with: .color(MemoraPalette.textPrimary))
    }
    .frame(width: width, height: height)
    .task(id: player.loadedInput) {
      guard let input = player.loadedInput else { return }
      let read = await PlaybackWaveform.levels(of: input)
      if !Task.isCancelled { levels = read }
    }
  }

  private func nearestSpeechStart(to time: TimeInterval, width: CGFloat) -> TimeInterval? {
    guard duration > 0 else { return nil }
    var best: TimeInterval?
    var bestDistance = CGFloat.greatestFiniteMagnitude
    for start in speechStarts where start >= 0 && start <= duration {
      let distance = abs(CGFloat(start / duration) * width - CGFloat(time / duration) * width)
      if distance <= Self.snapDistance, distance < bestDistance {
        best = start
        bestDistance = distance
      }
    }
    return best
  }
}
