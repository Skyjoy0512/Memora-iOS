import EventKit
import SwiftUI

/// Looking back on one day. The words come from JournalRecapWriter and the
/// records that already exist; when there is nothing to tell, only the line
/// and the things that were decided are shown.
struct JournalRecapView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.dynamicTypeSize) private var typeSize
  @Environment(\.scenePhase) private var scenePhase

  var date: Date

  @AppStorage(JournalPreferences.includeRecordingsKey) private var includeRecordings = true
  @AppStorage(JournalPreferences.includeCalendarKey) private var includeCalendar = true
  @AppStorage(JournalPreferences.includePhotosKey) private var includePhotos = true
  @AppStorage(JournalPreferences.hiddenIDsKey) private var hiddenIDsValue = ""
  @AppStorage("memora.journal.calendarIDs") private var selectedCalendarIDs = ""

  @State private var calendarEvents: [JournalCalendarEvent] = []
  @State private var calendarRefresh = 0
  @State private var showsReview = false
  @State private var showsAdd = false
  @State private var writeQuestion: String?
  @State private var openSource: JournalDecisionSource?
  @State private var quoteProgress: CGFloat = 0
  @State private var showsKeptBadge = false
  @State private var keepTask: Task<Void, Never>?

  private let calendar = Calendar.current

  private var hiddenIDs: Set<String> { JournalPreferences.ids(from: hiddenIDsValue) }

  private var calendarKey: String {
    "\(calendar.startOfDay(for: date).timeIntervalSince1970)-\(includeCalendar)-\(selectedCalendarIDs)-\(calendarRefresh)"
  }

  var body: some View {
    let now = Date.now
    let ownTasks = model.ownTasks
    let recap = JournalDailyRecap.build(
      date: date,
      meetings: model.meetings,
      tasks: ownTasks,
      entries: model.lifeLogEntries,
      now: now,
      calendar: calendar,
      spaces: model.spaces,
      people: model.people,
      events: calendarEvents
    )
    let digest = JournalDigest.build(
      day: date,
      events: calendarEvents,
      entries: model.lifeLogEntries,
      meetings: model.meetings,
      tasks: ownTasks,
      now: now,
      calendar: calendar,
      includeRecordings: includeRecordings,
      includeCalendar: includeCalendar,
      includePhotos: includePhotos,
      hiddenIDs: hiddenIDs
    )
    let faces = JournalDigest.faces(for: digest.items, model: model, limit: 6)
    let talks = JournalDigest.timedTalks(from: digest.items, model: model, day: date, now: now, calendar: calendar)
    let plan = JournalDayLinePlan.timed(
      talks: talks,
      startHour: 8,
      endHour: 20,
      totalLength: 350,
      loop: 7.5,
      lineWidth: 2.5,
      nextFromHour: calendar.isDateInToday(date) ? JournalDayLinePlan.hour(now, calendar: calendar) : nil,
      minimumTalkShare: 0.10
    )
    let quote = bestQuote(meetings: model.meetings, now: now)
    let shareText = shareText(recap: recap)
    let decisionSources = Dictionary(grouping: recap.context.decisionSources, by: \.statement)
    let paragraph = JournalRecapWriter.recapParagraph(for: recap)

    ScrollView {
      VStack(alignment: .leading, spacing: MemoraSpacing.xl) {
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          Text(JournalPreferences.dayLabel(date, calendar: calendar))
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
          Text(recap.heading)
            .font(MemoraTypography.screenTitle)
            .foregroundStyle(MemoraPalette.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .memoraTitleReveal()
            .accessibilityAddTraits(.isHeader)
        }
        .memoraEnter()

        VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
          if !faces.isEmpty {
            HStack(spacing: MemoraSpacing.xl - MemoraSpacing.xs) {
              ForEach(faces) { face in
                PersonAvatar(name: face.name, size: 28, photoData: face.photoData)
              }
            }
            .frame(maxWidth: .infinity)
          }

          VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
            JournalLineScrubber(
              segments: plan.segments.isEmpty ? [.init(kind: .quiet, length: 350)] : plan.segments,
              axis: .horizontal,
              lineWidth: 2.5,
              spots: plan.spots,
              showsLabel: true
            )
            .frame(maxWidth: .infinity)
            .allowsHitTesting(!plan.spots.isEmpty)
            HStack(spacing: 0) {
              Text("8:00")
              Spacer(minLength: 0)
              Text("12:00")
              Spacer(minLength: 0)
              Text("16:00")
              Spacer(minLength: 0)
              Text("20:00")
            }
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
          }
        }
        .memoraEnter()

        if !paragraph.isEmpty, !recap.items.isEmpty || recap.isFuture {
          Text(paragraph)
            .font(MemoraTypography.readingBody)
            .foregroundStyle(MemoraPalette.textPrimary)
            .lineSpacing(MemoraTypography.readingLineSpacing)
            .fixedSize(horizontal: false, vertical: true)
            .memoraEnter()
        }

        if !recap.context.decisions.isEmpty {
          decisionSection(recap.context.decisions, sources: decisionSources)
            .memoraEnter()
        }

        if let quote {
          quoteCard(quote)
            .memoraEnter()
        }

        selfQuestions
          .memoraEnter()
      }
      .padding(.horizontal, MemoraSpacing.screen)
      .padding(.top, MemoraSpacing.xs)
      .padding(.bottom, model.bottomContentClearance + MemoraSpacing.xxl)
      .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
      .frame(maxWidth: .infinity)
    }
    .background(MemoraPalette.background)
    .foregroundStyle(MemoraPalette.textPrimary)
    .contentMargins(.top, 0, for: .scrollContent)
    .toolbarBackground(.hidden, for: .navigationBar)
    .navigationBarBackButtonHidden(true)
    .navigationBarTitleDisplayMode(.inline)
    .toolbar {
      ToolbarActionItem(usesSystemBackground: false, placement: .topBarLeading) {
        ToolbarIconButton("戻る", icon: .chevronLeft) { dismiss() }
      }
      ToolbarItemGroup(placement: .topBarTrailing) {
        ShareLink(item: shareText) {
          Label("共有", icon: .squareAndArrowUp)
            .labelStyle(.iconOnly)
        }
        .accessibilityLabel("共有")
        Menu {
          Button("詳しい振り返り", icon: .chartBar) {
            InteractionFeedback.shared.send(.tap)
            showsReview = true
          }
          Button("記録を追加", icon: .squareAndPencil) {
            InteractionFeedback.shared.send(.tap)
            showsAdd = true
          }
          Button("ジャーナルに残すもの", icon: .gearshape) {
            InteractionFeedback.shared.send(.tap)
            model.journalPath.append(.journalSettings)
          }
        } label: {
          Label("その他", icon: .ellipsis)
            .labelStyle(.iconOnly)
        }
        .accessibilityLabel("その他")
      }
    }
    .memoraScreenEntrance()
    .task(id: calendarKey) {
      await loadCalendarEvents()
    }
    .onChange(of: scenePhase) { _, phase in
      if phase == .active { calendarRefresh += 1 }
    }
    .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged)) { _ in
      calendarRefresh += 1
    }
    .sheet(isPresented: $showsReview) {
      JournalReviewView(date: date)
    }
    .sheet(isPresented: $showsAdd) {
      LifeLogCreationSheet(date: date)
    }
    .sheet(isPresented: Binding(get: { writeQuestion != nil }, set: { if !$0 { writeQuestion = nil } })) {
      if let writeQuestion {
        JournalWriteSheet(date: date, question: writeQuestion)
      }
    }
    .sheet(item: $openSource) { source in
      NavigationStack {
        MeetingDetailView(
          meetingID: source.meetingID,
          initialPlaybackStart: source.timestamp,
          showsLocalPlaybackBar: true
        )
      }
    }
    .onDisappear {
      keepTask?.cancel()
    }
  }

  @ViewBuilder
  private func decisionSection(_ decisions: [String], sources: [String: [JournalDecisionSource]]) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.md) {
        Text("決まったこと")
          .font(MemoraTypography.sectionHeading)
          .foregroundStyle(MemoraPalette.textPrimary)
          .accessibilityAddTraits(.isHeader)
        Spacer(minLength: 0)
        Text("\(decisions.count)件")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
      }
      VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
        ForEach(Array(decisions.enumerated()), id: \.offset) { _, decision in
          if let source = sources[decision]?.first {
            Button {
              InteractionFeedback.shared.send(.tap)
              openSource = source
            } label: {
              decisionRow(decision)
            }
            .buttonStyle(.plain)
            .accessibilityHint("元の記録を開きます")
          } else {
            decisionRow(decision)
          }
        }
      }
    }
  }

  private func decisionRow(_ decision: String) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
      Text("•")
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textPrimary)
      Text(decision)
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textPrimary)
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
      Spacer(minLength: 0)
    }
    .contentShape(Rectangle())
  }

  private func quoteCard(_ quote: RecapQuote) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
        Text("残しておきたい言葉")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
        Spacer(minLength: 0)
        if showsKeptBadge {
          Label("残しました", icon: .checkmark)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .transition(.opacity)
            .accessibilityLabel("残しました")
        }
      }

      Button(action: { keepQuote() }) {
        Text(quote.text)
          .font(MemoraTypography.sectionHeading)
          .foregroundStyle(MemoraPalette.textPrimary)
          .multilineTextAlignment(.leading)
          .fixedSize(horizontal: false, vertical: true)
          .overlay(alignment: .bottomLeading) {
            JournalKeepUnderline(progress: quoteProgress)
              .stroke(MemoraPalette.textPrimary, style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
              .frame(height: MemoraSpacing.sm)
              .offset(y: MemoraSpacing.xs)
              .accessibilityHidden(true)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel("残しておきたい言葉、\(quote.text)")
      .accessibilityValue(showsKeptBadge ? "残しました" : "未保存")
      .accessibilityHint("この言葉を残します")

      HStack(spacing: MemoraSpacing.sm) {
        PersonAvatar(name: quote.speaker, size: 26)
        Text("\(quote.speaker) · \(quote.timeText)")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
        Spacer(minLength: 0)
        if let meetingID = quote.meetingID {
          Button {
            InteractionFeedback.shared.send(.tap)
            openSource = JournalDecisionSource(
              meetingID: meetingID,
              title: quote.meetingTitle,
              statement: quote.text,
              timestamp: quote.timestamp
            )
          } label: {
            Image(icon: .play, size: 18)
              .foregroundStyle(MemoraPalette.textPrimary)
              .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
              .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .frame(height: 28)
          .accessibilityLabel("この言葉の録音を再生")
        }
      }
    }
    .padding(.horizontal, MemoraSpacing.lg)
    .padding(.vertical, MemoraSpacing.md)
    .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
  }

  private var selfQuestions: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      Text("自分に聞く")
        .font(MemoraTypography.sectionHeading)
        .foregroundStyle(MemoraPalette.textPrimary)
        .accessibilityAddTraits(.isHeader)
        .padding(.bottom, MemoraSpacing.xs)
      ForEach(JournalReflectionQuestion.all, id: \.self) { question in
        Button {
          InteractionFeedback.shared.send(.tap)
          writeQuestion = question
        } label: {
          HStack(spacing: MemoraSpacing.md) {
            Text(question)
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
              .multilineTextAlignment(.leading)
              .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Image(icon: .mic, size: 19)
              .foregroundStyle(MemoraPalette.textPrimary)
              .frame(width: 36, height: 36)
              .background(MemoraPalette.selection, in: Circle())
          }
          .padding(.horizontal, MemoraSpacing.lg)
          .frame(minHeight: 66)
          .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
          .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
        }
        .buttonStyle(MemoraRowButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("ひとことを残します")
      }
    }
  }

  private func keepQuote() {
    guard quoteProgress < 1 else { return }
    keepTask?.cancel()
    if reduceMotion {
      quoteProgress = 1
      showsKeptBadge = true
      InteractionFeedback.shared.send(.tap)
      return
    }
    withAnimation(reduceMotion ? nil : .easeOut(duration: 1.0)) {
      quoteProgress = 1
    }
    keepTask = Task { @MainActor in
      try? await Task.sleep(for: .seconds(1.0))
      guard !Task.isCancelled else { return }
      InteractionFeedback.shared.send(.tap)
      try? await Task.sleep(for: .seconds(0.25))
      guard !Task.isCancelled else { return }
      withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
        showsKeptBadge = true
      }
    }
  }

  private func bestQuote(meetings: [Meeting], now: Date) -> RecapQuote? {
    let dayMeetings = meetings.filter {
      calendar.isDate($0.createdAt, inSameDayAs: date)
        && $0.createdAt <= now
        && !SampleContent.isSample(meetingID: $0.id)
    }
    for meeting in dayMeetings {
      if let segment = quoteSegment(in: meeting) {
        let speaker = segment.speaker.trimmingCharacters(in: .whitespacesAndNewlines)
        let text = TranscriptReadability.cleaned(segment.text).split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard !text.isEmpty else { continue }
        return RecapQuote(
          text: JournalRecapWriter.excerpt(text, limit: 80),
          speaker: speaker.isEmpty ? meeting.displayTitle : speaker,
          timeText: MemoraFormat.duration(segment.timestamp),
          meetingID: meeting.id,
          meetingTitle: meeting.displayTitle,
          timestamp: segment.timestamp
        )
      }
      if let line = (meeting.decisions + meeting.keyPoints).first(where: {
        !JournalRecapWriter.excerpt($0).isEmpty
      }) {
        return RecapQuote(
          text: JournalRecapWriter.excerpt(line, limit: 80),
          speaker: meeting.displayTitle,
          timeText: JournalDayLinePlan.clock(meeting.createdAt),
          meetingID: meeting.id,
          meetingTitle: meeting.displayTitle,
          timestamp: nil
        )
      }
    }
    return nil
  }

  private func quoteSegment(in meeting: Meeting) -> TranscriptSegment? {
    let segments = meeting.transcript.filter {
      !JournalRecapWriter.excerpt(TranscriptReadability.cleaned($0.text)).isEmpty
    }
    return segments.first { segment in
      let count = TranscriptReadability.cleaned(segment.text).count
      return count >= 8 && count <= 80
    } ?? segments.first
  }

  private func shareText(recap: JournalDailyRecap) -> String {
    let shareRecap = JournalDailyRecap.build(
      date: date,
      meetings: model.meetings,
      tasks: model.ownTasks,
      entries: model.lifeLogEntries,
      spaces: model.spaces,
      people: model.people,
      events: calendarEvents
    )
    return [
      MemoraFormat.longDate(date),
      shareRecap.heading,
      shareRecap.narrative,
      shareRecap.context.metrics.joined(separator: " · "),
      shareRecap.context.decisions.isEmpty ? "" : "決まったこと\n" + shareRecap.context.decisions.joined(separator: "\n"),
      shareRecap.context.openQuestions.isEmpty ? "" : "引き継ぐ問い\n" + shareRecap.context.openQuestions.joined(separator: "\n"),
    ]
    .filter { !$0.isEmpty }
    .joined(separator: "\n\n")
  }

  @MainActor
  private func loadCalendarEvents() async {
    guard includeCalendar, CalendarService.access == .granted else {
      calendarEvents = []
      return
    }
    let loaded = await CalendarService.events(
      on: date,
      calendarIdentifiers: JournalDigest.calendarIdentifiers(selectedCalendarIDs)
    )
    guard !Task.isCancelled else { return }
    calendarEvents = loaded
  }
}

private struct RecapQuote {
  var text: String
  var speaker: String
  var timeText: String
  var meetingID: UUID?
  var meetingTitle: String
  var timestamp: TimeInterval?
}

private struct JournalKeepUnderline: Shape {
  var progress: CGFloat

  var animatableData: CGFloat {
    get { progress }
    set { progress = newValue }
  }

  func path(in rect: CGRect) -> Path {
    guard progress > 0 else { return Path() }
    var path = Path()
    let mid = rect.midY
    path.move(to: CGPoint(x: rect.minX, y: mid + 1))
    path.addCurve(
      to: CGPoint(x: rect.maxX, y: mid - 1),
      control1: CGPoint(x: rect.minX + rect.width * 0.3, y: mid + 3),
      control2: CGPoint(x: rect.minX + rect.width * 0.68, y: mid - 3)
    )
    path.addCurve(
      to: CGPoint(x: rect.maxX - 4, y: mid + 1.5),
      control1: CGPoint(x: rect.maxX - rect.width * 0.16, y: mid + 0.6),
      control2: CGPoint(x: rect.maxX - rect.width * 0.06, y: mid + 0.4)
    )
    return path.trimmedPath(from: 0, to: min(1, max(0, progress)))
  }
}
