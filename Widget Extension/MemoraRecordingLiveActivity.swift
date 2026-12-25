import ActivityKit
import SwiftUI
import WidgetKit

struct MemoraRecordingLiveActivity: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: MemoraRecordingAttributes.self) { context in
      MemoraLiveActivityView(context: context)
        .activityBackgroundTint(MemoraWidgetInk.card)
        .activitySystemActionForegroundColor(MemoraWidgetInk.ink)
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

  private var lockScreenContent: some View {
    VStack(alignment: .leading, spacing: 4) {
      HStack(alignment: .center, spacing: 6) {
        if paused {
          Image(icon: .pauseFill, size: 14)
            .foregroundStyle(MemoraWidgetInk.secondaryText)
        } else {
          MemoraWidgetRecordingDot(size: 9)
        }
        Text(liveActivityTitle(context))
          .font(MemoraWidgetInk.heading)
          .foregroundStyle(MemoraWidgetInk.ink)
          .lineLimit(1)
        Spacer(minLength: 8)
        elapsedText(context.state)
          .font(MemoraWidgetInk.liveTime.monospacedDigit().weight(.semibold))
          .foregroundStyle(paused ? MemoraWidgetInk.secondaryText : MemoraWidgetInk.ink)
      }
      Text(paused ? "一時停止中 · 端末に保存" : "録音中 · 端末に保存")
        .font(.caption)
        .foregroundStyle(MemoraWidgetInk.secondaryText)
      MemoraWidgetVoiceLine(isPaused: paused)
        .frame(maxWidth: .infinity)
        .padding(.top, 2)
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 12)
  }
}

private func liveActivityTitle(_ context: ActivityViewContext<MemoraRecordingAttributes>) -> String {
  let stateTitle = context.state.title.trimmingCharacters(in: .whitespacesAndNewlines)
  if !stateTitle.isEmpty { return stateTitle }
  let attributeTitle = context.attributes.title.trimmingCharacters(in: .whitespacesAndNewlines)
  return attributeTitle.isEmpty ? "新規のレコーディング" : attributeTitle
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
