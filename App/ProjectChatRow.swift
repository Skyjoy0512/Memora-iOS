import SwiftUI

struct ProjectChatRow: View {
  var thread: ProjectChatThread
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Namespace private var zoom

  var body: some View {
    NavigationLink {
      if reduceMotion {
        ProjectChatView(threadID: thread.id)
      } else {
        ProjectChatView(threadID: thread.id)
          .navigationTransition(.zoom(sourceID: thread.id, in: zoom))
      }
    } label: {
      HStack(alignment: .center, spacing: MemoraSpacing.md) {
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          Text(thread.title)
            .font(MemoraTypography.rowTitle)
            .foregroundStyle(MemoraPalette.textPrimary)
            .lineLimit(2)
            .multilineTextAlignment(.leading)
          Text(timeLabel)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        MemoraDisclosureArrow()
      }
      .padding(.vertical, MemoraSpacing.md)
      .frame(maxWidth: .infinity, minHeight: MemoraSpacing.rowDetailedHeight, alignment: .leading)
      .contentShape(Rectangle())
      .accessibilityElement(children: .combine)
      .matchedTransitionSource(id: thread.id, in: zoom)
    }
    .buttonStyle(MemoraRowButtonStyle())
    .memoraEnter()
  }

  private var timeLabel: String {
    let date = thread.updatedAt
    let calendar = Calendar.current
    let day: String
    if calendar.isDateInToday(date) {
      day = "今日"
    } else if calendar.isDateInYesterday(date) {
      day = "昨日"
    } else {
      day = Self.dayFormatter.string(from: date)
    }
    return "\(day) \(MemoraFormat.meetingTime(date))"
  }

  private static let dayFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "ja_JP")
    formatter.calendar = Calendar(identifier: .gregorian)
    formatter.dateFormat = "M/d(E)"
    return formatter
  }()
}
