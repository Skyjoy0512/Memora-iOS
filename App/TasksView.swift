import SwiftUI

struct TasksView: View {
  @Environment(MemoraModel.self) private var model
  @State private var showsCompleted = false
  @State private var editingTask: MemoraTask?
  @State private var todayOnly = false
  @State private var waitingOnly = false
  @State private var showsTeamBoard = false
  @State private var query = ""
  @State private var isSearching = false
  @State private var isConfirming = false
  @State private var showsResting = false

  var body: some View {
    @Bindable var model = model
    let visibleTasks = self.visibleTasks
    let taskDepths = TaskHierarchy.depths(in: visibleTasks)
    let isFiltered = todayOnly || waitingOnly

    return Group {
      if showsTeamBoard && model.hasTeamPlan {
        TeamTaskBoardView()
      } else {
        VStack(spacing: 0) {
          ViewThatFits(in: .horizontal) {
            HStack(spacing: MemoraSpacing.sm) {
              completionPicker
              Spacer(minLength: MemoraSpacing.sm)
              taskDisplayControls
            }
            VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
              completionPicker
              HStack(spacing: MemoraSpacing.sm) {
                Spacer(minLength: 0)
                taskDisplayControls
              }
            }
          }
          .padding(.horizontal, MemoraSpacing.screen)
          .padding(.top, MemoraSpacing.sm)
          .padding(.bottom, MemoraSpacing.md)

          if isFiltered && !visibleTasks.isEmpty {
            HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.md) {
              Text(activeFilterText)
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
              Spacer(minLength: 0)
              Button("解除") { todayOnly = false; waitingOnly = false }
                .font(MemoraTypography.secondary)
                .frame(minWidth: MemoraSpacing.touchTarget, minHeight: MemoraSpacing.touchTarget)
                .accessibilityLabel("絞り込みを解除")
            }
            .padding(.horizontal, MemoraSpacing.screen)
            .accessibilityIdentifier("tasks.activeFilters")
          }

          if model.isRecording {
            ActiveRecordingStrip()
              .padding(.horizontal, MemoraSpacing.lg)
              .padding(.bottom, MemoraSpacing.md)
          }

          if visibleTasks.isEmpty {
            let isQuerying = !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            let onlyResting = !isFiltered && !isQuerying && !showsCompleted && !model.restingTasks.isEmpty
            let allDone = !isFiltered && !isQuerying && !showsCompleted && model.restingTasks.isEmpty
              && model.ownTasks.contains { $0.isCompleted }
            ScrollView {
              MemoraEmptyState(illustration: isFiltered || isQuerying ? .search : (allDone ? .done : .tasks),
                title: LocalizedStringKey(isQuerying ? "見つかりません" : (isFiltered ? "条件に合うタスクはありません" : (showsCompleted ? "完了したタスクはありません" : (allDone ? "今日は、ここまで" : (onlyResting ? "今やるタスクはありません" : "タスクはまだありません"))))),
                message: LocalizedStringKey(isQuerying ? "別の語句で検索してください。" : (isFiltered ? "条件を解除すると、ほかのタスクを確認できます。" : (showsCompleted ? "完了にした自分のタスクがここに残ります。" : (allDone ? "終えたタスクは「完了」から戻せます。" : (onlyResting ? "2週間さわっていないものが、下にあります。" : "追加したタスクや、記録から見つかった\n自分の宿題がここに並びます。"))))),
                actionTitle: isQuerying ? "検索語を消す" : (isFiltered ? "絞り込みを解除" : (allDone ? "完了したタスクを見る" : (showsCompleted ? nil : "タスクを追加"))),
                actionIcon: isQuerying || isFiltered ? .xmark : .plus) {
                if isQuerying {
                  query = ""
                } else if isFiltered {
                  todayOnly = false
                  waitingOnly = false
                } else if allDone {
                  showsCompleted = true
                } else {
                  model.isAddTaskPresented = true
                }
              }
              .padding(.top, MemoraSpacing.section)
              if showsAsideRows {
                VStack(spacing: 0) { asideRows }
                  .padding(.horizontal, MemoraSpacing.screen)
                  .padding(.top, MemoraSpacing.section)
              }
              Color.clear.frame(height: model.bottomContentClearance)
            }
            .memoraEnter()
            .tracksRootTabScroll()
            .frame(maxHeight: .infinity)
          } else {
            MemoraList {
              if showsCompleted {
                ForEach(TaskHierarchy.ordered(completedFirst(visibleTasks))) { task in
                  taskRow(task, depth: taskDepths[task.id] ?? 0)
                    .listRowBackground(Color.clear)
                }
              } else {
                ForEach(dueSections(of: visibleTasks)) { section in
                  if section.bucket == .today {
                    todaySection(section, depths: taskDepths)
                  } else {
                    Section {
                      ForEach(section.tasks) { task in
                        taskRow(task, depth: taskDepths[task.id] ?? 0)
                          .memoraEnter()
                          .listRowBackground(Color.clear)
                      }
                    } header: {
                      HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.md) {
                        Text(section.title)
                          .font(MemoraTypography.sectionHeading)
                          .foregroundStyle(MemoraPalette.textPrimary)
                          .textCase(nil)
                        Spacer(minLength: 0)
                        Text("\(section.tasks.count)件")
                          .font(MemoraTypography.metadata)
                          .foregroundStyle(MemoraPalette.textSecondary)
                          .textCase(nil)
                      }
                      .memoraEnter()
                      .modifier(PinnedTaskHeader())
                    }
                  }
                }
                if showsAsideRows {
                  Section { asideRows }
                }
              }
            }
            .contentMargins(.bottom, model.bottomContentClearance, for: .scrollContent)
            .tracksRootTabScroll()
            .refreshable { await model.refresh() }
          }
        }
      }
    }
      .background(MemoraPalette.background)
      .navigationTitle("タスク")
      .toolbarBackground(MemoraPalette.background, for: .navigationBar)
      .memoraCenteredInlineTitle()
      .memoraBackButton()
      .toolbarSearch(text: $query, isPresented: $isSearching, prompt: "タスクを検索")
      .memoraScreenEntrance()
      .accessibilityAddTraits(.isHeader)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false) {
          ToolbarIconButton("タスクを検索", icon: .magnifyingglass) { isSearching = true }
        }
        ToolbarActionItem(usesSystemBackground: false) {
          ToolbarIconButton("タスクを追加", icon: .plus) {
            model.isAddTaskPresented = true
          }
          .labelStyle(.iconOnly)
          .disabled(showsTeamBoard)
        }
      }
      .sheet(isPresented: $model.isAddTaskPresented) {
        AddTaskView()
      }
      .sheet(item: $editingTask) { task in
        TaskEditView(task: task)
      }
      .sheet(isPresented: $isConfirming) { TaskOwnerReviewView() }
      .sheet(isPresented: $showsResting) { RestingTasksView() }
      .onAppear { openPendingTaskIfNeeded() }
      .onChange(of: model.pendingTaskEditID) { _, _ in openPendingTaskIfNeeded() }
      .onChange(of: model.systemTaskFilterToday, initial: true) { _, request in
        guard let request else { return }
        todayOnly = request
        waitingOnly = false
        showsCompleted = false
        showsTeamBoard = false
        model.systemTaskFilterToday = nil
      }
  }

  private var completionPicker: some View {
    MemoraSectionPicker(items: [false, true], selection: $showsCompleted) { completed in
      completed ? "完了" : "未完了"
    }
    .fixedSize(horizontal: true, vertical: false)
  }

  private var taskDisplayControls: some View {
    HStack(spacing: MemoraSpacing.xs) {
      if model.hasTeamPlan {
        Picker(selection: $showsTeamBoard) {
          Text("自分のタスク").tag(false)
          Text("チームボード").tag(true)
        } label: {
          Label("表示", icon: .person2)
        }
        .pickerStyle(.menu)
        .labelStyle(.iconOnly)
        .tint(MemoraPalette.textPrimary)
        .frame(minWidth: MemoraSpacing.touchTarget, minHeight: MemoraSpacing.touchTarget)
        .accessibilityLabel("表示")
        .accessibilityValue(showsTeamBoard ? "チームボード" : "自分のタスク")
      }
      Menu {
        Toggle("今日取り組む", isOn: $todayOnly)
          .toggleStyle(.button)
        Toggle("相手待ち", isOn: $waitingOnly)
          .toggleStyle(.button)
      } label: {
        ToolbarIconGlyph(icon: .line3HorizontalDecrease)
          .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
          .contentShape(Circle())
      }
      .accessibilityLabel("タスクを絞り込み")
      .accessibilityValue(todayOnly || waitingOnly ? activeFilterText : "絞り込みなし")
      .disabled(showsTeamBoard)
    }
  }

  /// Today sits on one sand card. Each row stays a real list row, so swiping to
  /// finish or delete keeps working; the rows share the card's rounded ends.
  private func todaySection(_ section: TaskDueSection, depths: [UUID: Int]) -> some View {
    Section {
      HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.md) {
        Text(section.title)
          .memoraCalmTitle(30)
          .accessibilityAddTraits(.isHeader)
        Spacer(minLength: 0)
        Text("\(section.tasks.count)件")
          .font(MemoraTypography.metadata)
          .foregroundStyle(.memoraQuiet)
      }
      .memoraToneContents(.suna)
      .listRowInsets(Self.todayInsets)
      .listRowSeparator(.hidden)
      .listRowBackground(TodayCardBackground(isFirst: true, isLast: section.tasks.isEmpty))

      ForEach(section.tasks) { task in
        taskRow(task, depth: depths[task.id] ?? 0)
          .memoraToneContents(.suna)
          .listRowInsets(Self.todayInsets)
          .listRowSeparator(.hidden)
          .listRowBackground(TodayCardBackground(isFirst: false, isLast: task.id == section.tasks.last?.id))
      }
    }
  }

  private static let todayInsets = EdgeInsets(
    top: MemoraSpacing.sm, leading: MemoraSpacing.screen + MemoraSpacing.lg,
    bottom: MemoraSpacing.sm, trailing: MemoraSpacing.screen + MemoraSpacing.lg)

  private func taskRow(_ task: MemoraTask, depth: Int) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      HStack(alignment: .top, spacing: 8) {
        TaskRow(task: task, showsSource: true) {
          editingTask = task
        }

        if let meetingID = task.meetingID, model.meetingTitles[meetingID] != nil {
          Button {
            InteractionFeedback.shared.send(.tap)
            model.push(.meeting(meetingID))
          } label: {
            MemoraDisclosureArrow()
              .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
              .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .accessibilityLabel("「\(model.meetingTitles[meetingID] ?? "記録")」を開く")
        }
      }
    }
    .padding(.leading, CGFloat(min(depth, 4)) * 12)
    .swipeActions(edge: .leading) {
      Button {
        model.toggleTask(task.id)
        let updated = model.tasks.first { $0.id == task.id }
        InteractionFeedback.shared.send(updated?.isCompleted == !task.isCompleted ? .selection : .error)
      } label: {
        Label(
          task.isCompleted ? "未完了に戻す" : "完了",
          icon: task.isCompleted ? .arrowUturnBackward : .checkmark
        )
      }
      .tint(MemoraPalette.swipeAction)
    }
    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
      Button(role: .destructive) {
        InteractionFeedback.shared.send(.tap)
        model.deleteTask(task.id)
      } label: {
        Label("削除", icon: .trash)
      }
    }
    .contextMenu {
      Button("編集", icon: .pencil) { editingTask = task }
      Button("今日取り組む", icon: .sunMax) { model.setTaskWorkDate(task.id, to: .now) }
      if task.workDate != nil {
        Button("取り組む日を解除", icon: .xmark) { model.setTaskWorkDate(task.id, to: nil) }
      }
      Button("期限を今日に", icon: .sunMax) { model.setTaskDueDate(task.id, to: .now) }
      Button("期限を明日に", icon: .sunrise) {
        model.setTaskDueDate(task.id, to: Calendar.current.date(byAdding: .day, value: 1, to: .now))
      }
      if let suggested = task.suggestedDueDate, task.dueDate == nil {
        Button("候補の期限を設定（\(MemoraFormat.dueDate(suggested))）", icon: .calendar) {
          model.setTaskDueDate(task.id, to: suggested)
        }
      }
      Button("期限を来週に", icon: .calendar) {
        model.setTaskDueDate(task.id, to: Calendar.current.date(byAdding: .day, value: 7, to: .now))
      }
      if let meetingID = task.meetingID, model.meetingTitles[meetingID] != nil {
        Button("元のノートを開く", icon: .docText) { model.push(.meeting(meetingID)) }
      }
      Button("削除", icon: .trash, role: .destructive) { model.deleteTask(task.id) }
    }
  }

  /// What is kept apart from the list, at its end: nothing disappears without
  /// a way back.
  private var showsAsideRows: Bool {
    !showsCompleted && !todayOnly && !waitingOnly && query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      && !(model.tasksToConfirm().isEmpty && model.restingTasks.isEmpty)
  }

  @ViewBuilder
  private var asideRows: some View {
    let waiting = model.tasksToConfirm().count
    let resting = model.restingTasks.count
    if waiting > 0 {
      asideRow("自分のものか確かめる", detail: "一覧には、まだ入れていない", count: waiting) { isConfirming = true }
        .accessibilityIdentifier("tasks.confirm")
    }
    if resting > 0 {
      asideRow("しばらく動いていない", detail: "2週間さわっていないもの", count: resting) { showsResting = true }
        .accessibilityIdentifier("tasks.resting")
    }
  }

  private func asideRow(_ title: String, detail: String, count: Int, action: @escaping () -> Void) -> some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      action()
    } label: {
      HStack(spacing: MemoraSpacing.md) {
        VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
          Text(title)
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
          Text(detail)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
        .fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: MemoraSpacing.sm)
        Text("\(count)件")
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textPrimary)
        MemoraDisclosureArrow()
      }
      .frame(minHeight: MemoraSpacing.rowDetailedHeight)
      .contentShape(Rectangle())
    }
    .buttonStyle(MemoraRowButtonStyle())
    .listRowBackground(Color.clear)
  }

  private func openPendingTaskIfNeeded() {
    guard let id = model.pendingTaskEditID, let task = model.tasks.first(where: { $0.id == id }) else { return }
    model.pendingTaskEditID = nil
    showsCompleted = task.isCompleted
    showsTeamBoard = false
    editingTask = task
  }

  private var visibleTasks: [MemoraTask] {
    let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
    // Searching and filtering look everywhere; the plain list leaves out what
    // has not moved for two weeks.
    let hidesResting = !showsCompleted && trimmed.isEmpty && !todayOnly && !waitingOnly
    return model.ownTasks.filter {
      $0.isCompleted == showsCompleted && !(hidesResting && model.isResting($0))
        && (trimmed.isEmpty || $0.title.localizedCaseInsensitiveContains(trimmed))
        && (!todayOnly || $0.workDate.map { Calendar.current.isDateInToday($0) } == true)
        && (!waitingOnly || $0.progress == .waiting)
    }
  }

  private var activeFilterText: String {
    [todayOnly ? "今日取り組む" : nil, waitingOnly ? "相手待ち" : nil]
      .compactMap { $0 }.joined(separator: "・")
  }

  private func completedFirst(_ tasks: [MemoraTask]) -> [MemoraTask] {
    tasks.sorted { lhs, rhs in
      switch (lhs.completedAt, rhs.completedAt) {
      case let (l?, r?): l > r
      case (nil, _?): false
      case (_?, nil): true
      case (nil, nil): false
      }
    }
  }

  /// Incomplete tasks grouped by when they are due, in the order the sections
  /// should read. An empty section is left out.
  private func dueSections(of tasks: [MemoraTask]) -> [TaskDueSection] {
    let calendar = Calendar.current
    let today = calendar.startOfDay(for: .now)
    let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) ?? today
    let weekEnd = calendar.date(byAdding: .day, value: 7, to: today) ?? today

    let ordered = tasks.sorted {
      ($0.dueDate ?? .distantFuture) < ($1.dueDate ?? .distantFuture)
    }
    let grouped = Dictionary(grouping: ordered) { task -> TaskDueBucket in
      TaskDueBucket(task.dueDate, today: today, tomorrow: tomorrow, weekEnd: weekEnd, calendar: calendar)
    }
    let overdueTasks = grouped[.overdue] ?? []
    let todayTasks = grouped[.today] ?? []
    let aheadTasks = (grouped[.tomorrow] ?? []) + (grouped[.week] ?? [])
      + (grouped[.later] ?? []) + (grouped[.undated] ?? [])
    var result: [TaskDueSection] = []
    if !overdueTasks.isEmpty {
      result.append(TaskDueSection(bucket: .overdue, tasks: TaskHierarchy.ordered(overdueTasks)))
    }
    if !todayTasks.isEmpty {
      result.append(TaskDueSection(bucket: .today, tasks: TaskHierarchy.ordered(todayTasks)))
    }
    if !aheadTasks.isEmpty {
      result.append(TaskDueSection(bucket: .later, tasks: TaskHierarchy.ordered(aheadTasks)))
    }
    return result
  }

}

