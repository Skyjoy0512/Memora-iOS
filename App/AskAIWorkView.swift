import SwiftUI

/// The work side of Ask AI: research already under way, things waiting for a
/// decision, scheduled agents and processing jobs, all gathered in one place.
/// Every row opens the real screen or sheet that owns it.
struct AskAIWorkView: View {
  enum Destination: String, Identifiable {
    case residents, jobs, mailDrafts, webResearch
    var id: String { rawValue }
  }

  @Environment(MemoraModel.self) private var model
  var onOpenReport: (ResearchPlan.ReportOpen) -> Void
  @State private var approvalToShow: AgentApproval?
  @State private var taskApprovalToShow: AgentApproval?
  @State private var questionRequest: AgentQuestionRequest?
  @State private var editingMailDraft: MailDraft?
  @State private var showsJobs = false

  private var activeReports: [WebResearchReport] {
    model.webResearchReports
      .filter {
        $0.workspaceID == model.currentTeamID && $0.mode == .deepResearch && $0.isChatSearch != true
          && ($0.status == .searching || $0.status == .writing || model.webResearchBusyIDs.contains($0.id))
      }
      .sorted { $0.createdAt > $1.createdAt }
  }

  private var scheduledAgents: [ResidentAgent] {
    model.residentAgents
      .filter { $0.trigger != .afterMeeting }
      .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
  }

  private var drafts: [MailDraft] {
    model.mailDrafts
      .filter { $0.workspaceID == model.currentTeamID && $0.status == .draft }
      .sorted { $0.updatedAt > $1.updatedAt }
  }

