import SwiftUI

struct AgentActivityView: View {
  var steps: [AgentStep]
  var isRunning: Bool
  var isWaiting = false
  var openSource: ((UUID) -> Void)?
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.memoraAuroraActive) private var auroraActive
  @State private var isExpanded = false

  var body: some View {
    let summary = AgentActivitySummary(steps: steps, isRunning: isRunning, isWaiting: isWaiting)
    DisclosureGroup(isExpanded: $isExpanded) {
      VStack(alignment: .leading, spacing: 16) {
        if steps.count > 24 { Text("直近24件を表示").font(MemoraTypography.metadata).foregroundStyle(memoraAuroraSecondary(auroraActive)) }
        ForEach(steps.suffix(24)) { step in
          VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
              status(step).frame(width: 18)
              Text(step.title).font(.subheadline.weight(.medium))
              Spacer(minLength: 0)
              Text(stateLabel(step)).font(MemoraTypography.metadata).foregroundStyle(memoraAuroraSecondary(auroraActive))
            }
            if let detail = step.detail, !detail.isEmpty {
              Text(detail).font(.footnote).foregroundStyle(memoraAuroraSecondary(auroraActive)).textSelection(.enabled)
            }
            if !step.results.isEmpty || !step.output.isEmpty || step.query != nil {
              DisclosureGroup("取得した情報") {
                VStack(alignment: .leading, spacing: 8) {
                  if let query = step.query { Text("検索語: " + query).font(MemoraTypography.metadata).foregroundStyle(memoraAuroraSecondary(auroraActive)) }
                  ForEach(Array(step.results.prefix(20).enumerated()), id: \.offset) { _, result in
                    if let id = result.meetingID, let openSource {
                      Button(result.title, icon: .docText) { openSource(id) }
                        .frame(minHeight: 44).multilineTextAlignment(.leading)
                    } else {
                      Text(result.title).font(.footnote)
                    }
                    if let subtitle = result.subtitle { Text(subtitle).font(MemoraTypography.metadata).foregroundStyle(memoraAuroraSecondary(auroraActive)) }
                  }
                  ForEach(Array(step.output.prefix(8).enumerated()), id: \.offset) { _, line in
                    Text(verbatim: line).font(MemoraTypography.metadata).foregroundStyle(memoraAuroraSecondary(auroraActive)).textSelection(.enabled)
                  }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.top, MemoraSpacing.sm)
              }.font(.footnote)
            }
          }
        }
      }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, MemoraSpacing.md)
    } label: {
      Text(summary.label).font(.footnote).foregroundStyle(memoraAuroraSecondary(auroraActive)).frame(minHeight: 44)
    }
    .tint(.primary)
    .animation(reduceMotion ? nil : MemoraMotion.control, value: isExpanded)
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private func stateLabel(_ step: AgentStep) -> String {
    switch step.state {
    case .done: "完了"
    case .failed: "失敗"
    case .declined: "実行せず"
    case .running: isRunning ? (isWaiting ? "確認待ち" : "実行中") : "中断"
    }
  }

  @ViewBuilder private func status(_ step: AgentStep) -> some View {
    if step.state == .failed {
      Image(icon: .exclamationmarkTriangle, size: 12).accessibilityLabel(stateLabel(step))
    } else if step.state == .declined {
      Image(icon: .minusCircle, size: 12).accessibilityLabel(stateLabel(step))
    } else {
      MemoraDoneIcon(icon: step.icon, isDone: step.state == .done, size: 16)
        .accessibilityLabel(stateLabel(step))
    }
  }
}
