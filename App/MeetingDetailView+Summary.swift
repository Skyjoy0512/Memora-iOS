import SwiftUI

extension MeetingDetailView {
  @ViewBuilder
  func insightContent(_ meeting: Meeting, proxy: ScrollViewProxy) -> some View {
    // Offered only when the records give a reason; otherwise nothing shows.
    let suggestions = model.projectSuggestions(for: meeting)
    // A note with a cover already lists its decisions, open questions and
    // homework, so only what changed against an earlier note is added below.
    let allChanges = model.meetingKnowledgeDiff(for: meeting)
    let diff = coverPresentation(meeting) == nil ? allChanges : allChanges.withoutNewItems
    let tasks = model.tasksShown(inMeeting: meeting.id)
    let projection = SummaryBodyProjection.make(markdown: meeting.summary, meeting: meeting, tasks: tasks)
    let displayMarkdown = projection.hasHiddenSections ? projection.displayMarkdown : meeting.summary
    let hasSummaryText = !meeting.summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    let showsSummaryBody: Bool = {
      if hasSummaryText { return true }
      switch meeting.status {
      case .ready, .partialFailure: return true
      default: return false
      }
    }()

    if let presentation = coverPresentation(meeting) {
      noteSummary(meeting, presentation: presentation, projection: projection, proxy: proxy)
    } else {
      if showsSummaryBody {
        VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
          // A generated document reads and edits at body size; a short summary
          // keeps its large single-text look. Duplicate sections hidden in the
          // display are merged back into every saved body edit.
          let isDocument = MarkdownBlockParser.hasBlockStructure(displayMarkdown)
          InlineMarkdownEditor(
            text: displayMarkdown,
            placeholder: "要約を追加",
            font: MemoraTypography.readingBody,
            minHeight: isDocument ? 320 : 120,
            rendersBlocks: true,
            draftKey: "meeting.\(meeting.id).summary",
            animatesReading: true,
            hidesDocumentTitle: true,
            onCommit: { edited in
              let merged = projection.merging(editedDisplay: edited)
              return await model.updateMeetingSummary(meeting.id, summary: merged)
            }
          )
        }
        .memoraCompletionReveal(revision: meeting.activeSummaryVersionID)
        .memoraEnter()
      }

      structuredSummary(meeting)
        .memoraEnter()
    }

    if !diff.isEmpty {
      MeetingKnowledgeDiffSection(diff: diff) { sourceID, time in
        model.push(.meetingCitation(sourceID, time ?? 0))
      }
    }
    if !suggestions.isEmpty {
      ProjectSuggestionCard(meeting: meeting, suggestions: suggestions)
        .transition(.opacity)
    }

