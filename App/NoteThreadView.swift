import SwiftUI

/// これまで: the same meeting over time. Each subject shows today's answer
/// large and what it was before; below, every note in order.
struct NoteThreadView: View {
  @Environment(MemoraModel.self) private var model
  var meetingID: UUID
  private static let askLimit = 20

  var body: some View {
    let notes = model.noteThread(of: meetingID)
    let trails = NoteTopicTrail.make(notes.map { ($0.id, $0.createdAt, $0.activeSummaryVersion?.presentation?.views ?? []) })
    let tone = notes.first.map { model.tone(for: $0) } ?? .suna
    ScrollView {
      LazyVStack(alignment: .leading, spacing: MemoraSpacing.section) {
        if !trails.isEmpty {
          VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(trails.enumerated()), id: \.element.id) { index, trail in
              subject(trail, tone: tone)
                .padding(.vertical, MemoraSpacing.xl)
                .memoraEnter()
              if index < trails.count - 1 { hairline }
            }
          }
        }
        VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
          Text("ノート")
            .font(MemoraTypography.sectionHeading)
            .accessibilityAddTraits(.isHeader)
          ForEach(notes) { note in noteRow(note) }
        }
        if !notes.isEmpty {
          let recent = notes.prefix(Self.askLimit)
          Button(notes.count > Self.askLimit ? "新しい\(Self.askLimit)件について聞く" : "これまでについて聞く") {
            InteractionFeedback.shared.send(.tap)
            NoteSelectionActions.ask(about: Set(recent.map(\.id)), in: model)
          }
          .buttonStyle(MemoraButtonStyle(emphasis: .secondary))
          .accessibilityIdentifier("thread.ask")
        }
      }
      .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
      .padding(.horizontal, MemoraSpacing.screen)
      .frame(maxWidth: .infinity)
      .padding(.bottom, model.bottomContentClearance)
    }
    .background(MemoraPalette.background)
    .memoraScreenEntrance()
    .navigationTitle("\(model.meeting(id: meetingID)?.displayTitle ?? "")のこれまで")
    .navigationBarTitleDisplayMode(.inline)
    .memoraBackButton(true)
  }

  private var hairline: some View {
    Rectangle()
      .fill(MemoraPalette.border)
      .frame(height: 1)
  }

  private func subject(_ trail: NoteTopicTrail, tone: MemoraTone) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      Button {
        open(trail.latest)
      } label: {
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          Text("\(trail.topic) · \(MinutesDateFormat.shortDate(trail.latest.date))")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
          Text(trail.latest.view.title)
            .summaryType(.answer, weight: .semibold)
            .foregroundStyle(MemoraPalette.textPrimary)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityHint("その時のノートを開きます")
      SummaryViewDrawing(view: trail.latest.view, tone: tone)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(SummaryViewText.spoken(trail.latest.view))
      ForEach(Array(trail.steps.dropFirst().enumerated()), id: \.offset) { _, step in
        Button {
          open(step)
        } label: {
          HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.md) {
            Text(MinutesDateFormat.shortDate(step.date))
              .font(MemoraTypography.metadata)
              .monospacedDigit()
              .frame(minWidth: 72, alignment: .leading)
            Text(step.view.title)
              .font(MemoraTypography.secondary)
              .multilineTextAlignment(.leading)
              .frame(maxWidth: .infinity, alignment: .leading)
          }
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
          .frame(minHeight: MemoraSpacing.touchTarget)
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("その時のノートを開きます")
      }
    }
  }

  private func noteRow(_ note: Meeting) -> some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      model.push(.meeting(note.id))
    } label: {
      HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.md) {
        Text(MinutesDateFormat.shortDate(note.createdAt))
          .font(MemoraTypography.metadata)
          .monospacedDigit()
          .foregroundStyle(MemoraPalette.textSecondary)
          .frame(minWidth: 72, alignment: .leading)
        VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
          Text(note.displayTitle)
            .font(MemoraTypography.secondary.weight(.semibold))
            .foregroundStyle(MemoraPalette.textPrimary)
          if let line = note.activeSummaryVersion?.presentation?.line {
            Text(line)
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.listSecondary)
          }
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
      }
      .frame(minHeight: MemoraSpacing.rowMinHeight)
      .contentShape(Rectangle())
    }
    .buttonStyle(MemoraRowButtonStyle())
    .contextMenu {
      if note.id != meetingID {
        // Taking a note out changes nothing in either note.
        Button("このつながりを外す", icon: .xmark) { separate(note) }
      }
    }
  }

  private func separate(_ note: Meeting) {
    guard let start = model.meeting(id: meetingID) else { return }
    let isEarlier = note.createdAt < start.createdAt
    let saved = model.answerContinuation(of: isEarlier ? start.id : note.id, from: isEarlier ? note.id : start.id, isSame: false)
    InteractionFeedback.shared.send(saved ? .selection : .error)
  }

  private func open(_ step: NoteTopicTrail.Step) {
    InteractionFeedback.shared.send(.tap)
    model.push(.meeting(step.meetingID))
  }
}
