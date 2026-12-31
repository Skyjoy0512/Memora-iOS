import SwiftUI

struct SummaryGenerationSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var template: SummaryTemplateChoice?
  @State private var engineChoice: SummaryEngineChoice?
  @State private var length = SummaryLength.standard
  @State private var processingMode = SummaryProcessingMode.balanced
  @State private var useCaseID = ""
  @State private var startFailure: String?
  @State private var showsPrivacy = false
  @State private var showsOtherTemplates = false
  @State private var showsEnginePicker = false
  @State private var showsAdvanced = false
  @State private var didPrepare = false
  @State private var newInstruction: SummaryMarketTemplate?
  @State private var openedInstructionID: String?
  var meetingID: UUID

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          templateSection
            .memoraEnter()
          VStack(spacing: 0) {
            otherTemplatesRow
            MemoraRowDivider(leadingInset: MemoraSpacing.lg, trailingInset: MemoraSpacing.lg)
            ownInstructionRow
          }
          .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
          .padding(.top, MemoraSpacing.lg)
          .memoraEnter()
          lengthSection
            .padding(.top, MemoraSpacing.xl)
            .memoraEnter()
          aiAndAdvancedCard
            .padding(.top, MemoraSpacing.lg)
            .memoraEnter()
        }
        .padding(.horizontal, MemoraSpacing.lg)
        .padding(.bottom, MemoraSpacing.section)
      }
      .background(MemoraPalette.background)
      .safeAreaInset(edge: .bottom, spacing: 0) { generateAction }
      .navigationTitle("要約する")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("やめる", icon: .xmark) { dismiss() }
        }
      }
      .onAppear {
        guard !didPrepare else { return }
        didPrepare = true
        length = model.summaryPreferences.length
        processingMode = model.summaryPreferences.processingMode
        useCaseID = model.meeting(id: meetingID)?.summaryUseCaseID ?? ""
      }
      .sheet(isPresented: $showsPrivacy) { RecordPrivacySettingsView(meetingID: meetingID) }
      .sheet(isPresented: $showsOtherTemplates) {
        SummaryTemplateChoicesView(selection: templateSelection, choices: choices)
      }
      .sheet(item: $newInstruction, onDismiss: selectNewInstruction) {
        SummaryTemplateEditor(template: $0, trialNoteID: meetingID)
      }
      .onChange(of: newInstruction) { _, new in
        if let new { openedInstructionID = new.id }
      }
      .sheet(isPresented: $showsEnginePicker) {
        SummaryEnginePickerView(engineChoice: $engineChoice)
      }
    }
    .memoraScreenEntrance()
    .memoraSheet(MemoraSheetConfiguration(detents: [.large]))
  }

  private var templateSection: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      sectionHeading("まとめ方")
      MemoraTemplatePicker(selection: templateSelection)
        .padding(.horizontal, MemoraSpacing.xxs)
      Text(templateDescription)
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, MemoraSpacing.xs)
    }
    .padding(.top, MemoraSpacing.lg)
  }

  private var otherTemplatesRow: some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      showsOtherTemplates = true
    } label: {
      HStack(spacing: MemoraSpacing.sm) {
        Text("ほかのテンプレート")
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
        Spacer(minLength: MemoraSpacing.sm)
        Text("\(choices.count)件")
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textSecondary)
        MemoraDisclosureArrow()
      }
      .padding(.horizontal, MemoraSpacing.lg)
      .frame(minHeight: 52)
      .contentShape(Rectangle())
    }
    .buttonStyle(MemoraRowButtonStyle())
    .accessibilityHint("すべてのテンプレートから選びます")
  }

  /// An instruction that was saved is the one to use now.
  private func selectNewInstruction() {
    if let id = openedInstructionID, let choice = model.summaryChoice(id) { template = choice }
    openedInstructionID = nil
  }

  private var ownInstructionRow: some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      newInstruction = SummaryMarketTemplate(id: "custom.\(UUID().uuidString)",
        title: "", detail: "", symbol: .docText, lead: "", isCustom: true)
    } label: {
      HStack(spacing: MemoraSpacing.sm) {
        Text("自分で指示を書く")
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
        Spacer(minLength: MemoraSpacing.sm)
        MemoraDisclosureArrow()
      }
      .padding(.horizontal, MemoraSpacing.lg)
      .frame(minHeight: 52)
      .contentShape(Rectangle())
    }
    .buttonStyle(MemoraRowButtonStyle())
    .accessibilityIdentifier("summary.ownInstruction")
  }

  private var lengthSection: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      sectionHeading("詳しさ")
      MemoraSectionPicker(
        items: SummaryLength.allCases,
        selection: $length,
        title: \.title,
        compact: true,
        showsTrack: true
      )
      .accessibilityIdentifier("summary.length")
    }
  }

  private var aiAndAdvancedCard: some View {
    VStack(spacing: 0) {
      Button {
        InteractionFeedback.shared.send(.tap)
        showsEnginePicker = true
      } label: {
        HStack(spacing: MemoraSpacing.sm) {
          Text("AI")
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
          Spacer(minLength: MemoraSpacing.sm)
          Text(engineLabel)
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textSecondary)
            .lineLimit(1)
          MemoraDisclosureArrow()
        }
        .padding(.horizontal, MemoraSpacing.lg)
        .frame(minHeight: 52)
        .contentShape(Rectangle())
      }
      .buttonStyle(MemoraRowButtonStyle())
      .accessibilityIdentifier("summary.engineChoice")
      .accessibilityLabel("AI、\(engineLabel)")

      MemoraRowDivider(leadingInset: MemoraSpacing.lg, trailingInset: MemoraSpacing.lg)

      Button {
        InteractionFeedback.shared.send(.tap)
        withAnimation(reduceMotion ? nil : MemoraMotion.control) {
          showsAdvanced.toggle()
        }
      } label: {
        HStack(spacing: MemoraSpacing.sm) {
          Text("詳細設定")
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
          Spacer(minLength: MemoraSpacing.sm)
          MemoraOpenArrow(isOpen: showsAdvanced)
        }
        .padding(.horizontal, MemoraSpacing.lg)
        .frame(minHeight: 52)
        .contentShape(Rectangle())
      }
      .buttonStyle(MemoraRowButtonStyle())
      .accessibilityIdentifier("summary.advanced")
      .accessibilityValue(showsAdvanced ? "展開" : "折りたたみ")

      if showsAdvanced {
        MemoraRowDivider(leadingInset: MemoraSpacing.lg, trailingInset: MemoraSpacing.lg)
        VStack(alignment: .leading, spacing: MemoraSpacing.md) {
          let useCaseOptions = [MemoraMenuPickerOption(value: "", title: "指定しない")]
            + OccupationCatalog.useCases.map { MemoraMenuPickerOption(value: $0.id, title: $0.title) }
          MemoraMenuPicker(title: "用途", selection: $useCaseID, options: useCaseOptions)
          if usesCloud {
            SummaryProcessingPicker(mode: $processingMode, supportsControl:
              SummaryGenerationPolicy.supportsThinkingControl(model.summaryConfiguration(for: selectedEngine).llm))
          }
        }
        .padding(.horizontal, MemoraSpacing.lg)
        .padding(.vertical, MemoraSpacing.lg)
      }
    }
    .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
  }

  private func sectionHeading(_ title: String) -> some View {
    Text(title)
      .font(MemoraTypography.secondary.weight(.semibold))
      .foregroundStyle(MemoraPalette.textPrimary)
      .padding(.horizontal, MemoraSpacing.xs)
      .accessibilityAddTraits(.isHeader)
  }

  private var templateSelection: Binding<SummaryTemplateChoice?> {
    Binding(
      get: { template },
      set: { choice in
        template = choice
      }
    )
  }

  private var templateDescription: String {
    if let template { return template.detail }
    if resolvedChoice.id == SummaryTemplateChoice.adaptive.id {
      return "今回は、内容に合わせてまとめます"
    }
    return "今回は、\(resolvedChoice.title)でまとめます"
  }

  private var engineLabel: String {
    switch selectedEngine {
    case .settings: "設定に従う（\(model.aiEngine.shortLabel)）"
    case .onDevice: "端末内AI"
    case .registered(let id):
      model.registeredLLMs.models.first { $0.id == id }?.name ?? "登録したAI"
    }
  }

  private var generateAction: some View {
    let configuration = model.summaryConfiguration(for: selectedEngine)
    let fingerprint = model.meeting(id: meetingID).flatMap(SummaryJobFingerprint.make)
    let workspace = model.aiWorkspaceGeneration
    return VStack(spacing: MemoraSpacing.md) {
      if usesCloud {
        Text("\(configuration.llm.summaryDestination)へノートを送る")
          .font(MemoraTypography.metadata).foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
          .accessibilityIdentifier("summary.destination")
      }
      if let message = unavailableReason ?? startFailure {
        Text(message).font(MemoraTypography.metadata).foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
          .accessibilityIdentifier("summary.startFailure")
        if let meeting = model.meeting(id: meetingID), usesCloud,
           !RecordAccessPolicy.allowsSummarySubmission(meeting.effectivePrivacy) {
          Button("送信の許可を確認") { showsPrivacy = true }.frame(minHeight: MemoraSpacing.touchTarget)
        }
      }
      Button {
        startFailure = nil
        var preferences = model.summaryPreferences
        preferences.length = length
        preferences.processingMode = processingMode
        let started = model.generateSummary(
          meetingID, choice: resolvedChoice, configuration: configuration,
          automaticallySelect: template == nil && model.summaryPreferences.method == .automatic && useCaseID.isEmpty,
          useCaseID: useCaseID, preferences: preferences,
          submission: SummarySubmissionIntent(meetingID: meetingID, inputFingerprint: fingerprint,
            workspaceGeneration: workspace, engine: configuration.engine, llm: configuration.llm)
        )
        if started {
          learnChoice()
          dismiss()
        }
        else {
          startFailure = unavailableReason ?? model.persistenceFailureMessage
            ?? "開始できませんでした。もう一度お試しください。"
        }
      } label: {
        Text(usesCloud ? "送信して要約" : "要約する").frame(maxWidth: .infinity)
      }
      .buttonStyle(MemoraButtonStyle(height: 52))
      .accessibilityIdentifier("summary.generate")
      .disabled(unavailableReason != nil)
    }
    .padding(.horizontal, MemoraSpacing.screen)
    .padding(.top, MemoraSpacing.md)
    .padding(.bottom, MemoraSpacing.lg)
    .background(MemoraPalette.background)
  }

  /// Remembers what the person chose, when it differs from the choice the app
  /// would have made on its own.
  ///
  /// Only a choice the person made is learned. The automatic summary is never
  /// counted as a correction, and a mode the app could not read is never
  /// learned at all.
  private func learnChoice() {
    guard let chosen = template, let meeting = model.meeting(id: meetingID) else { return }
    let mode = model.summaryMode(for: meeting)
    guard mode != .unknown else { return }
    let suggested = model.automaticSummaryChoice(for: meeting,
      useCaseID: useCaseID.isEmpty ? nil : useCaseID).id
    guard suggested != chosen.id else { return }
    model.learnSummaryModePreference(mode: mode, templateID: chosen.id)
  }

  private var unavailableReason: String? {
    guard let meeting = model.meeting(id: meetingID) else { return "ノートが見つかりません。開き直してください。" }
    if meeting.transcript.allSatisfy({ $0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) {
      return "要約できる文字起こしがありません。原文を確認してください。"
    }
    if model.currentTeamID != nil { return "このワークスペースでは要約を実行できません。" }
    if model.isRestoring { return "復元が終わってから要約できます。" }
    if model.isStoreProtected { return "保存領域を利用できません。端末のロックを解除して開き直してください。" }
    if model.processing.isActive(meetingID) || model.speakerAnalysisIDs.contains(meetingID) {
      return "このノートの処理が終わってから要約できます。"
    }
    if usesCloud && !RecordAccessPolicy.allowsSummarySubmission(meeting.effectivePrivacy) { return "このノートはAIに送らない設定です" }
    return nil
  }

  private var selectedEngine: SummaryEngineChoice { engineChoice ?? model.defaultSummaryEngineChoice }

  private var usesCloud: Bool {
    let engine = AIEngineService.effectiveEngine(model.summaryConfiguration(for: selectedEngine).engine)
    return engine == .cloud || engine == .memora
  }

  private var resolvedChoice: SummaryTemplateChoice {
    if let template { return template }
    guard let meeting = model.meeting(id: meetingID) else { return model.defaultSummaryChoice }
    return model.automaticSummaryChoice(for: meeting, useCaseID: useCaseID.isEmpty ? nil : useCaseID)
  }

  private var choices: [SummaryTemplateChoice] {
    var seen: Set<String> = []
    return (model.recommendedSummaryChoices + model.allSummaryChoices).filter { seen.insert($0.id).inserted }
  }
}