  private var checkCount: Int {
    (model.pendingAgentApproval == nil ? 0 : 1)
      + (model.pendingAgentQuestions == nil ? 0 : 1)
      + drafts.count
  }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: MemoraSpacing.xxl) {
        if activeReports.isEmpty && checkCount == 0 && scheduledAgents.isEmpty && model.jobStatusRows.isEmpty {
          MemoraEmptyState(illustration: .chat, title: "任せたワークはまだありません",
            message: "チャットで頼むか、下に任せたいことを書いてください。")
            .padding(.top, MemoraSpacing.section)
        }
        if !activeReports.isEmpty {
          VStack(spacing: MemoraSpacing.md) {
            ForEach(activeReports) { report in
              activeCard(report)
            }
          }
        }
        checksSection
        scheduledSection
        jobsSection
      }
      .padding(.horizontal, MemoraSpacing.screen)
      .padding(.top, MemoraSpacing.lg)
      .padding(.bottom, MemoraSpacing.xxl)
      .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
      .frame(maxWidth: .infinity)
    }
    .contentMargins(.bottom, model.bottomContentClearance, for: .scrollContent)
    .tracksRootTabScroll()
    .sheet(item: $approvalToShow) { approval in
      AgentApprovalSheet(approval: approval)
    }
    .sheet(item: $taskApprovalToShow) { approval in
      AgentTaskDraftEditor(approvalID: approval.id)
    }
    .sheet(item: $questionRequest) { request in
      ScrollView {
        AgentQuestionCard(request: request)
          .padding(MemoraSpacing.screen)
      }
      .background(MemoraPalette.background)
      .presentationDetents([.medium, .large])
      .presentationDragIndicator(.visible)
      .presentationBackground(MemoraPalette.background)
    }
    .sheet(item: $editingMailDraft) { draft in
      MailDraftSheet(draft: draft) { editingMailDraft = nil }
    }
    .sheet(isPresented: $showsJobs) {
      NavigationStack {
        JobsStatusView()
          .toolbar {
            ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
              ToolbarIconButton("閉じる", icon: .xmark) { showsJobs = false }
            }
          }
      }
    }
    .onChange(of: model.pendingAgentQuestions?.id) { _, id in
      if id == nil { questionRequest = nil }
    }
    .memoraScreenEntrance()
  }

  private func activeCard(_ report: WebResearchReport) -> some View {
    let steps = ResearchPlan.progress(for: report, isBusy: model.webResearchBusyIDs.contains(report.id))
    let completed = steps.filter { $0.state == .done }.count
    let segments = steps.map { step -> MemoraDayLine.Segment in
      let kind: MemoraDayLine.Segment.Kind = step.state == .pending ? .quiet : .talk
      return MemoraDayLine.Segment(kind: kind, length: 27, loop: kind == .talk ? 5 : 0)
    }
    return Button {
      InteractionFeedback.shared.send(.tap)
      onOpenReport(ResearchPlan.ReportOpen(reportID: report.id, opensProgress: true))
    } label: {
      VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
        Text(report.query)
          .font(MemoraTypography.rowTitle)
          .foregroundStyle(MemoraPalette.textPrimary)
          .lineLimit(2)
          .multilineTextAlignment(.leading)
        Text("\(report.sources.count)件を読みました · \(remainingLabel(report))")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
        HStack(spacing: MemoraSpacing.md) {
          MemoraDayLine(segments: segments.isEmpty ? [.init(kind: .quiet, length: 108)] : segments,
            axis: .horizontal, lineWidth: 2.6)
            .frame(width: 110, height: 32, alignment: .leading)
          Spacer(minLength: MemoraSpacing.sm)
          Text("\(completed) / \(steps.count)")
            .font(MemoraTypography.metadata.monospacedDigit())
            .foregroundStyle(MemoraPalette.textSecondary)
        }
      }
      .padding(.horizontal, MemoraSpacing.lg)
      .padding(.vertical, MemoraSpacing.md)
      .frame(maxWidth: .infinity, minHeight: 120, alignment: .leading)
      .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
      .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    }
    .buttonStyle(MemoraRowButtonStyle())
    .clipShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    .accessibilityLabel("\(report.query)、\(completed) / \(steps.count)、\(remainingLabel(report))")
    .accessibilityHint("調査の進み具合を開きます")
  }

  private func remainingLabel(_ report: WebResearchReport) -> String {
    if report.status == .writing { return "まとめています" }
    let elapsed = Date.now.timeIntervalSince(report.createdAt)
    let left = max(0, ResearchPlan.maximumSeconds - elapsed)
    let minutes = max(1, Int(ceil(left / 60)))
    return "あと\(minutes)分くらい"
  }

  @ViewBuilder
  private var checksSection: some View {
    if checkCount > 0 {
      VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
        HStack(alignment: .firstTextBaseline) {
          sectionTitle("確認してほしいこと")
          Spacer(minLength: MemoraSpacing.sm)
          Text("\(checkCount)件")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
        .padding(.horizontal, MemoraSpacing.xs)
        AIAnswerSourceViews.SourceCard {
          if let approval = model.pendingAgentApproval {
            checkRow(title: approval.title,
              subtitle: approval.lines.isEmpty ? approval.confirmTitle : approval.lines.prefix(2).joined(separator: " · "),
              icon: approval.icon) {
              if approval.taskDrafts != nil { taskApprovalToShow = approval } else { approvalToShow = approval }
            }
            if checkCount > 1 || model.pendingAgentQuestions != nil || !drafts.isEmpty { MemoraRowDivider() }
          }
          if let questions = model.pendingAgentQuestions {
            checkRow(title: "確認したいこと",
              subtitle: questions.questions.first?.text ?? "",
              icon: .questionmarkBubble) {
              questionRequest = questions
            }
            if !drafts.isEmpty { MemoraRowDivider() }
          }
          ForEach(Array(drafts.enumerated()), id: \.element.id) { index, draft in
            checkRow(title: draft.subject.isEmpty ? "メールの下書き" : draft.subject,
              subtitle: "下書きができました。送ってよいですか",
              icon: .envelope) {
              editingMailDraft = draft
            }
            if index < drafts.count - 1 { MemoraRowDivider() }
          }
        }
      }
    }
  }

  private func checkRow(title: String, subtitle: String, icon: MemoraIcon, action: @escaping () -> Void) -> some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      action()
    } label: {
      HStack(spacing: MemoraSpacing.md) {
        Image(icon: icon, size: 22)
          .foregroundStyle(MemoraPalette.textPrimary)
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          Text(title)
            .font(MemoraTypography.rowTitle)
            .foregroundStyle(MemoraPalette.textPrimary)
            .lineLimit(2)
            .multilineTextAlignment(.leading)
          if !subtitle.isEmpty {
            Text(subtitle)
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
              .lineLimit(2)
              .multilineTextAlignment(.leading)
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        MemoraDisclosureArrow()
      }
      .padding(.horizontal, MemoraSpacing.lg)
      .padding(.vertical, MemoraSpacing.md)
      .frame(maxWidth: .infinity, minHeight: 68, alignment: .leading)
      .contentShape(Rectangle())
    }
    .buttonStyle(MemoraRowButtonStyle())
    .accessibilityLabel(title)
    .accessibilityValue(subtitle)
  }

  @ViewBuilder
  private var scheduledSection: some View {
    if !scheduledAgents.isEmpty {
      VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
        sectionTitle("決まった時間に動くもの")
          .padding(.horizontal, MemoraSpacing.xs)
        AIAnswerSourceViews.SourceCard {
          ForEach(Array(scheduledAgents.enumerated()), id: \.element.id) { index, agent in
            scheduledRow(agent)
            if index < scheduledAgents.count - 1 { MemoraRowDivider() }
          }
        }
      }
    }
  }

  private func scheduledRow(_ agent: ResidentAgent) -> some View {
    HStack(spacing: MemoraSpacing.md) {
      Image(icon: .clock, size: 22)
        .foregroundStyle(MemoraPalette.textPrimary)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text(agent.name.isEmpty ? "名前なし" : agent.name)
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
        Text(scheduleLabel(agent))
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      Toggle(isOn: Binding(get: { agent.isEnabled }, set: { newValue in
        var updated = agent
        updated.isEnabled = newValue
        model.updateResident(updated)
        if newValue, updated.executionLimits?.notifies ?? true {
          Task { _ = await TaskReminderScheduler.requestAuthorization() }
        }
      })) {
        Text(agent.name)
      }
      .labelsHidden()
      .tint(MemoraPalette.textPrimary)
      .accessibilityLabel("\(agent.name)を動かす")
    }
    .padding(.horizontal, MemoraSpacing.lg)
    .frame(minHeight: 68)
  }

  private func scheduleLabel(_ agent: ResidentAgent) -> String {
    guard let next = agent.trigger.nextDue(after: .now) else { return agent.trigger.label }
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "ja_JP")
    formatter.calendar = Calendar(identifier: .gregorian)
    formatter.dateFormat = "M/d(E)"
    return "\(agent.trigger.label) · 次は\(formatter.string(from: next))"
  }

  @ViewBuilder
  private var jobsSection: some View {
    let rows = model.jobStatusRows
    if !rows.isEmpty {
      VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
        sectionTitle("進んでいる処理")
          .padding(.horizontal, MemoraSpacing.xs)
        AIAnswerSourceViews.SourceCard {
          Button {
            InteractionFeedback.shared.send(.tap)
            showsJobs = true
          } label: {
            HStack(spacing: MemoraSpacing.md) {
              if hasRunningJob(rows) {
                MemoraSpinner(size: 18)
              } else {
                Image(icon: .clock, size: 22)
                  .foregroundStyle(MemoraPalette.textPrimary)
                  .accessibilityHidden(true)
              }
              VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
                Text(rows.count == 1 ? rows[0].title : "\(rows.count)件の処理")
                  .font(MemoraTypography.rowTitle)
                  .foregroundStyle(MemoraPalette.textPrimary)
                Text(jobSummary(rows))
                  .font(MemoraTypography.metadata)
                  .foregroundStyle(MemoraPalette.textSecondary)
                  .lineLimit(2)
              }
              .frame(maxWidth: .infinity, alignment: .leading)
              MemoraDisclosureArrow()
            }
            .padding(.horizontal, MemoraSpacing.lg)
            .padding(.vertical, MemoraSpacing.md)
            .frame(maxWidth: .infinity, minHeight: 68, alignment: .leading)
            .contentShape(Rectangle())
          }
          .buttonStyle(MemoraRowButtonStyle())
          .accessibilityLabel("処理の状況を開く")
        }
      }
    }
  }

  private func hasRunningJob(_ rows: [JobStatusRow]) -> Bool {
    rows.contains { row in
      if case .running = row.state { return true }
      return false
    }
  }

  private func jobSummary(_ rows: [JobStatusRow]) -> String {
    switch rows[0].state {
    case .running(let stage): stage
    case .waiting: "待機中です。アプリを開いている間に順番に処理します。"
    case .stopped(let reason): reason
    }
  }

  private func sectionTitle(_ title: String) -> some View {
    Text(title)
      .font(MemoraTypography.secondary.weight(.semibold))
      .foregroundStyle(MemoraPalette.textPrimary)
      .accessibilityAddTraits(.isHeader)
  }
}

