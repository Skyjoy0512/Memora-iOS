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
  @State private var isCoverVisible = true
  @State private var openEntry: LifeLogEntry?
  @State private var healthLoader = HealthReviewService.makeLoader()
  @State private var healthRefreshID = 0
  @State private var savedDocument: MemoraDocument?
  @State private var saveError: String?
  @AppStorage(JournalPreferences.healthReviewKey) private var healthEnabled = false
  @State private var showsAdd = false
  @State private var writeQuestion: String?
  @State private var writeStart = JournalWriteSheet.Start.text
  @State private var openSource: JournalDecisionSource?
  @State private var quoteProgress: CGFloat = 0
  @State private var showsKeptBadge = false
  @State private var keepErrorMessage: String?
  @State private var keepTask: Task<Void, Never>?

  private let calendar = Calendar.current

  private var hiddenIDs: Set<String> { JournalPreferences.ids(from: hiddenIDsValue) }

  private var calendarKey: String {
    "\(calendar.startOfDay(for: date).timeIntervalSince1970)-\(includeCalendar)-\(selectedCalendarIDs)-\(calendarRefresh)"
  }

  var body: some View {
    let now = Date.now
    let visible = JournalDigest.visible(
      meetings: model.meetings,
      entries: model.lifeLogEntries,
      tasks: model.ownTasks,
      events: calendarEvents,
      includeRecordings: includeRecordings,
      includeCalendar: includeCalendar,
      includePhotos: includePhotos,
      hiddenIDs: hiddenIDs
    )
    let recap = JournalDailyRecap.build(
      date: date,
      meetings: visible.meetings,
      tasks: visible.tasks,
      entries: visible.entries,
      now: now,
      calendar: calendar,
      spaces: model.spaces,
      people: model.people,
      events: visible.events
    )
    let digest = JournalDigest.build(
      day: date,
      events: visible.events,
      entries: visible.entries,
      meetings: visible.meetings,
      tasks: visible.tasks,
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
      totalLength: 340,
      loop: 7.5,
      lineWidth: 2.5,
      nextFromHour: calendar.isDateInToday(date) ? JournalDayLinePlan.hour(now, calendar: calendar) : nil,
      minimumTalkShare: 0.10
    )
    let visibleMeetingIDs = Set(visible.meetings.map(\.id))
    let storedQuote = JournalPreferences.keptQuote(on: date, calendar: calendar).flatMap { quote in
      quote.meetingID.map(visibleMeetingIDs.contains) == true ? quote : nil
    }
    let quote: RecapQuote? = storedQuote.map { storedRecapQuote(from: $0) }
      ?? bestQuote(meetings: visible.meetings, now: now)
    let shareText = shareText(recap: recap)
    let decisionSources = Dictionary(grouping: recap.context.decisionSources, by: \.statement)
    let paragraph = JournalRecapWriter.recapParagraph(for: recap)
    let period = ReviewPeriod.day(date)
    let statistics = ReviewStatistics.build(period: period, meetings: visible.meetings,
                                            tasks: visible.tasks, entries: visible.entries)
    let answers = JournalReflectionQuestion.answers(in: visible.entries, on: date, calendar: calendar)
    let healthRequest = JournalHealthRequest(period: period, enabled: healthEnabled,
      teamID: model.currentTeamID, isActive: scenePhase == .active, isReviewPresented: false,
      refreshID: healthRefreshID)

    ScrollView {
      VStack(alignment: .leading, spacing: MemoraSpacing.xl) {
        VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
          VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
            Text(JournalPreferences.dayLabel(date, calendar: calendar))
              .font(MemoraTypography.metadata)
              .foregroundStyle(.memoraQuiet)
            Text(recap.heading)
              .memoraCalmTitle(34)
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
                segments: plan.segments.isEmpty ? [.init(kind: .quiet, length: 340)] : plan.segments,
                axis: .horizontal,
                lineWidth: 2.5,
                spots: plan.spots,
                showsLabel: true
              )
              .frame(maxWidth: .infinity)
              .allowsHitTesting(!plan.spots.isEmpty)
              HStack(spacing: MemoraSpacing.xs) {
                Text("8:00")
                Spacer(minLength: MemoraSpacing.xs)
                Text("12:00")
                Spacer(minLength: MemoraSpacing.xs)
                Text("16:00")
                Spacer(minLength: MemoraSpacing.xs)
                Text("20:00")
              }
              .font(MemoraTypography.caption)
              .foregroundStyle(.memoraQuiet)
              .lineLimit(1)
              .minimumScaleFactor(0.5)
              .frame(maxWidth: .infinity)
            }
          }
          .memoraEnter()
        }
        .padding(.horizontal, MemoraSpacing.xxl)
        .padding(.top, MemoraSpacing.xs)
        .padding(.bottom, MemoraSpacing.xl)
        .frame(maxWidth: .infinity, alignment: .leading)
        .memoraCover(.suna)
        .onGeometryChange(for: Bool.self) { proxy in
          proxy.frame(in: .global).maxY > WindowSafeArea.insets.top + 44
        } action: { _, visible in
          if isCoverVisible != visible { isCoverVisible = visible }
        }
        // The cover reaches both edges of the screen.
        .padding(.horizontal, -MemoraSpacing.screen)

        if !paragraph.isEmpty, !recap.items.isEmpty || recap.isFuture {
          Text(paragraph)
            .font(MemoraTypography.readingBody)
            .foregroundStyle(MemoraPalette.textPrimary)
            .lineSpacing(MemoraTypography.readingLineSpacing)
            .fixedSize(horizontal: false, vertical: true)
            .memoraEnter()
        }

        if statistics.meetingCount + statistics.completedTaskCount > 0 {
          JournalDayNumbers(statistics: statistics)
            .memoraEnter()
        }

        if !recap.context.decisions.isEmpty {
          decisionSection(recap.context.decisions, sources: decisionSources)
            .memoraEnter()
        }

        if let quote {
          quoteCard(quote, isKept: storedQuote != nil)
            .memoraEnter()
        }

        selfQuestions(answers)
          .memoraEnter()

        if healthEnabled, model.currentTeamID == nil {
          HealthReviewStatusView(loader: healthLoader, period: period) { healthRefreshID += 1 }
            .padding(MemoraSpacing.lg)
            .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
            .memoraEnter()
        }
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
    .safeAreaInset(edge: .top, spacing: 0) {
      topBar(shareText: shareText, statistics: statistics)
        .modifier(MemoraHandBarSurface(tone: isCoverVisible ? .suna : nil))
    }
    .toolbar(.hidden, for: .navigationBar)
    .memoraScreenEntrance()
    .onAppear {
      if storedQuote != nil {
        quoteProgress = 1
        showsKeptBadge = true
      } else {
        quoteProgress = 0
        showsKeptBadge = false
      }
    }
    .task(id: calendarKey) {
      await loadCalendarEvents()
    }
    .onChange(of: scenePhase) { _, phase in
      if phase == .active { calendarRefresh += 1 }
    }
    .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged)) { _ in
      calendarRefresh += 1
    }
    .modifier(JournalRecapDetails(period: period, healthRequest: healthRequest, healthLoader: healthLoader,
                                  openEntry: $openEntry, savedDocument: $savedDocument, saveError: $saveError))
    .sheet(isPresented: $showsAdd) {
      LifeLogCreationSheet(date: date)
    }
    .sheet(isPresented: Binding(get: { writeQuestion != nil }, set: { if !$0 { writeQuestion = nil } })) {
      if let writeQuestion {
        JournalWriteSheet(date: date, question: writeQuestion, start: writeStart)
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
      healthLoader.clear()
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

  private func topBar(shareText: String, statistics: ReviewStatistics) -> some View {
    ZStack {
      HStack(spacing: MemoraSpacing.sm) {
        Button {
          InteractionFeedback.shared.send(.tap)
          dismiss()
        } label: {
          ToolbarIconGlyph(icon: .chevronLeft)
            .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("戻る")
        .memoraGlass(in: Circle(), interactive: true, backed: false)
        Spacer(minLength: MemoraSpacing.touchTarget)
        HStack(spacing: MemoraSpacing.sm) {
          ShareLink(item: shareText) {
            ToolbarIconGlyph(icon: .squareAndArrowUp)
              .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
              .contentShape(Circle())
          }
          .buttonStyle(.plain)
          .accessibilityLabel("共有")
          .memoraGlass(in: Circle(), interactive: true, backed: false)
          Menu {
            if model.currentTeamID == nil {
              Button("文書に残す", icon: .docText) {
                InteractionFeedback.shared.send(.tap)
                saveDocument(statistics)
              }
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
            ToolbarIconGlyph(icon: .ellipsis)
              .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
              .contentShape(Circle())
          }
          .buttonStyle(.plain)
          .accessibilityLabel("その他")
          .memoraGlass(in: Circle(), interactive: true, backed: false)
        }
      }
    }
    .padding(.horizontal, MemoraSpacing.lg)
    .frame(minHeight: MemoraSpacing.touchTarget)
    .padding(.bottom, MemoraSpacing.xs)
  }

  private func quoteCard(_ quote: RecapQuote, isKept: Bool) -> some View {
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

      Button(action: { keepQuote(quote, isKept: isKept) }) {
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
      .accessibilityHint(isKept ? "残すのを外します" : "この言葉を残します")

      HStack(spacing: MemoraSpacing.sm) {
        if let speaker = quote.speaker.flatMap({ JournalDigest.realSpeakerName($0) }) {
          PersonAvatar(name: speaker, size: 26, photoData: model.people.first { $0.name == speaker }?.photoData)
        }
        Text(quoteAttribution(quote))
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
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
      if let keepErrorMessage {
        Text(keepErrorMessage)
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
      }
    }
    .padding(.horizontal, MemoraSpacing.lg)
    .padding(.vertical, MemoraSpacing.md)
    .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
  }

  private func saveDocument(_ statistics: ReviewStatistics) {
    let document = MemoraDocument(
      title: "ふりかえり \(statistics.period.label)",
      kind: .document,
      markdown: statistics.markdown(includesLocation: false) + "\n\n## 自分のふりかえり\n\n## 次に続けたいこと\n"
    )
    if model.addDocument(document) {
      savedDocument = document
    } else {
      saveError = "保存先を確認して、もう一度お試しください。"
    }
  }

  private func selfQuestions(_ answers: [String: LifeLogEntry]) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      HStack(alignment: .firstTextBaseline) {
        Text("自分に聞く")
          .font(MemoraTypography.sectionHeading)
          .foregroundStyle(MemoraPalette.textPrimary)
          .accessibilityAddTraits(.isHeader)
        Spacer(minLength: MemoraSpacing.sm)
        if !answers.isEmpty {
          Text("\(answers.count) / \(JournalReflectionQuestion.all.count)")
            .font(MemoraTypography.metadata.monospacedDigit())
            .foregroundStyle(MemoraPalette.textSecondary)
        }
      }
      .padding(.bottom, MemoraSpacing.xs)
      ForEach(JournalReflectionQuestion.all, id: \.self) { question in
        if let answer = answers[question] {
          answeredQuestion(question, answer: answer)
        } else {
        Button {
          InteractionFeedback.shared.send(.tap)
          writeStart = .text
          writeQuestion = question
        } label: {
          HStack(spacing: MemoraSpacing.md) {
            Text(question)
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
              .multilineTextAlignment(.leading)
              .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: MemoraSpacing.touchTarget)
          }
          .padding(.horizontal, MemoraSpacing.lg)
          .frame(minHeight: 66)
          .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
          .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
        }
        .buttonStyle(MemoraRowButtonStyle())
        .accessibilityHint("文字で答えます")
        // The row writes; its microphone speaks.
        .overlay(alignment: .trailing) {
          Button {
            InteractionFeedback.shared.send(.tap)
            writeStart = .voice
            writeQuestion = question
          } label: {
            Image(icon: .mic, size: 19)
              .foregroundStyle(MemoraPalette.textPrimary)
              .frame(width: 36, height: 36)
              .background(MemoraPalette.selection, in: Circle())
              .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
              .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .accessibilityLabel("声で答える、\(question)")
          .padding(.trailing, MemoraSpacing.md)
        }
        }
      }
    }
  }

  /// The answer takes the question's place, on the person's own sand colour.
  private func answeredQuestion(_ question: String, answer: LifeLogEntry) -> some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      openEntry = answer
    } label: {
      VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
        Text(question)
          .font(MemoraTypography.metadata)
          .foregroundStyle(.memoraQuiet)
        Text(answer.title)
          .font(MemoraTypography.body)
          .fixedSize(horizontal: false, vertical: true)
      }
      .multilineTextAlignment(.leading)
      .padding(.horizontal, MemoraSpacing.lg)
      .padding(.vertical, MemoraSpacing.md)
      .frame(maxWidth: .infinity, minHeight: 66, alignment: .leading)
      .memoraTone(.suna)
      .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    }
    .buttonStyle(MemoraRowButtonStyle())
    .clipShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    .accessibilityElement(children: .combine)
    .accessibilityHint("書いた答えを開きます")
  }

  private func quoteAttribution(_ quote: RecapQuote) -> String {
    let time = quote.timeText
    let name: String? = {
      if let speaker = quote.speaker?.trimmingCharacters(in: .whitespacesAndNewlines), !speaker.isEmpty {
        return speaker
      }
      if let source = quote.sourceTitle?.trimmingCharacters(in: .whitespacesAndNewlines), !source.isEmpty {
        return source
      }
      return nil
    }()
    guard let name else { return time }
    return time.isEmpty ? name : "\(name) · \(time)"
  }

  private func keepQuote(_ quote: RecapQuote, isKept: Bool) {
    keepErrorMessage = nil
    if isKept {
      guard JournalPreferences.removeKeptQuote(on: date, calendar: calendar) else {
        keepErrorMessage = "外せませんでした。この言葉はまだ残っています。もう一度お試しください。"
        return
      }
      keepTask?.cancel()
      quoteProgress = 0
      showsKeptBadge = false
      InteractionFeedback.shared.send(.tap)
      return
    }
    let stored = JournalKeptQuote(meetingID: quote.meetingID, timestamp: quote.timestamp, text: quote.text)
    guard JournalPreferences.keepQuote(stored, on: date, calendar: calendar) else {
      keepErrorMessage = "残せませんでした。この言葉はまだ残っていません。もう一度お試しください。"
      return
    }
    guard quoteProgress < 1 || !showsKeptBadge else { return }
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

  private func storedRecapQuote(from stored: JournalKeptQuote) -> RecapQuote {
    let meeting = stored.meetingID.flatMap { model.meeting(id: $0) }
    let meetingTitle = meeting?.displayTitle ?? ""
    if let meeting, let timestamp = stored.timestamp {
      let speaker = nearestSegment(in: meeting, to: timestamp)?.speaker
        .trimmingCharacters(in: .whitespacesAndNewlines)
      return RecapQuote(
        text: stored.text,
        speaker: speaker?.isEmpty == false ? speaker : nil,
        sourceTitle: meetingTitle,
        timeText: MemoraFormat.duration(timestamp),
        meetingID: stored.meetingID,
        meetingTitle: meetingTitle,
        timestamp: timestamp
      )
    }
    if let meeting {
      return RecapQuote(
        text: stored.text,
        speaker: nil,
        sourceTitle: meetingTitle,
        timeText: JournalDayLinePlan.clock(meeting.createdAt),
        meetingID: stored.meetingID,
        meetingTitle: meetingTitle,
        timestamp: stored.timestamp
      )
    }
    return RecapQuote(
      text: stored.text,
      speaker: nil,
      sourceTitle: nil,
      timeText: stored.timestamp.map { MemoraFormat.duration($0) } ?? "",
      meetingID: stored.meetingID,
      meetingTitle: meetingTitle,
      timestamp: stored.timestamp
    )
  }

  private func nearestSegment(in meeting: Meeting, to timestamp: TimeInterval) -> TranscriptSegment? {
    let segments = meeting.transcript.sorted { $0.timestamp < $1.timestamp }
    guard !segments.isEmpty else { return nil }
    for (index, segment) in segments.enumerated() {
      let end = segment.endTime
        ?? (index + 1 < segments.count ? segments[index + 1].timestamp : segment.timestamp + 30)
      if timestamp >= segment.timestamp && timestamp <= end { return segment }
    }
    return segments.min { abs($0.timestamp - timestamp) < abs($1.timestamp - timestamp) }
  }

  private func bestQuote(meetings: [Meeting], now: Date) -> RecapQuote? {
    let dayMeetings = meetings.filter {
      calendar.isDate($0.createdAt, inSameDayAs: date)
        && $0.createdAt <= now
        && !SampleContent.isSample(meetingID: $0.id)
    }
    for meeting in dayMeetings {
      if let quote = markedQuote(in: meeting) { return quote }
    }
    for meeting in dayMeetings {
      if let line = meeting.decisions.first(where: { !JournalRecapWriter.excerpt($0).isEmpty }) {
        return RecapQuote(
          text: JournalRecapWriter.excerpt(line, limit: 80),
          speaker: nil,
          sourceTitle: meeting.displayTitle,
          timeText: JournalDayLinePlan.clock(meeting.createdAt),
          meetingID: meeting.id,
          meetingTitle: meeting.displayTitle,
          timestamp: nil
        )
      }
    }
    for meeting in dayMeetings {
      if let line = meeting.keyPoints.first(where: { !JournalRecapWriter.excerpt($0).isEmpty }) {
        return RecapQuote(
          text: JournalRecapWriter.excerpt(line, limit: 80),
          speaker: nil,
          sourceTitle: meeting.displayTitle,
          timeText: JournalDayLinePlan.clock(meeting.createdAt),
          meetingID: meeting.id,
          meetingTitle: meeting.displayTitle,
          timestamp: nil
        )
      }
    }
    return nil
  }

  private func markedQuote(in meeting: Meeting) -> RecapQuote? {
    let usable = meeting.transcript.compactMap { segment -> (SegmentText, String)? in
      let text = TranscriptReadability.cleaned(segment.text)
        .split(whereSeparator: \.isWhitespace).joined(separator: " ")
      guard !text.isEmpty else { return nil }
      return (SegmentText(segment: segment), JournalRecapWriter.excerpt(text, limit: 80))
    }
    guard !usable.isEmpty else { return nil }
    let sorted = usable.sorted { lhs, rhs in lhs.0.segment.timestamp < rhs.0.segment.timestamp }
    for marker in meeting.recordingMarkers.sorted(by: { $0.timestamp < $1.timestamp }) {
      var chosen: (SegmentText, String)?
      for (index, entry) in sorted.enumerated() {
        let segment = entry.0.segment
        let end = segment.endTime
          ?? (index + 1 < sorted.count ? sorted[index + 1].0.segment.timestamp : segment.timestamp + 30)
        if marker.timestamp >= segment.timestamp && marker.timestamp <= end {
          chosen = entry
          break
        }
      }
      if chosen == nil {
        chosen = sorted.min {
          abs($0.0.segment.timestamp - marker.timestamp) < abs($1.0.segment.timestamp - marker.timestamp)
        }
      }
      guard let chosen else { continue }
      let segment = chosen.0.segment
      let speaker = segment.speaker.trimmingCharacters(in: .whitespacesAndNewlines)
      return RecapQuote(
        text: chosen.1,
        speaker: speaker.isEmpty ? nil : speaker,
        sourceTitle: meeting.displayTitle,
        timeText: MemoraFormat.duration(segment.timestamp),
        meetingID: meeting.id,
        meetingTitle: meeting.displayTitle,
        timestamp: segment.timestamp
      )
    }
    return nil
  }

  private func shareText(recap: JournalDailyRecap) -> String {
    return [
      MemoraFormat.longDate(date),
      recap.heading,
      recap.narrative,
      recap.context.metrics.joined(separator: " · "),
      recap.context.decisions.isEmpty ? "" : "決まったこと\n" + recap.context.decisions.joined(separator: "\n"),
      recap.context.openQuestions.isEmpty ? "" : "引き継ぐ問い\n" + recap.context.openQuestions.joined(separator: "\n"),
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

/// Sheets and loading of the recap, kept apart so its body stays quick to check.
private struct JournalRecapDetails: ViewModifier {
  var period: ReviewPeriod
  var healthRequest: JournalHealthRequest
  var healthLoader: HealthReviewLoader
  @Binding var openEntry: LifeLogEntry?
  @Binding var savedDocument: MemoraDocument?
  @Binding var saveError: String?

  func body(content: Content) -> some View {
    content
      .task(id: healthRequest) {
        guard healthRequest.canRead else { healthLoader.clear(); return }
        await healthLoader.load(period, requestsAccess: true)
      }
      .sheet(item: $openEntry) { entry in
        LifeLogEntryDetailView(entryID: entry.id)
      }
      .sheet(item: $savedDocument) { document in
        NavigationStack {
          DocumentDetailView(documentID: document.id, showsCloseButton: true)
        }
      }
      .alert("保存できませんでした", isPresented: Binding(get: { saveError != nil }, set: { if !$0 { saveError = nil } })) {
        Button("閉じる", role: .cancel) { saveError = nil }
      } message: {
        Text(saveError ?? "")
      }
  }
}

private struct RecapQuote {
  var text: String
  var speaker: String?
  var sourceTitle: String?
  var timeText: String
  var meetingID: UUID?
  var meetingTitle: String
  var timestamp: TimeInterval?
}

private struct SegmentText: Equatable {
  var segment: TranscriptSegment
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
