import SwiftUI
import EventKit

/// Confirms an agent's change before anything outside the screen changes.
/// Calendar changes show date tiles that turn into the calendar drawing only
/// when the real event has been saved.
struct AgentApprovalSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var store = AgentApprovalSheet.Store.shared
  var approval: AgentApproval
  @State private var selectedIDs: Set<UUID> = []
  @State private var isWorking = false
  @State private var didInitialize = false
  @State private var showsFinish = false
  @State private var watchdogTask: Task<Void, Never>?

  private var calendarItems: [AgentApproval.CalendarItem] {
    approval.calendarItems ?? []
  }

  private var isCalendar: Bool { !calendarItems.isEmpty }

  private var selectedItems: [AgentApproval.CalendarItem] {
    calendarItems.filter { selectedIDs.contains($0.id) }
  }

  private var completedIDs: Set<UUID> {
    store.completedIDs[approval.id] ?? []
  }

  private var allSelectedCompleted: Bool {
    !selectedItems.isEmpty && selectedItems.allSatisfy { completedIDs.contains($0.id) }
  }

  private var failure: String? {
    store.failures[approval.id]
  }

  var body: some View {
    ZStack {
      MemoraPalette.background.ignoresSafeArea()
      ScrollView {
        VStack(alignment: .leading, spacing: MemoraSpacing.xl) {
          header
          description
          if isCalendar {
            calendarCard
            calendarChoice
            note
            actionArea
          } else {
            genericCard
            actionArea
          }
        }
        .padding(.horizontal, MemoraSpacing.screen)
        .padding(.top, MemoraSpacing.md)
        .padding(.bottom, MemoraSpacing.xxl)
        .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
        .frame(maxWidth: .infinity)
      }
    }
    .presentationDetents([.fraction(0.77), .large])
    .presentationDragIndicator(.visible)
    .presentationBackground(MemoraPalette.background)
    .onAppear {
      guard !didInitialize else { return }
      didInitialize = true
      selectedIDs = Set(calendarItems.map(\.id))
    }
    .onChange(of: completedIDs) { old, new in
      guard new.count > old.count else { return }
      InteractionFeedback.shared.send(.selection)
      if allSelectedCompleted {
        watchdogTask?.cancel()
        isWorking = false
        showsFinish = true
        Task { @MainActor in
          try? await Task.sleep(for: .milliseconds(900))
          if !Task.isCancelled { dismiss() }
        }
      }
    }
    .onChange(of: failure) { _, message in
      if message != nil {
        watchdogTask?.cancel()
        isWorking = false
      }
    }
    .onChange(of: model.isAIChatResponding) { _, responding in
      guard !responding, isWorking, !allSelectedCompleted else { return }
      failPendingWork()
    }
    .onDisappear { watchdogTask?.cancel() }
  }

  private var header: some View {
    ZStack {
      Text(approval.title)
        .font(MemoraTypography.rowTitle)
        .foregroundStyle(MemoraPalette.textPrimary)
        .multilineTextAlignment(.center)
        .lineLimit(2)
        .accessibilityAddTraits(.isHeader)
      HStack {
        Button {
          InteractionFeedback.shared.send(.tap)
          dismiss()
        } label: {
          Image(icon: .xmark, size: MemoraIconMetrics.glyph)
            .foregroundStyle(MemoraPalette.textPrimary)
            .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
            .contentShape(Circle())
            .memoraGlass(in: Circle(), interactive: true, backed: false)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("閉じる")
        Spacer(minLength: MemoraSpacing.touchTarget)
      }
    }
  }

  private var description: some View {
    Text(isCalendar
      ? "追加する予定です。外すものがあれば、チェックを取ってください。"
      : "内容を確認してから実行してください。押すまで外は変わりません。")
      .font(MemoraTypography.secondary)
      .foregroundStyle(MemoraPalette.textSecondary)
      .fixedSize(horizontal: false, vertical: true)
  }

  private var calendarCard: some View {
    VStack(spacing: 0) {
      ForEach(Array(calendarItems.enumerated()), id: \.element.id) { index, item in
        CalendarApprovalRow(
          item: item,
          isSelected: selectedIDs.contains(item.id),
          isDone: completedIDs.contains(item.id),
          isLocked: isWorking || showsFinish,
          toggle: { toggle(item) }
        )
        if index < calendarItems.count - 1 {
          MemoraRowDivider().padding(.horizontal, MemoraSpacing.lg)
        }
      }
    }
    .background(MemoraPalette.card)
    .clipShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
  }

  private var calendarChoice: some View {
    HStack(spacing: MemoraSpacing.md) {
      Image(icon: .calendar, size: 22)
        .foregroundStyle(MemoraPalette.textPrimary)
        .accessibilityHidden(true)
      Text("入れるカレンダー")
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textPrimary)
      Spacer(minLength: MemoraSpacing.sm)
      Text(defaultCalendarTitle)
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textSecondary)
        .lineLimit(1)
    }
    .padding(.horizontal, MemoraSpacing.lg)
    .frame(minHeight: 52)
    .background(MemoraPalette.card)
    .clipShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    .accessibilityElement(children: .combine)
    .accessibilityLabel("入れるカレンダー、\(defaultCalendarTitle)")
  }

  private var note: some View {
    Text("押すまで、カレンダーは変わりません。")
      .font(MemoraTypography.metadata)
      .foregroundStyle(MemoraPalette.textSecondary)
  }

  private var defaultCalendarTitle: String {
    guard CalendarService.access == .granted,
          let title = EKEventStore().defaultCalendarForNewEvents?.title,
          !title.isEmpty else { return "このiPhoneのカレンダー" }
    return title
  }

  private var genericCard: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      Label(approval.title, icon: approval.icon)
        .font(MemoraTypography.rowTitle)
        .foregroundStyle(MemoraPalette.textPrimary)
      ForEach(Array(approval.lines.enumerated()), id: \.offset) { _, line in
        Text(line)
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
          .textSelection(.enabled)
      }
    }
    .padding(MemoraSpacing.lg)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
  }

  @ViewBuilder
  private var actionArea: some View {
    VStack(spacing: MemoraSpacing.md) {
      if let failure {
        Text(failure)
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.danger)
          .multilineTextAlignment(.center)
          .frame(maxWidth: .infinity)
      }
      if showsFinish || allSelectedCompleted {
        Label("入れました", icon: .checkmark)
          .font(MemoraTypography.rowTitle)
          .foregroundStyle(MemoraPalette.textPrimary)
          .frame(maxWidth: .infinity, minHeight: 52)
          .background(MemoraPalette.card, in: Capsule())
          .accessibilityLabel("入れました")
      } else {
        Button {
          confirm()
        } label: {
          HStack(spacing: MemoraSpacing.sm) {
            if isWorking { MemoraSpinner(size: 18, color: MemoraPalette.actionLabel) }
            Text(confirmLabel)
          }
          .frame(maxWidth: .infinity)
        }
        .buttonStyle(MemoraButtonStyle(height: 52))
        .disabled(isWorking || failure != nil || (isCalendar && selectedItems.isEmpty))
        if failure != nil {
          Button("閉じる") {
            InteractionFeedback.shared.send(.tap)
            dismiss()
          }
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textSecondary)
          .frame(minHeight: MemoraSpacing.touchTarget)
        } else {
          Button(isCalendar ? "入れない" : "やめる") {
            InteractionFeedback.shared.send(.selection)
            model.resolveAgentApproval(false, approvalID: approval.id)
            dismiss()
          }
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textSecondary)
          .frame(minHeight: MemoraSpacing.touchTarget)
          .disabled(isWorking)
        }
      }
    }
  }

  private var confirmLabel: String {
    if isCalendar {
      return "\(selectedItems.count)件を入れる"
    }
    return approval.confirmTitle
  }

  private func toggle(_ item: AgentApproval.CalendarItem) {
    guard !isWorking, !showsFinish else { return }
    InteractionFeedback.shared.send(.selection)
    if selectedIDs.contains(item.id) {
      selectedIDs.remove(item.id)
    } else {
      selectedIDs.insert(item.id)
    }
  }

  private func confirm() {
    guard !isWorking else { return }
    InteractionFeedback.shared.send(.tap)
    if isCalendar {
      guard model.pendingAgentApproval?.id == approval.id else {
        store.markFailed(approvalID: approval.id, message: "入れられませんでした。閉じて、もう一度頼んでください。")
        return
      }
      store.setSelection(selectedIDs, for: approval.id)
      isWorking = true
      model.resolveAgentApproval(true, approvalID: approval.id)
      watchdogTask?.cancel()
      watchdogTask = Task { @MainActor in
        try? await Task.sleep(for: .seconds(20))
        guard !Task.isCancelled, isWorking, !allSelectedCompleted else { return }
        failPendingWork()
      }
    } else {
      model.resolveAgentApproval(true, approvalID: approval.id)
      dismiss()
    }
  }

  private func failPendingWork() {
    guard isWorking else { return }
    watchdogTask?.cancel()
    isWorking = false
    store.markFailed(approvalID: approval.id, message: "入れられませんでした。閉じて、もう一度頼んでください。")
  }
}

