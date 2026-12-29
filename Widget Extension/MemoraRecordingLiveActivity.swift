import ActivityKit
import SwiftUI
import WidgetKit

struct MemoraRecordingLiveActivity: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: MemoraRecordingAttributes.self) { context in
      MemoraLiveActivityView(context: context)
        .activityBackgroundTint(liveActivityTone(context).ink(isDark: false).surface)
        .activitySystemActionForegroundColor(liveActivityTone(context).ink(isDark: false).text)
        .widgetURL(URL(string: "memora://recording"))
    } dynamicIsland: { context in
      let paused = context.state.isPaused
      let title = liveActivityTitle(context)
      return DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          HStack(spacing: 5) {
            if paused {
              Image(icon: .pauseFill, size: 14)
                .foregroundStyle(.secondary)
            } else {
              MemoraWidgetRecordingDot(size: 9)
            }
            Text(title)
              .font(MemoraWidgetInk.heading)
              .lineLimit(1)
          }
        }
        DynamicIslandExpandedRegion(.trailing) {
          elapsedText(context.state)
            .font(MemoraWidgetInk.liveTime.monospacedDigit().weight(.semibold))
            .foregroundStyle(paused ? Color.secondary : Color.primary)
        }
        DynamicIslandExpandedRegion(.bottom) {
          VStack(alignment: .leading, spacing: 4) {
            MemoraWidgetVoiceLine(isPaused: paused)
              .frame(maxWidth: .infinity)
            Text(paused ? "一時停止中" : "このiPhoneに安全に保存しています")
              .font(.caption)
              .foregroundStyle(.secondary)
          }
        }
      } compactLeading: {
        if paused {
          Image(icon: .pauseFill, size: 16)
            .foregroundStyle(.white)
        } else {
          MemoraWidgetMark(width: 24, tint: .white)
        }
      } compactTrailing: {
        elapsedText(context.state)
          .font(.caption2.monospacedDigit())
          .foregroundStyle(paused ? Color.secondary : Color.white)
          .frame(width: 42)
      } minimal: {
        if paused {
          Image(icon: .pauseFill, size: 14)
            .foregroundStyle(.secondary)
        } else {
          MemoraWidgetRecordingDot(size: 10)
        }
      }
      .keylineTint(.primary)
      .widgetURL(URL(string: "memora://recording"))
    }
    .supplementalActivityFamilies([.small, .medium])
  }
}

private struct MemoraLiveActivityView: View {
  @Environment(\.activityFamily) private var activityFamily
  var context: ActivityViewContext<MemoraRecordingAttributes>

  private var paused: Bool { context.state.isPaused }

  var body: some View {
    if activityFamily == .small {
      watchContent
        .environment(\.colorScheme, .dark)
    } else {
      lockScreenContent
    }
  }

  /// Watch Smart Stack (`.small`): the same recording state in a compact card.
  private var watchContent: some View {
    VStack(alignment: .leading, spacing: 4) {
      HStack(spacing: 4) {
        if paused {
          Image(icon: .pauseFill, size: 11)
            .foregroundStyle(.secondary)
        } else {
          MemoraWidgetRecordingDot(size: 7)
        }
        Text(paused ? "一時停止中" : "録音中")
          .font(.caption2.weight(.medium))
          .foregroundStyle(.secondary)
      }
      MemoraWidgetVoiceLine(isPaused: paused)
        .frame(maxWidth: .infinity)
      elapsedText(context.state)
        .font(MemoraWidgetInk.liveTime.monospacedDigit().weight(.semibold))
        .foregroundStyle(paused ? Color.secondary : Color.white)
    }
    .padding(10)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    .background(Color.black, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
  }

  /// The card takes the colour of the folder the recording goes to. It uses
  /// the light values in both modes: the Lock Screen itself has no dark page.
  private var lockScreenContent: some View {
    let ink = liveActivityTone(context).ink(isDark: false)
    let state = [paused ? "一時停止中" : "録音中", context.state.folderName]
      .compactMap { $0 }.joined(separator: " · ")
    return VStack(alignment: .leading, spacing: 10) {
      HStack(alignment: .top, spacing: 12) {
        VStack(alignment: .leading, spacing: 4) {
          HStack(spacing: 6) {
            if paused {
              Image(icon: .pauseFill, size: 12)
            } else {
              MemoraWidgetRecordingDot(size: 9)
                .environment(\.colorScheme, ink.hasLightText ? .dark : .light)
            }
            Text(state)
              .font(.footnote)
              .lineLimit(1)
          }
          .foregroundStyle(ink.sub)
          Text(liveActivityTitle(context))
            .font(MemoraWidgetInk.title)
            .lineLimit(1)
        }
        Spacer(minLength: 0)
        elapsedText(context.state)
          .font(MemoraWidgetInk.liveClock)
          .monospacedDigit()
          .foregroundStyle(paused ? ink.sub : ink.text)
          .multilineTextAlignment(.trailing)
          .minimumScaleFactor(0.7)
      }
      MemoraWidgetVoiceLine(isPaused: paused, tone: ink)
        .frame(maxWidth: 190)
    }
    .foregroundStyle(ink.text)
    .padding(.horizontal, 20)
    .padding(.vertical, 16)
  }
}

private func liveActivityTone(_ context: ActivityViewContext<MemoraRecordingAttributes>) -> MemoraTone {
  context.state.tone.flatMap(MemoraTone.init(rawValue:)) ?? .suna
}

private func liveActivityTitle(_ context: ActivityViewContext<MemoraRecordingAttributes>) -> String {
  let stateTitle = context.state.title.trimmingCharacters(in: .whitespacesAndNewlines)
  if !stateTitle.isEmpty { return stateTitle }
  let attributeTitle = context.attributes.title.trimmingCharacters(in: .whitespacesAndNewlines)
  return attributeTitle.isEmpty ? "新しい録音" : attributeTitle
}

/// A live timer while recording; the frozen elapsed time while paused, so the
/// number never keeps counting during a pause.
@ViewBuilder
private func elapsedText(_ state: MemoraRecordingAttributes.ContentState) -> some View {
  if state.isPaused {
    Text(formatElapsed(state.pausedElapsed))
  } else {
    Text(timerInterval: state.startedAt...Date.distantFuture, countsDown: false)
  }
}

private func formatElapsed(_ interval: TimeInterval) -> String {
  let total = max(0, Int(interval))
  let hours = total / 3_600
  let minutes = (total % 3_600) / 60
  let seconds = total % 60
  if hours > 0 {
    return String(format: "%d:%02d:%02d", hours, minutes, seconds)
  }
  return String(format: "%02d:%02d", minutes, seconds)
}