    if FeatureFlags.isInlineSummaryPosterEnabled,
       !meeting.summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      MeetingSummaryPosterEntry(meetingID: meeting.id)
    }
  }

  /// A summary with a cover: what the note holds, the whole in a few lines,
  /// then the lists, then what was talked about. The text around the lists is
  /// still the one summary document, edited where it is read.
  func noteSummary(_ meeting: Meeting, presentation: SummaryPresentation,
                           projection: SummaryBodyProjection, proxy: ScrollViewProxy) -> some View {
    let tone = model.tone(for: meeting)
    let details = SummaryNoteDetails.make(for: meeting)
    let places = SummaryViewPlacement.make(presentation, statements: meeting.decisions + meeting.openQuestions, details: details)
    let tasks = model.tasksShown(inMeeting: meeting.id)
    let parts = projection.displayParts
    let chips = [
      NoteContentChips.Chip(target: .decisions, title: "決まった", count: meeting.decisions.count),
      NoteContentChips.Chip(target: .tasks, title: "宿題", count: tasks.count),
      NoteContentChips.Chip(target: .questions, title: "まだ", count: meeting.openQuestions.count),
      NoteContentChips.Chip(target: .talk, title: "話題", count: details.topicCount)
    ].filter { $0.count > 0 }
    return Group {
      if chips.count > 1 {
        NoteContentChips(chips: chips) { target in
          // The person's own homework is already at the top of the note.
          let isAbove = target == .tasks && model.tasksBelowOwnStrip(inMeeting: meeting.id).isEmpty
          withAnimation(reduceMotion ? nil : MemoraMotion.screen) {
            if isAbove { proxy.scrollTo(ScrollTarget.top, anchor: .top) } else { proxy.scrollTo(target, anchor: .top) }
          }
        }
        .memoraEnter()
      }

      if SummaryBodyProjection.hasWords(parts.lead) {
        summaryPart(meeting, text: parts.lead, key: "lead", details: SummaryNoteDetails()) { projection.merging(editedLead: $0) }
      }

      if !showsLocalPlaybackBar, !isSheetRoot {
        NoteContinuationRow(meetingID: meeting.id)
      }

      ForEach(places.opening) { view in
        SummaryViewBlock(view: view, meetingID: meeting.id, tone: tone)
          .memoraEnter()
      }

      ForEach(meeting.summarySectionOrder, id: \.self) { key in
        switch key {
        case .decisions:
          if !meeting.decisions.isEmpty {
            statements(meeting, title: MeetingInsightSection.decisions.title, items: meeting.decisions,
                       details: details, places: places, tone: tone)
              .id(NoteContentTarget.decisions)
          }
        case .tasks:
          if !model.tasksBelowOwnStrip(inMeeting: meeting.id).isEmpty {
            tasksSummary(meeting)
              .id(NoteContentTarget.tasks)
          }
        case .questions:
          if !meeting.openQuestions.isEmpty {
            statements(meeting, title: MeetingInsightSection.openQuestions.title, items: meeting.openQuestions,
                       details: details, places: places, tone: tone)
              .id(NoteContentTarget.questions)
          }
        }
      }

      if !parts.rest.isEmpty {
        VStack(alignment: .leading, spacing: 0) {
          sectionTitle("話したこと")
          summaryPart(meeting, text: parts.rest, key: "talk", details: details) { projection.merging(editedRest: $0) }
        }
        .id(NoteContentTarget.talk)
      }

      if !presentation.figures.isEmpty {
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          sectionTitle("出てきた数と日")
          NoteFiguresSection(meetingID: meeting.id, figures: presentation.figures, tone: tone)
        }
        .id(NoteContentTarget.figures)
      }

      if !details.missing.isEmpty {
        VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
          sectionTitle("まだ聞いていないこと")
          ForEach(details.missing, id: \.self) { item in
            HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
              Text("•")
                .foregroundStyle(MemoraPalette.textSecondary)
                .accessibilityHidden(true)
              Text(item)
                .foregroundStyle(MemoraPalette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            }
            .font(MemoraTypography.readingBody)
          }
        }
      }
    }
  }

  func sectionTitle(_ title: String) -> some View {
    Text(title)
      .font(MemoraTypography.sectionHeading)
      .foregroundStyle(MemoraPalette.textPrimary)
      .accessibilityAddTraits(.isHeader)
  }

  func statements(_ meeting: Meeting, title: String, items: [String], details: SummaryNoteDetails,
                          places: SummaryViewPlacement, tone: MemoraTone) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      sectionTitle(title)
      NoteStatementList(meetingID: meeting.id, statements: items, details: details,
                        pictures: places.attached, tone: tone, speakers: details.speakers)
    }
  }

  /// One half of the summary document. Its edits go back into the whole.
  func summaryPart(_ meeting: Meeting, text: String, key: String, details: SummaryNoteDetails,
                           merge: @escaping (String) -> String) -> some View {
    InlineMarkdownEditor(
      text: text,
      placeholder: "要約を追加",
      font: MemoraTypography.readingBody,
      minHeight: 120,
      rendersBlocks: true,
      draftKey: "meeting.\(meeting.id).summary.\(key)",
      animatesReading: true,
      hidesDocumentTitle: true,
      headingSources: details.headings,
      onOpenHeadingSource: { source in model.openTranscript(of: meeting.id, at: source.segmentID) },
      speakers: details.voices,
      onCommit: { edited in await model.updateMeetingSummary(meeting.id, summary: merge(edited)) }
    )
    .memoraCompletionReveal(revision: meeting.activeSummaryVersionID)
    .memoraEnter()
  }

  @ViewBuilder
  func structuredSummary(_ meeting: Meeting) -> some View {
    let tasks = model.tasksBelowOwnStrip(inMeeting: meeting.id)
    if !meeting.decisions.isEmpty || !tasks.isEmpty || !meeting.openQuestions.isEmpty {
      VStack(alignment: .leading, spacing: MemoraSpacing.xxl) {
        ForEach(meeting.summarySectionOrder, id: \.self) { key in
          switch key {
          case .decisions:
            if !meeting.decisions.isEmpty { decisionsSummary(meeting) }
          case .tasks:
            if !tasks.isEmpty { tasksSummary(meeting) }
          case .questions:
            if !meeting.openQuestions.isEmpty { questionsSummary(meeting) }
          }
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  }

  func decisionsSummary(_ meeting: Meeting) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      Text(MeetingInsightSection.decisions.title)
        .font(MemoraTypography.sectionHeading)
        .foregroundStyle(MemoraPalette.textPrimary)
        .accessibilityAddTraits(.isHeader)
        .memoraEnter()
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        ForEach(Array(meeting.decisions.enumerated()), id: \.offset) { index, item in
          HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
            Text("\(index + 1)")
              .font(MemoraTypography.readingBody)
              .foregroundStyle(MemoraPalette.textSecondary)
              .frame(minWidth: MemoraSpacing.md, alignment: .leading)
              .accessibilityHidden(true)
            Text(InlineMarkdownEditor.attributed(item))
              .font(MemoraTypography.readingBody)
              .foregroundStyle(MemoraPalette.textPrimary)
              .fixedSize(horizontal: false, vertical: true)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          .memoraEnter()
        }
      }
    }
  }

  func tasksSummary(_ meeting: Meeting) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
        Text(MeetingInsightSection.tasks.title)
          .font(MemoraTypography.sectionHeading)
          .foregroundStyle(MemoraPalette.textPrimary)
          .accessibilityAddTraits(.isHeader)
        Spacer(minLength: MemoraSpacing.sm)
        Button("追加") {
          isAddingTask = true
        }
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
        .frame(minHeight: MemoraSpacing.touchTarget)
        .contentShape(Rectangle())
        .buttonStyle(.plain)
        .accessibilityLabel("タスクを追加")
        .accessibilityIdentifier("meeting.tasks.add")
        .accessibilityHint("この会議に関連するタスクを作成します")
      }
      .memoraEnter()
      MeetingTasksSection(meetingID: meeting.id)
        .memoraEnter()
    }
  }

  func questionsSummary(_ meeting: Meeting) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      Text(MeetingInsightSection.openQuestions.title)
        .font(MemoraTypography.sectionHeading)
        .foregroundStyle(MemoraPalette.textPrimary)
        .accessibilityAddTraits(.isHeader)
        .memoraEnter()
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        ForEach(meeting.openQuestions, id: \.self) { question in
          HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.md) {
            Text("·")
              .font(MemoraTypography.readingBody)
              .foregroundStyle(MemoraPalette.textSecondary)
              .accessibilityHidden(true)
            Text(InlineMarkdownEditor.attributed(question))
              .font(MemoraTypography.readingBody)
              .foregroundStyle(MemoraPalette.textPrimary)
              .fixedSize(horizontal: false, vertical: true)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          .memoraEnter()
        }
      }
    }
  }
}
