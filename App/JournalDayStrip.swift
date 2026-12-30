import SwiftUI

/// The week around the selected day: one small line per day, the weekday and
/// date above it, and the chosen day on a quiet rounded surface. Tapping a day
/// moves the day page there.
struct JournalDayStrip: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.dynamicTypeSize) private var typeSize
  @Binding var selectedDate: Date
  var meetings: [Meeting]
  var activityDays: Set<Date>
  var selectionNamespace: Namespace.ID

  @ScaledMetric(relativeTo: .body) private var accessibleCellWidth = 64.0
  @ScaledMetric(relativeTo: .body) private var accessibleCellHeight = 96.0

  private let calendar = Calendar.current

  private var days: [Date] {
    let start = startOfWeek(containing: selectedDate)
    return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
  }

  var body: some View {
    if typeSize.isAccessibilitySize {
      ScrollViewReader { proxy in
        ScrollView(.horizontal) {
          HStack(alignment: .top, spacing: MemoraSpacing.sm) {
            ForEach(days, id: \.self) { day in
              dayButton(day)
                .frame(width: accessibleCellWidth)
                .id(day)
            }
          }
          .padding(.horizontal, MemoraSpacing.md)
        }
        .scrollIndicators(.hidden)
        .onAppear {
          proxy.scrollTo(calendar.startOfDay(for: selectedDate), anchor: .center)
        }
        .onChange(of: selectedDate) { _, day in
          proxy.scrollTo(calendar.startOfDay(for: day), anchor: .center)
        }
      }
      .frame(maxWidth: .infinity)
      .animation(reduceMotion ? nil : .timingCurve(0.4, 0.1, 0.3, 1, duration: 0.44), value: selectedDate)
    } else {
      HStack(alignment: .top, spacing: 0) {
        ForEach(days, id: \.self) { day in
          dayButton(day)
        }
      }
      .padding(.horizontal, MemoraSpacing.md)
      .frame(maxWidth: .infinity)
      .animation(reduceMotion ? nil : .timingCurve(0.4, 0.1, 0.3, 1, duration: 0.44), value: selectedDate)
    }
  }

  private func dayButton(_ day: Date) -> some View {
    let dayStart = calendar.startOfDay(for: day)
    let isSelected = calendar.isDate(day, inSameDayAs: selectedDate)
    let isToday = calendar.isDateInToday(day)
    let isFuture = dayStart > calendar.startOfDay(for: .now)
    let hasLine = activityDays.contains(dayStart) || dayStart <= calendar.startOfDay(for: .now)
    let numberColor = isSelected || !isFuture ? MemoraPalette.textPrimary : MemoraPalette.textSecondary

    return Button {
      guard !isSelected else { return }
      InteractionFeedback.shared.send(.selection)
      selectedDate = dayStart
    } label: {
      VStack(spacing: MemoraSpacing.xxs) {
        Text(MemoraFormat.weekdaySymbol(day))
          .font(MemoraTypography.caption)
          .foregroundStyle(MemoraPalette.textSecondary)
          .lineLimit(1)
        Text(verbatim: "\(calendar.component(.day, from: day))")
          .font(MemoraTypography.body)
          .foregroundStyle(numberColor)
          .lineLimit(1)
          .minimumScaleFactor(0.7)
          .id(isSelected ? "selected-\(dayStart.timeIntervalSince1970)" : "day-\(dayStart.timeIntervalSince1970)")
          .transition(reduceMotion ? .opacity : .offset(y: 16).combined(with: .opacity))
        Group {
          if hasLine {
            let talks = JournalDigest.talkHours(on: day, meetings: meetings, calendar: calendar)
            MemoraDayLine(
              segments: JournalDayLinePlan.mini(talkHours: talks, length: 32, loop: 4.5),
              axis: .horizontal,
              lineWidth: 1.4,
              isWritten: false
            )
            .frame(width: 32, height: 13)
          } else {
            Color.clear.frame(width: 32, height: 13)
          }
        }
        .accessibilityHidden(true)
      }
      .frame(maxWidth: .infinity)
      .frame(minHeight: typeSize.isAccessibilitySize ? accessibleCellHeight : 72)
      .background {
        if isSelected {
          RoundedRectangle(cornerRadius: JournalRadius.daySelection, style: .continuous)
            .fill(MemoraPalette.selection)
            .matchedGeometryEffect(id: "journal.selectedDay", in: selectionNamespace)
            .frame(width: typeSize.isAccessibilitySize ? accessibleCellWidth - MemoraSpacing.sm : 40)
        }
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(dayAccessibilityLabel(day, isMarked: activityDays.contains(dayStart), isToday: isToday))
    .accessibilityAddTraits(isSelected ? .isSelected : [])
  }

  private func dayAccessibilityLabel(_ day: Date, isMarked: Bool, isToday: Bool) -> String {
    var parts = [MemoraFormat.longDate(day)]
    if isToday { parts.append("今日") }
    parts.append(isMarked ? "記録あり" : "記録なし")
    return parts.joined(separator: "、")
  }

  private func startOfWeek(containing date: Date) -> Date {
    let day = calendar.startOfDay(for: date)
    let weekday = calendar.component(.weekday, from: day)
    // Monday is the first column, as on a Japanese paper calendar.
    let offset = (weekday - 2 + 7) % 7
    return calendar.date(byAdding: .day, value: -offset, to: day) ?? day
  }
}
