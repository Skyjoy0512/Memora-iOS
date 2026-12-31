import SwiftUI

/// Watching one deep research run. Progress and steps come from the stored
/// report itself; finishing shows the flower once, then the report is ready.
struct ResearchProgressView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.scenePhase) private var scenePhase
  var reportID: UUID
  @State private var showsReport = false
  @State private var showsDoneMessage = false
  @State private var finishTask: Task<Void, Never>?
  @State private var didWatchBusy = false
  @State private var isCoverVisible = true

  private var report: WebResearchReport? { model.webResearch(id: reportID) }
  private var isBusy: Bool { model.webResearchBusyIDs.contains(reportID) }
  private var isFinished: Bool {
    guard let report else { return false }
    return !isBusy && report.status != .searching && report.status != .writing
  }

  var body: some View {
    NavigationStack {
      ZStack {
        MemoraPalette.background.ignoresSafeArea()
        if let report {
          content(report)
        } else {
          MemoraEmptyState(illustration: .gone, title: "調査が見つかりません",
            message: "この調査は削除されたか、保存先が変わりました。")
        }
      }
      .safeAreaInset(edge: .top, spacing: 0) {
        topBar(report)
          .modifier(MemoraHandBarSurface(tone: isCoverVisible && report != nil ? .suna : nil))
      }
      .safeAreaInset(edge: .bottom, spacing: 0) {
        bottomArea(report)
      }
      .toolbar(.hidden, for: .navigationBar)
      .navigationDestination(isPresented: $showsReport) {
        WebResearchDetailView(reportID: reportID)
      }
    }
    .onAppear {
      didWatchBusy = isBusy
      if isFinished, let report, report.status == .complete {
        showsDoneMessage = true
      }
    }
    .onChange(of: isBusy) { old, new in
      if old && !new {
        didWatchBusy = false
        celebrateIfFinished()
      }
    }
    .onDisappear { finishTask?.cancel() }
  }

  private func content(_ report: WebResearchReport) -> some View {
    let steps = ResearchPlan.progress(for: report, isBusy: isBusy)
    return ScrollView {
      VStack(alignment: .leading, spacing: MemoraSpacing.xl) {
        VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
          Text(report.query.isEmpty ? "くわしく調べる" : report.query)
            .memoraCalmTitle(32)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
          Spacer(minLength: MemoraSpacing.xl)
          if showsFlower(report) {
            MemoraDoneFlower(width: 124)
              .frame(height: 62)
          } else {
            // One bar for each step; finished and running steps are filled.
            HStack(spacing: MemoraSpacing.xs) {
              ForEach(steps) { step in
                Capsule()
                  .fill(step.state == .pending
                    ? AnyShapeStyle(.memoraChip) : AnyShapeStyle(MemoraPalette.textPrimary))
                  .frame(height: 4)
              }
            }
            .accessibilityHidden(true)
          }
          Text(titleText(report, steps: steps))
            .font(MemoraTypography.rowTitle)
            .fixedSize(horizontal: false, vertical: true)
          TimelineView(.periodic(from: .now, by: 30)) { context in
            Text(subtitle(report, now: context.date))
              .font(MemoraTypography.metadata)
              .foregroundStyle(.memoraQuiet)
          }
        }
        .padding(.horizontal, MemoraSpacing.xxl)
        .padding(.top, MemoraSpacing.xs)
        .padding(.bottom, MemoraSpacing.xl)
        .frame(maxWidth: .infinity, minHeight: 210, alignment: .topLeading)
        .memoraCover(.suna)
        .onGeometryChange(for: Bool.self) { proxy in
          proxy.frame(in: .global).maxY > WindowSafeArea.insets.top + 44
        } action: { _, visible in
          if isCoverVisible != visible { isCoverVisible = visible }
        }
        .padding(.horizontal, -MemoraSpacing.screen)

        VStack(spacing: 0) {
          ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
            stepRow(step)
            if index < steps.count - 1 { MemoraRowDivider() }
          }
        }
        .accessibilityElement(children: .contain)
      }
      .padding(.horizontal, MemoraSpacing.screen)
      .padding(.bottom, MemoraSpacing.xxl)
      .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
      .frame(maxWidth: .infinity)
    }
    .tracksRootTabScroll()
  }

  private func showsFlower(_ report: WebResearchReport) -> Bool {
    report.status == .complete
  }

  private func titleText(_ report: WebResearchReport, steps: [ResearchPlan.ProgressStep]) -> String {
    if report.status == .complete {
      return showsDoneMessage ? "調べ終わりました" : "まとめています"
    }
    if report.status == .interrupted {
      return report.interruptionReason == .timedOut ? "時間内に終わりませんでした" : "ここで止めました"
    }
    if report.status == .writing { return "根拠をまとめています" }
    if report.status == .failed { return "調べられませんでした" }
    let running = steps.first(where: { $0.state == .running })
    let title = running?.title ?? "調べています"
    return "\(title)を調べています"
  }

  private func subtitle(_ report: WebResearchReport, now: Date) -> String {
    if report.status == .failed { return report.error ?? "取得できた内容は残っています。" }
    if report.status == .complete || report.status == .interrupted {
      let records = ResearchPlan.recordCount(in: report) ?? 0
      if report.sources.isEmpty && records == 0 { return "取得できた資料はありません" }
      return "Web \(report.sources.count)件" + (records > 0 ? " · ノート \(records)件" : "")
    }
    let elapsed = now.timeIntervalSince(report.createdAt)
    let left = max(0, ResearchPlan.maximumSeconds - elapsed)
    let minutes = max(1, Int(ceil(left / 60)))
    if report.status == .writing { return "\(report.sources.count)件を読みました · まとめています" }
    return "\(report.sources.count)件を読みました · あと\(minutes)分くらい"
  }

  private func stepRow(_ step: ResearchPlan.ProgressStep) -> some View {
    HStack(alignment: .top, spacing: MemoraSpacing.md) {
      Group {
        switch step.state {
        case .done:
          Image(icon: .checkmarkCircle, size: 22)
            .foregroundStyle(MemoraPalette.textPrimary)
        case .running:
          Circle()
            .fill(MemoraPalette.textPrimary)
            .frame(width: 6, height: 6)
        case .pending:
          Image(icon: .circleDotted, size: 22)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
      }
      .frame(width: 24, height: 24, alignment: .center)
      .accessibilityHidden(true)

      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text(step.title)
          .font(step.state == .running ? MemoraTypography.rowTitle : MemoraTypography.body)
          .foregroundStyle(step.state == .pending ? MemoraPalette.textSecondary : MemoraPalette.textPrimary)
          .fixedSize(horizontal: false, vertical: true)
        Text(step.detail)
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .padding(.vertical, MemoraSpacing.md)
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .combine)
    .accessibilityLabel("\(step.title)、\(step.detail)")
  }

  private func topBar(_ report: WebResearchReport?) -> some View {
    HStack(spacing: MemoraSpacing.sm) {
      glassButton("戻る", icon: .chevronLeft) {
        dismiss()
      }
      Text(isCoverVisible ? "" : report?.query ?? "くわしく調べる")
        .font(MemoraTypography.rowTitle)
        .foregroundStyle(MemoraPalette.textPrimary)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .frame(maxWidth: .infinity, alignment: .center)
        .accessibilityAddTraits(.isHeader)
      glassButton(stopButtonTitle(report), icon: .xmark) {
        if let report, report.status == .searching || report.status == .writing {
          model.stopResearch(reportID)
        } else {
          dismiss()
        }
      }
    }
    .padding(.horizontal, MemoraSpacing.lg)
    .padding(.bottom, MemoraSpacing.sm)
  }

  private func stopButtonTitle(_ report: WebResearchReport?) -> String {
    guard let report, report.status == .searching || report.status == .writing else { return "閉じる" }
    return "やめる"
  }

  private func glassButton(_ title: String, icon: MemoraIcon, action: @escaping () -> Void) -> some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      action()
    } label: {
      ToolbarIconGlyph(icon: icon)
        .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
        .contentShape(Circle())
        .memoraGlass(in: Circle(), interactive: true, backed: false)
    }
    .buttonStyle(.plain)
    .accessibilityLabel(title)
  }

  @ViewBuilder
  private func bottomArea(_ report: WebResearchReport?) -> some View {
    VStack(spacing: MemoraSpacing.md) {
      if canShowLeavingNote(report) {
        Text("ほかの画面を見ていても続きます")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .multilineTextAlignment(.center)
          .fixedSize(horizontal: false, vertical: true)
      }
      if isFinished, let report, canOpenReport(report) {
        Button {
          InteractionFeedback.shared.send(.tap)
          showsReport = true
        } label: {
          Text(report.status == .complete ? "調べたことを見る" : "取れた分を見る")
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(MemoraButtonStyle(height: 52))
      } else {
        Button {
          InteractionFeedback.shared.send(.tap)
          model.selectedTab = .home
          dismiss()
        } label: {
          Text("ホームに戻る")
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(MemoraButtonStyle(emphasis: .secondary, height: 52))
      }
    }
    .padding(.horizontal, MemoraSpacing.screen)
    .padding(.top, MemoraSpacing.sm)
    .padding(.bottom, MemoraSpacing.sm)
    .background(MemoraPalette.background)
  }

  private func canOpenReport(_ report: WebResearchReport) -> Bool {
    if report.status == .complete { return true }
    return (report.status == .interrupted || report.status == .failed) && !report.sources.isEmpty
  }

  private func canShowLeavingNote(_ report: WebResearchReport?) -> Bool {
    guard let report, isBusy, scenePhase == .active,
          report.status == .searching || report.status == .writing else { return false }
    let left = ResearchPlan.maximumSeconds - Date.now.timeIntervalSince(report.createdAt)
    return left > 0
  }

  private func celebrateIfFinished() {
    guard let report else { return }
    guard report.status == .complete else { return }
    InteractionFeedback.shared.send(.success)
    finishTask?.cancel()
    finishTask = Task { @MainActor in
      try? await Task.sleep(for: .milliseconds(1250))
      guard !Task.isCancelled else { return }
      withAnimation(reduceMotion ? nil : .easeOut(duration: 0.25)) { showsDoneMessage = true }
    }
  }
}
