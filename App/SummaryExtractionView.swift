import SwiftUI

/// Supporting extraction stays out of the primary reading flow. Task state is
/// read live from its own store, never from a generated historical checklist.
/// The three main sections follow the summary order; other extraction data,
/// coverage and section links remain below so nothing is lost.
struct SummaryExtractionView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  var meetingID: UUID
  @State private var editsHighlights = false
  @State private var editedFact: SummaryKnowledge.Fact?
  @State private var addsFact = false
  @State private var editingTask: MemoraTask?

  var body: some View {
    let meeting = model.meeting(id: meetingID)
    let version = meeting?.activeSummaryVersion
    let knowledge = version?.knowledge
    let transcriptFingerprint = meeting.flatMap { SummaryEvidence.fingerprint($0.transcript) }
    let current = meeting.map { version?.matches(record: $0) == true } ?? false
    let allowsSource = version?.sourceFingerprint == transcriptFingerprint && current
    let visibleFacts = knowledge?.facts.filter { $0.status.isVisible } ?? []
    let tasks = model.tasks(forMeeting: meetingID)
    let presentation = meeting.map {
      SummaryExtractionModel.make(meeting: $0, knowledge: knowledge, tasks: tasks, allowsSource: allowsSource)
    }

    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          if let meeting, let presentation {
            Text("まちがいがあれば、ここで直せます。")
              .font(MemoraTypography.secondary)
              .foregroundStyle(MemoraPalette.textSecondary)
              .fixedSize(horizontal: false, vertical: true)
              .padding(.horizontal, MemoraSpacing.xs)
              .memoraEnter()

            if knowledge != nil, !current {
              Text("本文・原文または抽出情報が編集されています。生成時の情報と本人の編集を区別して確認してください。本文とタスクは自動的に書き換えません。")
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, MemoraSpacing.xs)
                .padding(.top, MemoraSpacing.md)
                .accessibilityIdentifier("summary.extraction.stale")
            } else if knowledge == nil {
              Text("この要約には状態付きの抽出情報がありません。保存済みの要点・決定事項・タスクを確認できます。")
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, MemoraSpacing.xs)
                .padding(.top, MemoraSpacing.md)
            }

            ForEach(Array(presentation.sections.enumerated()), id: \.element.id) { index, section in
              extractionSection(section, meetingID: meetingID)
                .padding(.top, index == 0 ? MemoraSpacing.xl : MemoraTypography.headingSpaceAbove)
            }

            extraContent(meeting: meeting, version: version, knowledge: knowledge,
                         visibleFacts: visibleFacts, remainingFacts: presentation.remainingFacts,
                         current: current, allowsSource: allowsSource, transcriptFingerprint: transcriptFingerprint)
              .padding(.top, MemoraSpacing.section)
          } else {
            MemoraEmptyState(illustration: .search, title: "記録が見つかりません")
          }
        }
        .padding(.horizontal, MemoraSpacing.screen)
        .padding(.bottom, MemoraSpacing.section)
      }
      .background(MemoraPalette.background)
      .scrollBounceBehavior(.basedOnSize)
      .navigationTitle("要約のもと")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("戻る", icon: .chevronLeft) { dismiss() }
        }
        ToolbarActionItem(usesSystemBackground: false, placement: .confirmationAction) {
          MinutesConfirmButton("完了") { dismiss() }
        }
      }
      .sheet(item: $editedFact) { fact in
        if let version { SummaryFactEditor(meetingID: meetingID, versionID: version.id, original: fact) }
      }
      .sheet(isPresented: $addsFact) {
        if let version { SummaryFactEditor(meetingID: meetingID, versionID: version.id) }
      }
      .sheet(isPresented: $editsHighlights) { MeetingHighlightsEditor(meetingID: meetingID) }
      .sheet(item: $editingTask) { task in TaskEditView(task: task) }
    }
    .memoraScreenEntrance()
  }

  @ViewBuilder
  private func extractionSection(
    _ section: SummaryExtractionModel.Section,
    meetingID: UUID
  ) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
        Text(section.title)
          .font(MemoraTypography.sectionHeading)
          .foregroundStyle(MemoraPalette.textPrimary)
          .accessibilityAddTraits(.isHeader)
        Spacer(minLength: MemoraSpacing.sm)
        Text("\(section.rows.count)件")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
      }
      .padding(.horizontal, MemoraSpacing.xs)
      .padding(.bottom, MemoraSpacing.sm)

      if section.rows.isEmpty {
        MemoraEmptyNote(section.kind == .tasks
          ? "この会議からタスクは見つかりませんでした"
          : "該当する項目はありません")
          .padding(.horizontal, MemoraSpacing.xs)
      } else {
        VStack(alignment: .leading, spacing: 0) {
          ForEach(Array(section.rows.enumerated()), id: \.element.id) { index, row in
            extractionRow(row, meetingID: meetingID)
            if index < section.rows.count - 1 {
              MemoraRowDivider()
                .padding(.vertical, MemoraSpacing.sm)
            }
          }
        }
      }
    }
    .memoraEnter()
  }

  private func extractionRow(
    _ row: SummaryExtractionModel.Row,
    meetingID: UUID
  ) -> some View {
    HStack(alignment: .top, spacing: MemoraSpacing.md) {
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text(InlineMarkdownEditor.attributed(row.text))
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
          .fixedSize(horizontal: false, vertical: true)
          .frame(maxWidth: .infinity, alignment: .leading)

        if let metadata = row.metadata {
          if let source = row.source {
            Button {
              InteractionFeedback.shared.send(.tap)
              dismiss()
              model.detailPlaybackRequest = DetailPlaybackRequest(
                meetingID: meetingID,
                time: source.time > 0 ? source.time : nil,
                segmentID: source.segmentID
              )
            } label: {
              metadataLabel(metadata, showsWaveform: true)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(metadata) の原文へ")
          } else {
            metadataLabel(metadata, showsWaveform: false)
          }
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)

      Button {
        InteractionFeedback.shared.send(.tap)
        edit(row)
      } label: {
        Image(icon: .pencil, size: 18)
          .foregroundStyle(MemoraPalette.textPrimary)
          .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
          .contentShape(Rectangle())
      }
      .buttonStyle(MemoraQuietButtonStyle())
      .padding(.top, -MemoraSpacing.md)
      .padding(.trailing, -MemoraSpacing.md)
      .accessibilityLabel("\(row.text)を編集")
      .accessibilityIdentifier(row.fact.map { "summary.fact.edit.\($0.id)" } ?? "summary.extraction.edit.\(row.id)")
    }
    .accessibilityElement(children: .contain)
  }

  private func metadataLabel(_ metadata: String, showsWaveform: Bool) -> some View {
    HStack(spacing: MemoraSpacing.xs) {
      if showsWaveform {
        Image(icon: .waveform, size: 13)
          .foregroundStyle(MemoraPalette.textSecondary)
          .accessibilityHidden(true)
      }
      Text(metadata)
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
        .fixedSize(horizontal: false, vertical: true)
    }
    .frame(minHeight: 24, alignment: .leading)
  }

  private func edit(_ row: SummaryExtractionModel.Row) {
    if let task = row.task {
      editingTask = task
    } else if let fact = row.fact, model.meeting(id: meetingID)?.activeSummaryVersion != nil {
      editedFact = fact
    } else {
      editsHighlights = true
    }
  }

  @ViewBuilder
  private func extraContent(
    meeting: Meeting,
    version: TemplateSummary?,
    knowledge: SummaryKnowledge?,
    visibleFacts: [SummaryKnowledge.Fact],
    remainingFacts: [SummaryKnowledge.Fact],
    current: Bool,
    allowsSource: Bool,
    transcriptFingerprint: String?
  ) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
      Button("要点・決定事項・決まっていないことを編集", icon: .pencil) {
        editsHighlights = true
      }
      .font(MemoraTypography.secondary)
      .foregroundStyle(MemoraPalette.textPrimary)
      .frame(minHeight: MemoraSpacing.touchTarget)

      if !meeting.keyPoints.isEmpty {
        extraList(title: "保存済みの要点", items: meeting.keyPoints)
      }
      if !remainingFacts.isEmpty {
        VStack(alignment: .leading, spacing: MemoraSpacing.md) {
          Text(current ? "原文からの抽出" : "生成時の抽出")
            .font(MemoraTypography.secondary.weight(.semibold))
            .foregroundStyle(MemoraPalette.textPrimary)
            .accessibilityAddTraits(.isHeader)
          ForEach(remainingFacts) { fact in
            VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
              Text(fact.category.label + " · " + fact.status.label + (fact.origin == .user ? " · 本人の編集" : ""))
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
              Text(fact.content)
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textPrimary)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
              Button("編集", icon: .pencil) {
                editedFact = fact
              }
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textPrimary)
              .frame(minHeight: MemoraSpacing.touchTarget)
              .accessibilityIdentifier("summary.fact.edit.\(fact.id)")
              ForEach(fact.sourceReferences ?? [], id: \.self) { reference in
                if let segment = meeting.transcript.first(where: {
                  $0.id.uuidString.caseInsensitiveCompare(reference.sourceSegmentID) == .orderedSame
                }), segment.text.contains(reference.quote), allowsSource {
                  Button(meeting.duration > 0 ? "原文を確認 \(MemoraFormat.duration(segment.timestamp))" : "原文を確認",
                         icon: .textBubble) {
                    dismiss()
                    model.detailPlaybackRequest = DetailPlaybackRequest(
                      meetingID: meetingID,
                      time: meeting.duration > 0 ? segment.timestamp : nil,
                      segmentID: segment.id
                    )
                  }
                  .font(MemoraTypography.metadata)
                  .foregroundStyle(MemoraPalette.textPrimary)
                  .frame(minHeight: MemoraSpacing.touchTarget)
                }
              }
            }
            .padding(.vertical, MemoraSpacing.xs)
          }
        }
      }
      if let coverage = knowledge?.coverage, !coverage.isEmpty {
        VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
          Text("用途別の確認観点")
            .font(MemoraTypography.secondary.weight(.semibold))
            .foregroundStyle(MemoraPalette.textPrimary)
            .accessibilityAddTraits(.isHeader)
          ForEach(coverage, id: \.self) { item in
            HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
              Text(item.aspect)
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textPrimary)
              Spacer(minLength: MemoraSpacing.sm)
              Text(item.status.label)
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
            }
          }
          Text("未言及は取得できた原文の範囲での状態です。現実に情報が存在しないことは意味しません。")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      if knowledge != nil {
        Button("抽出情報を追加", icon: .plus) { addsFact = true }
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textPrimary)
          .frame(minHeight: MemoraSpacing.touchTarget)
      }
      SummarySectionIndex(meeting: meeting, onSelect: { dismiss() })
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private func extraList(title: String, items: [String]) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      Text(title)
        .font(MemoraTypography.secondary.weight(.semibold))
        .foregroundStyle(MemoraPalette.textPrimary)
        .accessibilityAddTraits(.isHeader)
      ForEach(items, id: \.self) { item in
        Text(InlineMarkdownEditor.attributed(item))
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
          .fixedSize(horizontal: false, vertical: true)
      }
    }
  }
}
