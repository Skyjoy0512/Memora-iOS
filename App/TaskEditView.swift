import SwiftUI
import UIKit

/// Edits one task: its title, who owns it, when it is due, and which record it
/// came from. Tasks can also be removed here.
struct TaskEditView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.openURL) private var openURL
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var task: MemoraTask

  @State private var cancelsEditing = false
  @State private var editorCompleted = false
  @State private var title: String
  @State private var detail: String
  @State private var hasWorkDate: Bool
  @State private var workDate: Date
  @State private var progress: TaskProgress
  @State private var assignee: String
  @State private var assigneePersonID: UUID?
  @State private var hasDueDate: Bool
  @State private var dueDate: Date
  @State private var meetingID: UUID?
  @State private var remindsAtDue: Bool
  @State private var reminderTime: Date
  @State private var reminderDenied = false
  @State private var isDeleting = false
  @State private var ownedByMe = false
  @State private var parentID: UUID?
  @State private var documentIDs: [UUID]
  @State private var isAddingChild = false
  @State private var editingChild: MemoraTask?
  @State private var isPickingDocuments = false
  @State private var isPickingMeeting = false
  @State private var openedDocument: MemoraDocument?
  @State private var saveError = false
  @State private var hasLoadedOwnership = false
  @State private var isPrivacyPresented = false
  @State private var showsAssigneeEditor = false
  @State private var showsDuePicker = false
  @State private var showsReminderPicker = false
  @State private var showsWorkPicker = false

  init(task: MemoraTask) {
    self.task = task
    _title = State(initialValue: task.title)
    _detail = State(initialValue: task.detail)
    _hasWorkDate = State(initialValue: task.workDate != nil)
    _workDate = State(initialValue: task.workDate ?? .now)
    _progress = State(initialValue: task.progress)
    _assignee = State(initialValue: task.assignee ?? "")
    _assigneePersonID = State(initialValue: task.relationships.assigneePersonID)
    _hasDueDate = State(initialValue: task.dueDate != nil)
    _dueDate = State(initialValue: task.dueDate ?? Date.now.addingTimeInterval(86_400))
    _meetingID = State(initialValue: task.meetingID)
    _remindsAtDue = State(initialValue: task.remindsAtDue)
    _reminderTime = State(initialValue: task.reminderTime ?? TaskReminderScheduler.defaultTimeToday())
    _parentID = State(initialValue: task.relationships.parentID)
    _documentIDs = State(initialValue: task.relationships.documentIDs)
  }

  var body: some View {
    let currentTask = model.tasks.first { $0.id == task.id } ?? task
    let parents = TaskHierarchy.eligibleParents(for: task.id, in: model.tasks)
    let children = model.tasks.filter { $0.relationships.parentID == task.id }
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
          titleMemoCard
          statusAssigneeCard(currentTask: currentTask)
          dueCard(currentTask: currentTask)
          linksCard(parents: parents, children: children)
          deleteCard
        }
        .padding(.horizontal, MemoraSpacing.lg)
        .padding(.top, MemoraSpacing.sm)
        .padding(.bottom, MemoraSpacing.section)
      }
      .background(MemoraPalette.background)
      .scrollBounceBehavior(.basedOnSize)
      .navigationTitle("タスクを直す")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("やめる", icon: .xmark) { cancelsEditing = true }
        }
        ToolbarActionItem(usesSystemBackground: false, placement: .confirmationAction) {
          MinutesConfirmButton("保存") { save() }
            .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
      }
      .onChange(of: hasDueDate) { _, isOn in
        if !isOn {
          remindsAtDue = false
          showsDuePicker = false
          showsReminderPicker = false
        }
      }
      .onChange(of: hasWorkDate) { _, isOn in
        if !isOn { showsWorkPicker = false }
      }
      .onAppear {
        guard !hasLoadedOwnership else { return }
        ownedByMe = model.isOwnTask(task)
        hasLoadedOwnership = true
      }
      .sheet(isPresented: $isAddingChild) { AddTaskView(meetingID: meetingID, parentTaskID: task.id) }
      .sheet(isPresented: $isPrivacyPresented) { RecordPrivacySettingsView(target: .task(task.id)) }
      .sheet(item: $editingChild) { child in TaskEditView(task: child) }
      .sheet(isPresented: $isPickingDocuments) { TaskDocumentPicker(selection: $documentIDs) }
      .sheet(isPresented: $isPickingMeeting) { TaskMeetingPicker(selection: $meetingID) }
      .sheet(isPresented: $showsAssigneeEditor) {
        TaskAssigneeEditorView(people: model.people, name: $assignee, personID: $assigneePersonID, ownedByMe: $ownedByMe)
      }
      .sheet(item: $openedDocument) { document in
        NavigationStack { DocumentDetailView(documentID: document.id, showsCloseButton: true) }
      }
      .alert("保存できませんでした", isPresented: $saveError) {
        Button("閉じる", role: .cancel) {}
      } message: {
        Text("人物や親課題、保存先の状態を確認してください。入力内容は画面に残っています。")
      }
    }
    .memoraScreenEntrance()
    .memoraSheet(MemoraSheetConfiguration(detents: [.large]))
    .protectsEditorDraft(key: "editor.\(model.currentTeamID ?? "personal").task.\(task.id)",
      fields: [
        EditorDraftField("title", $title),
        EditorDraftField("detail", $detail),
        EditorDraftField("workEnabled", $hasWorkDate),
        EditorDraftField("work", optionalDate($workDate, enabled: hasWorkDate)),
        EditorDraftField("progress", $progress),
        EditorDraftField("assignee", $assignee),
        EditorDraftField("person", $assigneePersonID),
        EditorDraftField("owned", $ownedByMe),
        EditorDraftField("dueEnabled", $hasDueDate),
        EditorDraftField("due", optionalDate($dueDate, enabled: hasDueDate)),
        EditorDraftField("meeting", $meetingID),
        EditorDraftField("reminds", $remindsAtDue),
        EditorDraftField("reminder", optionalDate($reminderTime, enabled: hasDueDate && remindsAtDue)),
        EditorDraftField("parent", $parentID),
        EditorDraftField("documents", $documentIDs)
      ], ready: hasLoadedOwnership, cancels: $cancelsEditing, completed: editorCompleted)
  }

  // MARK: - Cards

  /// The task on the colour of its record's folder; sand when it has none.
  private var titleMemoCard: some View {
    let folder = meetingID.flatMap { model.meeting(id: $0)?.spaceID }.flatMap { model.space(id: $0) }
    return VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      TextField("タイトル", text: $title, prompt: Text("タイトル").foregroundStyle(.memoraQuiet), axis: .vertical)
        .memoraCalmTitle(26)
        .accessibilityLabel("タイトル")
      TextField("メモ・完了条件", text: $detail,
                prompt: Text("メモ・完了条件").foregroundStyle(.memoraQuiet), axis: .vertical)
        .font(MemoraTypography.body)
        .lineLimit(3...8)
        .accessibilityLabel("メモ・完了条件")
      if let folder {
        HStack(spacing: MemoraSpacing.sm) {
          MemoraFolderGlyph(symbol: FolderIcon.resolve(folder.symbol).rawValue, size: 20)
          Text(folder.name)
            .font(MemoraTypography.secondary)
        }
        .padding(.top, MemoraSpacing.sm)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("フォルダ \(folder.name)")
      }
    }
    .padding(MemoraSpacing.xl)
    .frame(maxWidth: .infinity, alignment: .leading)
    .memoraTone(model.tone(forFolder: folder?.id))
    .memoraEnter()
  }

  private func statusAssigneeCard(currentTask: MemoraTask) -> some View {
    VStack(spacing: 0) {
      HStack(spacing: MemoraSpacing.md) {
        Text("状態")
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
        Spacer(minLength: MemoraSpacing.sm)
        if currentTask.isCompleted {
          Text(currentTask.statusLabel)
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textSecondary)
        } else {
          Menu {
            ForEach(TaskProgress.allCases) { state in
              Button {
                guard state != progress else { return }
                InteractionFeedback.shared.send(.selection)
                progress = state
              } label: {
                if state == progress {
                  Label(state.label, icon: .checkmark)
                } else {
                  Text(state.label)
                }
              }
            }
          } label: {
            HStack(spacing: MemoraSpacing.xs) {
              Text(progress.label)
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textSecondary)
              Image(icon: .chevronUpChevronDown, size: 16)
                .foregroundStyle(MemoraPalette.textSecondary)
                .accessibilityHidden(true)
            }
            .frame(minHeight: MemoraSpacing.touchTarget)
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .accessibilityLabel("進み具合")
          .accessibilityValue(progress.label)
        }
      }
      .padding(.horizontal, MemoraSpacing.lg)
      .frame(minHeight: MinutesLayout.cardRowMinHeight)

      MemoraRowDivider(leadingInset: MemoraSpacing.lg, trailingInset: MemoraSpacing.lg)

      Button {
        InteractionFeedback.shared.send(.tap)
        showsAssigneeEditor = true
      } label: {
        HStack(spacing: MemoraSpacing.md) {
          Text("担当")
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
          Spacer(minLength: MemoraSpacing.sm)
          if let assigneeDisplay {
            PersonAvatar(name: assigneeDisplay.name, size: 28, photoData: assigneeDisplay.photoData)
            Text(assigneeDisplay.name)
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textSecondary)
              .lineLimit(1)
          } else {
            Text("指定しない")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textSecondary)
          }
          MemoraDisclosureArrow()
        }
        .padding(.horizontal, MemoraSpacing.lg)
        .frame(minHeight: MinutesLayout.cardRowMinHeight)
        .contentShape(Rectangle())
      }
      .buttonStyle(MemoraRowButtonStyle())
      .accessibilityLabel("担当、\(assigneeDisplay?.name ?? "指定しない")")
    }
    .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    .memoraEnter()
  }

  private var assigneeDisplay: (name: String, photoData: Data?)? {
    if ownedByMe { return ("自分", nil) }
    if let person = model.people.first(where: { $0.id == assigneePersonID }) {
      return (person.name, person.photoData)
    }
    let trimmed = assignee.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return nil }
    if let person = model.person(named: trimmed) {
      return (trimmed, person.photoData)
    }
    return (trimmed, nil)
  }

  private func dueCard(currentTask: MemoraTask) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      dueFields(currentTask: currentTask)
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text("自分の作業予定です。約束した期限は変更しません。")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
        Text(hasDueDate ? "期限を過ぎた未完了のタスクは期限切れとして表示します。通知は期限日の選んだ時刻に届きます。" : "期限なしのタスクとして扱います。")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
      }
      .padding(.horizontal, MemoraSpacing.xs)
      .memoraEnter()
    }
  }

  private func dueFields(currentTask: MemoraTask) -> some View {
    VStack(spacing: 0) {
      HStack(spacing: MemoraSpacing.md) {
        Text("期限")
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
        Spacer(minLength: MemoraSpacing.sm)
        if hasDueDate {
          Button {
            withAnimation(reduceMotion ? nil : MemoraMotion.control) { showsDuePicker.toggle() }
          } label: {
            Text(MemoraFormat.dueDate(dueDate))
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textSecondary)
              .frame(minHeight: MemoraSpacing.touchTarget)
              .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .accessibilityLabel("期限の日付")
          .accessibilityValue(MemoraFormat.dueDate(dueDate))
        }
        Toggle("期限を設定", isOn: $hasDueDate)
          .labelsHidden()
          .tint(MemoraPalette.switchOn)
      }
      .padding(.horizontal, MemoraSpacing.lg)
      .frame(minHeight: MinutesLayout.cardRowMinHeight)

      if hasDueDate, showsDuePicker {
        MemoraRowDivider(leadingInset: MemoraSpacing.lg, trailingInset: MemoraSpacing.lg)
        DatePicker("期限", selection: $dueDate, displayedComponents: .date)
          .datePickerStyle(.graphical)
          .tint(MemoraPalette.swipeAction)
          .padding(.horizontal, MemoraSpacing.lg)
          .padding(.bottom, MemoraSpacing.md)
      }

      if let phrase = currentTask.dueDatePhrase, !phrase.isEmpty {
        Text("期限の発言: \(phrase)")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.horizontal, MemoraSpacing.lg)
          .padding(.bottom, MemoraSpacing.sm)
      }
      if !hasDueDate, let suggested = currentTask.suggestedDueDate {
        Button("候補の期限を使う: \(MemoraFormat.dueDate(suggested))", icon: .calendar) {
          dueDate = suggested
          hasDueDate = true
        }
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textPrimary)
        .frame(minHeight: MemoraSpacing.touchTarget)
        .padding(.horizontal, MemoraSpacing.lg)
        .accessibilityIdentifier("task.applySuggestedDueDate")
        .frame(maxWidth: .infinity, alignment: .leading)
      }

      if hasDueDate {
        MemoraRowDivider(leadingInset: MemoraSpacing.lg, trailingInset: MemoraSpacing.lg)
        HStack(spacing: MemoraSpacing.md) {
          Text("期限に通知")
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
          Spacer(minLength: MemoraSpacing.sm)
          if remindsAtDue {
            Button {
              withAnimation(reduceMotion ? nil : MemoraMotion.control) { showsReminderPicker.toggle() }
            } label: {
              Text(MinutesDateFormat.time(reminderTime))
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textSecondary)
                .frame(minHeight: MemoraSpacing.touchTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("通知の時刻")
            .accessibilityValue(MinutesDateFormat.time(reminderTime))
          }
          Toggle("期限に通知", isOn: reminderBinding)
            .labelsHidden()
            .tint(MemoraPalette.switchOn)
        }
        .padding(.horizontal, MemoraSpacing.lg)
        .frame(minHeight: MinutesLayout.cardRowMinHeight)
      }

      if hasDueDate, remindsAtDue, showsReminderPicker {
        MemoraRowDivider(leadingInset: MemoraSpacing.lg, trailingInset: MemoraSpacing.lg)
        DatePicker("通知の時刻", selection: $reminderTime, displayedComponents: .hourAndMinute)
          .datePickerStyle(.wheel)
          .frame(maxWidth: .infinity)
          .padding(.horizontal, MemoraSpacing.lg)
      }

      if hasDueDate, remindsAtDue, isReminderTimePassed {
        Text("この時刻は過ぎているため通知されません。")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.horizontal, MemoraSpacing.lg)
          .padding(.bottom, MemoraSpacing.sm)
      }
      if hasDueDate, remindsAtDue, reminderDenied {
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          Text("通知が許可されていません。設定から通知を許可してください。")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
          Button("設定を開く") {
            if let url = URL(string: UIApplication.openSettingsURLString) {
              openURL(url)
            }
          }
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textPrimary)
          .frame(minHeight: MemoraSpacing.touchTarget)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, MemoraSpacing.lg)
        .padding(.bottom, MemoraSpacing.sm)
      }

      MemoraRowDivider(leadingInset: MemoraSpacing.lg, trailingInset: MemoraSpacing.lg)
      HStack(spacing: MemoraSpacing.md) {
        Text("取り組む日")
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
        Spacer(minLength: MemoraSpacing.sm)
        if hasWorkDate {
          Button {
            withAnimation(reduceMotion ? nil : MemoraMotion.control) { showsWorkPicker.toggle() }
          } label: {
            Text(MemoraFormat.dueDate(workDate))
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textSecondary)
              .frame(minHeight: MemoraSpacing.touchTarget)
              .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .accessibilityLabel("取り組む日")
          .accessibilityValue(MemoraFormat.dueDate(workDate))
        }
        Toggle("取り組む日を設定", isOn: $hasWorkDate)
          .labelsHidden()
          .tint(MemoraPalette.switchOn)
      }
      .padding(.horizontal, MemoraSpacing.lg)
      .frame(minHeight: MinutesLayout.cardRowMinHeight)

      if hasWorkDate, showsWorkPicker {
        MemoraRowDivider(leadingInset: MemoraSpacing.lg, trailingInset: MemoraSpacing.lg)
        DatePicker("取り組む日", selection: $workDate, displayedComponents: .date)
          .datePickerStyle(.graphical)
          .tint(MemoraPalette.swipeAction)
          .padding(.horizontal, MemoraSpacing.lg)
          .padding(.bottom, MemoraSpacing.md)
      }
    }
    .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    .memoraEnter()
  }

  private func linksCard(parents: [MemoraTask], children: [MemoraTask]) -> some View {
    VStack(spacing: 0) {
      linkRow(icon: .waveform, title: "元の会議", value: meetingID.map { model.meeting(id: $0)?.displayTitle ?? "削除された会議" } ?? "なし") {
        isPickingMeeting = true
      }
      MemoraRowDivider(leadingInset: MemoraSpacing.lg, trailingInset: MemoraSpacing.lg)
      linkRow(icon: .paperclip, title: "資料をつける", value: nil) {
        isPickingDocuments = true
      }
      ForEach(documentIDs, id: \.self) { identifier in
        let document = model.document(id: identifier)
        MemoraRowDivider(leadingInset: MemoraSpacing.lg, trailingInset: MemoraSpacing.lg)
        HStack(spacing: MemoraSpacing.md) {
          Button {
            openedDocument = document
          } label: {
            HStack(spacing: MemoraSpacing.md) {
              Group {
                if let kind = document?.fileKind {
                  MemoraFileIcon(kind: kind, size: 20)
                } else {
                  Image(icon: .docText, size: MinutesLayout.cardIcon)
                    .foregroundStyle(MemoraPalette.textPrimary)
                }
              }
                .frame(width: 28, alignment: .leading)
                .accessibilityHidden(true)
              Text(document?.displayTitle ?? "削除された成果物")
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textPrimary)
                .lineLimit(1)
              Spacer(minLength: MemoraSpacing.sm)
            }
            .frame(minHeight: MinutesLayout.cardRowMinHeight)
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .disabled(document == nil)
          Button {
            documentIDs.removeAll { $0 == identifier }
          } label: {
            Image(icon: .xmark, size: MemoraIconMetrics.accessory)
              .foregroundStyle(MemoraPalette.textSecondary)
              .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
              .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .accessibilityLabel("添付を外す")
        }
        .padding(.horizontal, MemoraSpacing.lg)
      }
      MemoraRowDivider(leadingInset: MemoraSpacing.lg, trailingInset: MemoraSpacing.lg)
      linkRow(icon: .arrowTurnDownRight, title: "子のタスクを追加", value: nil) {
        isAddingChild = true
      }
      MemoraRowDivider(leadingInset: MemoraSpacing.lg, trailingInset: MemoraSpacing.lg)
      linkRow(
        icon: .lockShield,
        title: "AIに送ってよいか",
        value: MinutesPrivacyLabel.title(
          model.privacy(for: .task(task.id))?.classification ?? .unknown
        )
      ) {
        isPrivacyPresented = true
      }
      MemoraRowDivider(leadingInset: MemoraSpacing.lg, trailingInset: MemoraSpacing.lg)
      parentRow(parents: parents)
      ForEach(children) { child in
        MemoraRowDivider(leadingInset: MemoraSpacing.lg, trailingInset: MemoraSpacing.lg)
        Button {
          editingChild = child
        } label: {
          HStack(spacing: MemoraSpacing.md) {
            Image(icon: .arrowTurnDownRight, size: MinutesLayout.cardIcon)
              .foregroundStyle(MemoraPalette.textPrimary)
              .frame(width: 28, alignment: .leading)
              .accessibilityHidden(true)
            Text(child.title)
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
              .lineLimit(2)
              .multilineTextAlignment(.leading)
            Spacer(minLength: MemoraSpacing.sm)
            MemoraDisclosureArrow()
          }
          .padding(.horizontal, MemoraSpacing.lg)
          .frame(minHeight: MinutesLayout.cardRowMinHeight)
          .contentShape(Rectangle())
        }
        .buttonStyle(MemoraRowButtonStyle())
      }
    }
    .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    .memoraEnter()
  }

  private func linkRow(
    icon: MemoraIcon,
    title: String,
    value: String?,
    action: @escaping () -> Void
  ) -> some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      action()
    } label: {
      HStack(spacing: MemoraSpacing.md) {
        Image(icon: icon, size: MinutesLayout.cardIcon)
          .foregroundStyle(MemoraPalette.textPrimary)
          .frame(width: 28, alignment: .leading)
          .accessibilityHidden(true)
        Text(title)
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
        Spacer(minLength: MemoraSpacing.sm)
        if let value {
          Text(value)
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textSecondary)
            .lineLimit(1)
        }
        MemoraDisclosureArrow()
      }
      .padding(.horizontal, MemoraSpacing.lg)
      .frame(minHeight: MinutesLayout.cardRowMinHeight)
      .contentShape(Rectangle())
    }
    .buttonStyle(MemoraRowButtonStyle())
    .accessibilityLabel(value.map { "\(title)、\($0)" } ?? title)
  }

  private func parentRow(parents: [MemoraTask]) -> some View {
    HStack(spacing: MemoraSpacing.md) {
      Text("親のタスク")
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textPrimary)
      Spacer(minLength: MemoraSpacing.sm)
      Menu {
        Button("なし") {
          InteractionFeedback.shared.send(.selection)
          parentID = nil
        }
        ForEach(parents) { parent in
          Button(parent.title) {
            InteractionFeedback.shared.send(.selection)
            parentID = parent.id
          }
        }
      } label: {
        HStack(spacing: MemoraSpacing.xs) {
          Text(parentID.flatMap { id in parents.first { $0.id == id }?.title } ?? "なし")
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textSecondary)
            .lineLimit(1)
          Image(icon: .chevronUpChevronDown, size: 16)
            .foregroundStyle(MemoraPalette.textSecondary)
            .accessibilityHidden(true)
        }
        .frame(minHeight: MemoraSpacing.touchTarget)
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel("親課題")
    }
    .padding(.horizontal, MemoraSpacing.lg)
    .frame(minHeight: MinutesLayout.cardRowMinHeight)
  }

  private var deleteCard: some View {
    Button {
      if model.deleteTask(task.id) { editorCompleted = true; dismiss() }
    } label: {
      Text("タスクを削除")
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.danger)
        .frame(maxWidth: .infinity, minHeight: MinutesLayout.cardRowMinHeight, alignment: .leading)
        .padding(.horizontal, MemoraSpacing.lg)
        .contentShape(Rectangle())
    }
    .buttonStyle(MemoraRowButtonStyle())
    .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
  }

  private var isReminderTimePassed: Bool {
    guard hasDueDate, remindsAtDue,
          let components = TaskReminderScheduler.fireComponents(dueDate: dueDate, reminderTime: reminderTime),
          let fireDate = Calendar.current.date(from: components) else { return false }
    return fireDate <= .now
  }

  private var reminderBinding: Binding<Bool> {
    Binding {
      remindsAtDue
    } set: { enabled in
      guard enabled else {
        remindsAtDue = false
        return
      }
      Task {
        if await TaskReminderScheduler.requestAuthorization() {
          remindsAtDue = true
          reminderDenied = false
        } else {
          remindsAtDue = false
          reminderDenied = true
        }
      }
    }
  }

  private func save() {
    let saved = model.updateTask(
      task.id,
      title: title,
      assignee: assignee,
      dueDate: hasDueDate ? dueDate : nil,
      meetingID: meetingID,
      detail: detail,
      workDate: hasWorkDate ? Calendar.current.startOfDay(for: workDate) : nil,
      progress: progress,
      remindsAtDue: hasDueDate && remindsAtDue,
      reminderTime: hasDueDate && remindsAtDue ? reminderTime : nil,
      // Editing something else does not answer whose task it is.
      ownedByMe: task.ownerNeedsConfirmation == true && !ownedByMe && assignee == (task.assignee ?? "") && assigneePersonID == nil ? nil : ownedByMe,
      relationships: TaskRelationships(parentID: parentID, documentIDs: documentIDs, assigneePersonID: ownedByMe ? nil : assigneePersonID)
    )
    if saved {
      editorCompleted = true
      dismiss()
    } else {
      saveError = true
    }
  }
}