private struct TodayCardBackground: View {
  var isFirst: Bool
  var isLast: Bool

  var body: some View {
    let radius = MemoraRadius.card
    MemoraToneFill(tone: .suna)
      .clipShape(UnevenRoundedRectangle(
        topLeadingRadius: isFirst ? radius : 0, bottomLeadingRadius: isLast ? radius : 0,
        bottomTrailingRadius: isLast ? radius : 0, topTrailingRadius: isFirst ? radius : 0, style: .continuous))
      .padding(.horizontal, MemoraSpacing.screen)
  }
}

/// A due-date heading and the tasks under it, for the tasks list.
private struct TaskDueSection: Identifiable {
  var bucket: TaskDueBucket
  var tasks: [MemoraTask]

  var id: TaskDueBucket { bucket }
  var title: String { bucket.title }
}

/// When a task is due, relative to today. Declared in the order the sections
/// read.
private enum TaskDueBucket: CaseIterable {
  case overdue, today, tomorrow, week, later, undated

  init(_ due: Date?, today: Date, tomorrow: Date, weekEnd: Date, calendar: Calendar) {
    guard let due else {
      self = .undated
      return
    }
    let day = calendar.startOfDay(for: due)
    if day < today {
      self = .overdue
    } else if day == today {
      self = .today
    } else if day == tomorrow {
      self = .tomorrow
    } else if day < weekEnd {
      self = .week
    } else {
      self = .later
    }
  }

  var title: String {
    switch self {
    case .overdue: "期限切れ"
    case .today: "今日"
    case .tomorrow: "明日"
    case .week: "7日以内"
    case .later: "これから"
    case .undated: "期限なし"
    }
  }
}

/// A header that stays under the bar while its rows pass. The system draws a
/// see-through material there, and the blurred row text read as part of the
/// title, so the header carries the page colour and a short fade below it.
private struct PinnedTaskHeader: ViewModifier {
  func body(content: Content) -> some View {
    content
      .padding(.horizontal, MemoraSpacing.screen)
      .padding(.vertical, MemoraSpacing.md)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(MemoraPalette.background)
      .overlay(alignment: .bottom) {
        LinearGradient(colors: [MemoraPalette.background, MemoraPalette.background.opacity(0)],
                       startPoint: .top, endPoint: .bottom)
          .frame(height: MemoraSpacing.sm)
          .offset(y: MemoraSpacing.sm)
          .allowsHitTesting(false)
      }
      .listRowInsets(EdgeInsets())
  }
}
