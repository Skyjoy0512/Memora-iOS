import SwiftUI

/// What the records hold about one person: when you last met, what they took
/// on, what was decided together, and the meetings and journal entries.
struct PersonDetailView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.dynamicTypeSize) private var typeSize
  var personID: UUID
  @State private var isEditing = false
  @State private var isPrivacyPresented = false
  @State private var isFacePickerPresented = false
  @State private var editingTask: MemoraTask?
  @State private var selectedJournal: LifeLogEntry?
  @State private var isOverviewExpanded = false
  /// Counted once for the notes on screen, not on every redraw.
  @State private var page: PersonPage?
  @State private var selectedTopic: PersonPage.Topic?
  @State private var selectedNotes: Set<UUID>?
  @State private var openRow: UUID?
  @State private var isEditingMemo = false
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    let memory = model.personMemory(of: personID)
    Group {
      if let memory {
        content(memory)
      } else {
        ZStack {
          MemoraPalette.background.ignoresSafeArea()
          MemoraEmptyState(
            illustration: .gone,
            title: "人物が見つかりません",
            message: "削除された可能性があります。"
          )
        }
      }
    }
    .navigationBarTitleDisplayMode(.inline)
    .toolbar(.hidden, for: .navigationBar)
    .safeAreaInset(edge: .top, spacing: 0) {
      topBar(memory)
    }
  }

  private func content(_ memory: PersonMemory) -> some View {
    let page = page ?? PersonPage(topics: [])
    return ZStack {
      MemoraPalette.background.ignoresSafeArea()
      ScrollView {
        VStack(alignment: .leading, spacing: MemoraSpacing.xl) {
          header(memory)
          if let overview = page.overview ?? (self.page == nil ? nil : fallbackOverview(memory)) {
            section("概要") { overviewCard(overview, memory: memory) }
          }
          let promises = model.openPromises(memory)
          if !promises.isEmpty || !page.questions.isEmpty {
            section("二人の間で残っていること") {
              PersonBetweenCard(person: memory.person, tasks: promises, questions: page.questions) { editingTask = $0 }
            }
          }
          if !page.often.isEmpty {
            section("よく話すこと") {
              PersonTopicTiles(topics: page.often) { selectedTopic = $0 }
            }
          }
          if !page.valued.isEmpty {
            section("大事にしていること", note: "本人が何度も話したこと") { valued(page.valued) }
          }
          memoSection(memory)
          section("一緒に出たノート") { notes(memory.meetings) }
          PersonSupplementarySections(memory: memory,
            editTask: { editingTask = $0 }, openJournal: { selectedJournal = $0 })
        }
        .padding(.horizontal, MemoraSpacing.screen)
        .padding(.top, MemoraSpacing.sm)
        .padding(.bottom, model.bottomContentClearance)
        .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
        .frame(maxWidth: .infinity)
      }
      .tracksRootTabScroll()
    }
    .memoraScreenEntrance()
    .noteSelection($selectedNotes)
    .onChange(of: model.personPageKey(memory), initial: true) { _, _ in self.page = model.personPage(memory) }
    .sheet(item: $selectedTopic) { PersonTopicSheet(person: memory.person, topic: $0) }
    .sheet(isPresented: $isEditing) {
      PersonEditSheet(personID: memory.person.id)
    }
    .sheet(isPresented: $isFacePickerPresented) {
      PersonFacePickerSheet(person: memory.person)
    }
    .sheet(isPresented: $isPrivacyPresented) {
      RecordPrivacySettingsView(target: .person(personID))
    }
    .sheet(item: $editingTask) { task in
      TaskEditView(task: task)
    }
    .sheet(item: $selectedJournal) { entry in
      LifeLogEntryDetailView(entryID: entry.id)
    }
  }

  private func topBar(_ memory: PersonMemory?) -> some View {
    HStack(spacing: MemoraSpacing.sm) {
      Button {
        InteractionFeedback.shared.send(.tap)
        dismiss()
      } label: {
        Image(icon: .chevronLeft, size: MemoraIconMetrics.glyph)
          .foregroundStyle(MemoraPalette.textPrimary)
          .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
          .contentShape(Circle())
          .memoraGlass(in: Circle(), interactive: true, backed: false)
      }
      .buttonStyle(.plain)
      .accessibilityLabel("戻る")
      Spacer(minLength: 0)
      if let memory {
        Menu {
          Button("この人物についてMemoraに聞く", icon: .sparkles) { askAgent(about: memory.person) }
          Button("編集", icon: .pencil) { isEditing = true }
          Button("プライバシーと外部送信", icon: .lockShield) { isPrivacyPresented = true }
        } label: {
          Image(icon: .ellipsis, size: MemoraIconMetrics.glyph)
            .foregroundStyle(MemoraPalette.textPrimary)
            .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
            .contentShape(Circle())
            .memoraGlass(in: Circle(), interactive: true, backed: false)
        }
        .accessibilityLabel("その他")
      }
    }
    .padding(.horizontal, MemoraSpacing.lg)
    .padding(.bottom, MemoraSpacing.xs)
    .background(MemoraPalette.background)
  }

  private func memoSection(_ memory: PersonMemory) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      Text("自分のメモ")
        .font(MemoraTypography.secondary.weight(.semibold))
        .foregroundStyle(MemoraPalette.textPrimary)
        .accessibilityAddTraits(.isHeader)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .trailing) {
          if isEditingMemo {
            Button("完了") { isEditingMemo = false }
              .font(MemoraTypography.secondary.weight(.semibold))
              .foregroundStyle(MemoraPalette.textPrimary)
              .frame(minWidth: MemoraSpacing.touchTarget, minHeight: MemoraSpacing.touchTarget, alignment: .trailing)
              .accessibilityIdentifier("person.memo.done")
          }
        }
      PersonMemoCard(person: memory.person, isEditing: $isEditingMemo)
    }
    .memoraEnter()
  }

  private func section<Content: View>(_ title: String, note: String? = nil,
                                      @ViewBuilder content: () -> Content) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
        Text(title)
          .font(MemoraTypography.secondary.weight(.semibold))
          .foregroundStyle(MemoraPalette.textPrimary)
          .accessibilityAddTraits(.isHeader)
        if let note {
          Text(note)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
      }
      content()
    }
    .memoraEnter()
  }

  /// Notes from before subjects were kept still have their latest summary.
  private func fallbackOverview(_ memory: PersonMemory) -> PersonPage.Overview? {
    memory.conversationSummary.latestSubstantiveTopic.map { PersonPage.Overview(text: $0.summary, sourceIDs: [$0.id]) }
  }

  private func overviewCard(_ overview: PersonPage.Overview, memory: PersonMemory) -> some View {
    let sources = overview.sourceIDs.compactMap { id in memory.meetings.first { $0.id == id } }
    let origin = "\(sources.count)件のノートから"
    return VStack(alignment: .leading, spacing: 0) {
      Button {
        InteractionFeedback.shared.send(.selection)
        withAnimation(reduceMotion ? nil : MemoraMotion.control) { isOverviewExpanded.toggle() }
      } label: {
        VStack(alignment: .leading, spacing: MemoraSpacing.md) {
          Text(overview.text)
            .font(MemoraTypography.readingBody)
            .lineSpacing(MemoraTypography.readingLineSpacing)
            .foregroundStyle(MemoraPalette.textPrimary)
            .multilineTextAlignment(.leading)
            .lineLimit(isOverviewExpanded ? nil : 5)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
          HStack(spacing: MemoraSpacing.sm) {
            Text(isOverviewExpanded ? "もとになったノート" : origin)
              .font(MemoraTypography.metadata)
            Spacer(minLength: 0)
            Image(icon: .chevronDown, size: 14)
              .rotationEffect(.degrees(isOverviewExpanded ? 180 : 0))
          }
          .foregroundStyle(MemoraPalette.listSecondary)
        }
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel("\(overview.text)、\(isOverviewExpanded ? "もとになったノート" : origin)")
      .accessibilityHint(isOverviewExpanded ? "概要を閉じます" : "もとになったノートを表示します")

      if isOverviewExpanded {
        VStack(alignment: .leading, spacing: 0) {
          ForEach(sources) { source in
            MemoraRowDivider()
            NavigationLink(value: LibraryRoute.meeting(source.id)) {
              HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
                Text(source.displayTitle)
                  .font(MemoraTypography.body)
                  .foregroundStyle(MemoraPalette.textPrimary)
                  .lineLimit(2)
                  .multilineTextAlignment(.leading)
                Text(MinutesDateFormat.relativeOrShortDateTime(source.createdAt))
                  .font(MemoraTypography.metadata)
                  .foregroundStyle(MemoraPalette.listSecondary)
                  .lineLimit(1)
                Spacer(minLength: 0)
                MemoraDisclosureArrow()
                  .foregroundStyle(MemoraPalette.listSecondary)
              }
              .frame(minHeight: MemoraSpacing.rowMinHeight)
              .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .navigationLinkIndicatorVisibility(.hidden)
          }
        }
        .padding(.top, MemoraSpacing.md)
        .transition(.opacity)
      }
    }
    .padding(MemoraSpacing.lg)
    .memoraCard()
  }

  /// Their own words stand under each subject, so nobody has to trust a label.
  private func valued(_ topics: [PersonPage.Topic]) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      ForEach(Array(topics.enumerated()), id: \.element.id) { index, topic in
        if index > 0 { MemoraRowDivider() }
        Button {
          InteractionFeedback.shared.send(.tap)
          selectedTopic = topic
        } label: {
          VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
            HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
              Text(topic.name)
                .font(MemoraTypography.rowTitle)
                .foregroundStyle(MemoraPalette.textPrimary)
              Spacer(minLength: 0)
              Text("\(topic.quotes.count)回")
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
            }
            if let quote = topic.quotes.first {
              Text("「\(quote.text)」")
                .font(MemoraTypography.readingBody)
                .foregroundStyle(MemoraPalette.textPrimary)
                .lineLimit(3)
              Text("\(MinutesDateFormat.shortDate(quote.date)) \(quote.meetingTitle)")
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
            }
          }
          .multilineTextAlignment(.leading)
          .padding(.vertical, MemoraSpacing.md)
          .frame(maxWidth: .infinity, alignment: .leading)
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("person.valued.\(topic.key)")
      }
    }
    .padding(.horizontal, MemoraSpacing.lg)
    .memoraCard()
  }

  @ViewBuilder
  private func notes(_ meetings: [Meeting]) -> some View {
    if meetings.isEmpty {
      MemoraEmptyNote("一緒に出たノートはありません。ノートを開いて参加者に追加できます。")
    } else {
      LazyVStack(spacing: 0) {
        ForEach(Array(meetings.enumerated()), id: \.element.id) { index, meeting in
          NoteSwipeRow(meeting: meeting, selected: $selectedNotes, openRow: $openRow,
                       surface: MemoraPalette.card, inset: MemoraSpacing.lg) { model.push(.meeting(meeting.id)) }
          if index < meetings.count - 1 {
            MemoraRowDivider().padding(.horizontal, MemoraSpacing.lg)
          }
        }
      }
      .memoraCard()
      .clipShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    }
  }

  /// People stay on white, so a person is never mistaken for a folder.
  private func header(_ memory: PersonMemory) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      Text(memory.person.name)
        .memoraCalmTitle(32)
        .foregroundStyle(MemoraPalette.textPrimary)
        .memoraTitleReveal()
        .accessibilityAddTraits(.isHeader)
      if let note = memory.person.note, !note.isEmpty {
        Text(note)
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textSecondary)
      }
      HStack(alignment: .bottom, spacing: MemoraSpacing.md) {
        Button {
          InteractionFeedback.shared.send(.tap)
          isFacePickerPresented = true
        } label: {
          PersonAvatar(name: memory.person.name, size: 84, photoData: memory.person.photoData, isIdle: true)
            .contentShape(Circle())
            .memoraNod()
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(memory.person.name)の顔を選ぶ")
        Spacer(minLength: 0)
        Text(headerCaption(memory).replacingOccurrences(of: " · ", with: "\n"))
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .multilineTextAlignment(.trailing)
          .accessibilityLabel(headerCaption(memory))
      }
      .padding(.top, MemoraSpacing.lg)
    }
    .fixedSize(horizontal: false, vertical: true)
    .padding(MemoraSpacing.xl)
    .frame(maxWidth: .infinity, alignment: .leading)
    .memoraCard()
    .accessibilityElement(children: .contain)
    .memoraEnter()
  }

  private func headerCaption(_ memory: PersonMemory) -> String {
    guard let date = memory.lastMet else {
      return "ノート\(memory.meetings.count)件"
    }
    return "ノート\(memory.meetings.count)件 · 最新 \(MemoraFormat.dueDate(date))"
  }

  private func meetingMeta(_ meeting: Meeting) -> String {
    var parts = [MemoraFormat.dueDate(meeting.createdAt) + " " + MemoraFormat.meetingTime(meeting.createdAt)]
    if meeting.duration > 0 { parts.append(MemoraFormat.durationLabel(meeting.duration)) }
    return parts.joined(separator: " · ")
  }

  /// Hands the question to the agent, which can read the person's records.
  private func askAgent(about person: Person) {
    model.selectedTab = .askAI
    model.beginPersonConversation(person.id)
  }
}