private struct CalendarApprovalRow: View {
  var item: AgentApproval.CalendarItem
  var isSelected: Bool
  var isDone: Bool
  var isLocked: Bool
  var toggle: () -> Void
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var bounce = false

  private var month: String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.dateFormat = "MMM"
    return formatter.string(from: item.start).uppercased()
  }

  private var day: String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.dateFormat = "d"
    return formatter.string(from: item.start)
  }

  private var detail: String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "ja_JP")
    formatter.dateFormat = "H:mm"
    let start = formatter.string(from: item.start)
    let end = formatter.string(from: item.end)
    var value = "\(start) – \(end)"
    if let location = item.location, !location.isEmpty { value += " · \(location)" }
    return value
  }

  var body: some View {
    let isStill = reduceMotion
    return HStack(alignment: .center, spacing: MemoraSpacing.md) {
      ZStack {
        if isDone {
          Image(icon: .calendar, size: 24)
            .foregroundStyle(MemoraPalette.textPrimary)
            .transition(isStill ? .opacity : .scale(scale: 0.55).combined(with: .opacity))
        } else {
          VStack(spacing: 0) {
            Text(month)
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.danger)
            Text(day)
              .font(MemoraTypography.body.weight(.semibold))
              .foregroundStyle(MemoraPalette.textPrimary)
              .monospacedDigit()
          }
          .transition(isStill ? .opacity : .scale(scale: 0.55).combined(with: .opacity))
        }
      }
      .frame(width: 44, height: 48)
      .keyframeAnimator(initialValue: CGFloat(1), trigger: isDone) { view, scale in
        view.scaleEffect(scale).rotationEffect(.degrees(isDone && !isStill ? -3 * (scale - 1) * 10 : 0))
      } keyframes: { _ in
        CubicKeyframe(1, duration: 0.01)
        SpringKeyframe(1.1, duration: 0.18, spring: .bouncy)
        SpringKeyframe(1, duration: 0.24, spring: .bouncy)
      }
      .animation(reduceMotion ? nil : .easeOut(duration: 0.30), value: isDone)

      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text(item.title)
          .font(MemoraTypography.rowTitle)
          .foregroundStyle(MemoraPalette.textPrimary)
          .multilineTextAlignment(.leading)
        Text(detail)
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .lineLimit(2)
      }
      .frame(maxWidth: .infinity, alignment: .leading)

      if !isDone {
        Toggle(isOn: Binding(get: { isSelected }, set: { _ in toggle() })) {
          Text(item.title)
        }
        .labelsHidden()
        .tint(MemoraPalette.textPrimary)
        .disabled(isLocked)
        .accessibilityLabel(item.title)
        .accessibilityValue(isSelected ? "入れる" : "入れない")
      } else {
        Image(icon: .checkmark, size: 15)
          .foregroundStyle(MemoraPalette.textPrimary)
          .accessibilityHidden(true)
      }
    }
    .padding(.horizontal, MemoraSpacing.lg)
    .padding(.vertical, MemoraSpacing.md)
    .frame(minHeight: 68)
  }
}

extension AgentApprovalSheet {
  /// Keeps the selected items and real completions between the sheet and the
  /// tool that performs the change.
  @MainActor
  @Observable
  final class Store {
    static let shared = Store()
    var selections: [UUID: Set<UUID>] = [:]
    var completedIDs: [UUID: Set<UUID>] = [:]
    var failures: [UUID: String] = [:]

    func setSelection(_ ids: Set<UUID>, for approvalID: UUID) {
      selections[approvalID] = ids
    }

    func selection(for approvalID: UUID) -> Set<UUID>? {
      selections[approvalID]
    }

    func markCompleted(approvalID: UUID, itemID: UUID) {
      var current = completedIDs[approvalID] ?? []
      current.insert(itemID)
      completedIDs[approvalID] = current
    }

    func markFailed(approvalID: UUID, message: String) {
      failures[approvalID] = message
    }
  }
}