extension AskAIWorkView {
  /// Completed research kept for the work side's history button.
  struct FinishedSheet: View {
    @Environment(MemoraModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var open: (UUID) -> Void

    var body: some View {
      let reports = model.webResearchReports
        .filter { $0.workspaceID == model.currentTeamID && $0.mode == .deepResearch && $0.isChatSearch != true
          && $0.status != .searching && $0.status != .writing }
        .sorted { $0.createdAt > $1.createdAt }
      NavigationStack {
        Group {
          if reports.isEmpty {
            MemoraEmptyState(illustration: .search, title: "終わったワークはありません",
              message: "調べ終わったものは、ここに残ります。")
          } else {
            ScrollView {
              VStack(spacing: MemoraSpacing.md) {
                ForEach(reports) { report in
                  Button {
                    InteractionFeedback.shared.send(.tap)
                    open(report.id)
                  } label: {
                    VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
                      Text(report.query)
                        .font(MemoraTypography.rowTitle)
                        .foregroundStyle(MemoraPalette.textPrimary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                      Text("\(AIAnswerSourceViews.stamp(report.createdAt)) · Web \(report.sources.count)件")
                        .font(MemoraTypography.metadata)
                        .foregroundStyle(MemoraPalette.textSecondary)
                    }
                    .padding(.horizontal, MemoraSpacing.lg)
                    .padding(.vertical, MemoraSpacing.md)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
                    .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
                  }
                  .buttonStyle(MemoraRowButtonStyle())
                  .clipShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
                }
              }
              .padding(MemoraSpacing.screen)
              .frame(maxWidth: MemoraSpacing.readingWidth)
              .frame(maxWidth: .infinity)
            }
            .background(MemoraPalette.background)
          }
        }
        .navigationTitle("終わったワーク")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarActionItem(usesSystemBackground: false, placement: .confirmationAction) {
            ToolbarIconButton("閉じる", icon: .xmark) { dismiss() }
          }
        }
      }
      .memoraSheet(MemoraSheetConfiguration(detents: [.large]))
    }
  }
}
