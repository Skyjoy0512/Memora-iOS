import SwiftUI
import UIKit

/// Lets a folder adopt a recurring calendar series without first recording it.
/// Only series with EventKit's external identifier are offered, so a later
/// occurrence can be matched again.
struct AutoFilingSeriesPickerSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.openURL) private var openURL
  var folderID: UUID

  @State private var access = CalendarService.access
  @State private var series: [UpcomingCalendarSeries] = []
  @State private var isLoading = false
  @State private var failure: String?

  var body: some View {
    NavigationStack {
      Group {
        switch access {
        case .granted:
          grantedContent
        case .denied:
          deniedContent
        case .unknown:
          permissionContent
        }
      }
      .navigationTitle("定例会を追加")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          ToolbarIconButton("閉じる", icon: .xmark) { dismiss() }
        }
      }
      .task { await refresh() }
    }
    .presentationDetents([.medium, .large])
    .presentationDragIndicator(.visible)
  }

  private var grantedContent: some View {
    Group {
      if isLoading {
        MemoraLoadingLabel(label: "カレンダーを読み込んでいます…")
          .frame(maxWidth: .infinity, maxHeight: .infinity)
      } else if series.isEmpty {
        MemoraEmptyState(
          illustration: .calendar,
          title: "定例会が見つかりません",
          message: "今後60日以内に、繰り返しの予定がありません。カレンダーに定例会を追加すると、ここから選べます。"
        )
      } else {
        List {
          Section {
            ForEach(series) { item in
              Button { add(item) } label: {
                row(item)
              }
              .buttonStyle(.plain)
              .listRowBackground(Color.clear)
              .listRowSeparator(.hidden)
              .listRowInsets(EdgeInsets(top: 0, leading: MemoraSpacing.screen,
                                        bottom: 0, trailing: MemoraSpacing.screen))
            }
          } footer: {
            Text("同じ定例会の次回以降の議事録を、このフォルダへ自動で追加します。")
          }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
      }
      if let failure {
        Text(failure)
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.danger)
          .padding(.horizontal, MemoraSpacing.screen)
      }
    }
    .background(MemoraPalette.background)
  }

  private var permissionContent: some View {
    VStack(spacing: MemoraSpacing.lg) {
      Image(icon: .calendar, size: 28)
        .foregroundStyle(MemoraPalette.textSecondary)
      Text("カレンダーへのアクセスが必要です")
        .font(MemoraTypography.sectionHeading)
        .multilineTextAlignment(.center)
      Text("定例会を選ぶために、カレンダーの予定を読み取ります。予定を変更することはありません。")
        .font(MemoraTypography.secondary)
        .foregroundStyle(MemoraPalette.textSecondary)
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
      Button("カレンダーへのアクセスを許可") {
        Task {
          _ = await CalendarService.requestAccess()
          await refresh()
        }
      }
      .buttonStyle(MemoraButtonStyle())
    }
    .frame(maxWidth: MemoraSpacing.messageWidth)
    .padding(MemoraSpacing.screen)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(MemoraPalette.background)
  }

  private var deniedContent: some View {
    VStack(spacing: MemoraSpacing.lg) {
      Image(icon: .calendar, size: 28)
        .foregroundStyle(MemoraPalette.textSecondary)
      Text("カレンダーを読み取れません")
        .font(MemoraTypography.sectionHeading)
        .multilineTextAlignment(.center)
      Text("設定でカレンダーへのアクセスを許可すると、定例会を選べます。")
        .font(MemoraTypography.secondary)
        .foregroundStyle(MemoraPalette.textSecondary)
        .multilineTextAlignment(.center)
      Button("設定を開く") {
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
      }
      .buttonStyle(MemoraButtonStyle(emphasis: .secondary))
    }
    .frame(maxWidth: MemoraSpacing.messageWidth)
    .padding(MemoraSpacing.screen)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(MemoraPalette.background)
  }

  private func row(_ item: UpcomingCalendarSeries) -> some View {
    HStack(spacing: MemoraSpacing.md) {
      Image(icon: .calendar, size: 18)
        .foregroundStyle(MemoraPalette.textSecondary)
        .frame(width: ProjectLayout.iconSide, height: 24)
      VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
        Text(item.title)
          .font(MemoraTypography.rowTitle)
          .lineLimit(2)
        Text(detail(item))
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .lineLimit(2)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      Image(icon: .chevronRight, size: 11)
        .foregroundStyle(MemoraPalette.textSecondary)
    }
    .padding(.vertical, MemoraSpacing.md)
    .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
    .contentShape(Rectangle())
    .accessibilityElement(children: .combine)
  }

  private func detail(_ item: UpcomingCalendarSeries) -> String {
    var parts = [MemoraFormat.meetingDate(item.nextStart)]
    if let recurrence = item.recurrenceSummary { parts.append(recurrence) }
    return parts.joined(separator: " · ")
  }

  private func refresh() async {
    access = CalendarService.access
    guard access == .granted else { return }
    isLoading = true
    let found = CalendarService.recurringSeries()
    guard !Task.isCancelled else { return }
    series = found
    isLoading = false
  }

  private func add(_ item: UpcomingCalendarSeries) {
    failure = nil
    let saved = model.saveAutoFilingRule(
      folderID: folderID,
      series: CalendarEventSeries(
        externalIdentifier: item.externalIdentifier,
        calendarIdentifier: item.calendarIdentifier,
        title: item.title,
        isRecurring: true,
        recurrenceSummary: item.recurrenceSummary
      ),
      title: item.title
    )
    guard saved else {
      failure = "自動追加を保存できませんでした。フォルダの状態を確認してください。"
      InteractionFeedback.shared.send(.error)
      return
    }
    InteractionFeedback.shared.send(.success)
    dismiss()
  }
}
