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
    let summary = memory.conversationSummary
    return ZStack {
      MemoraPalette.background.ignoresSafeArea()
      ScrollView {
        VStack(alignment: .leading, spacing: MemoraSpacing.xl) {
          header(memory)
          if let latest = summary.latestSubstantiveTopic {
            VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
              Text("概要")
                .font(MemoraTypography.secondary.weight(.semibold))
                .foregroundStyle(MemoraPalette.textPrimary)
                .accessibilityAddTraits(.isHeader)
                .memoraEnter()
              overviewCard(latest, memory: memory)
                .memoraEnter()
            }
          }
          VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
            Text("一緒に出たノート")
              .font(MemoraTypography.secondary.weight(.semibold))
              .foregroundStyle(MemoraPalette.textPrimary)
              .accessibilityAddTraits(.isHeader)
              .memoraEnter()
            if memory.meetings.isEmpty {
              MemoraEmptyNote("一緒に出たノートはありません。記録を開いて参加者に追加できます。")
            } else {
              VStack(spacing: 0) {
                ForEach(Array(memory.meetings.enumerated()), id: \.element.id) { index, meeting in
                  let folder = meeting.spaceID.flatMap { model.space(id: $0) }
                  NavigationLink(value: LibraryRoute.meeting(meeting.id)) {
                    NoteListRow(
                      meeting: meeting,
                      folderName: folder?.name,
                      folderTone: model.tone(forFolder: folder?.id)
                    )
                    .padding(.horizontal, MemoraSpacing.lg)
                    .contentShape(Rectangle())
                  }
                  .buttonStyle(.plain)
                  .navigationLinkIndicatorVisibility(.hidden)
                  .memoraEnter()
                  if index < memory.meetings.count - 1 {
                    MemoraRowDivider().padding(.horizontal, MemoraSpacing.lg)
                  }
                }
              }
              .background(MemoraPalette.card,
                          in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
            }
          }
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

  private func overviewCard(_ topic: PersonConversationSummary.Topic,
                            memory: PersonMemory) -> some View {
    let source = memory.meetings.first { $0.id == topic.id } ?? memory.meetings.first
    return VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      Button {
        InteractionFeedback.shared.send(.selection)
        withAnimation(reduceMotion ? nil : MemoraMotion.control) {
          isOverviewExpanded.toggle()
        }
      } label: {
        VStack(alignment: .leading, spacing: MemoraSpacing.md) {
          Text(topic.summary)
            .font(MemoraTypography.readingBody)
            .foregroundStyle(MemoraPalette.textPrimary)
            .multilineTextAlignment(.leading)
            .lineLimit(isOverviewExpanded ? nil : 4)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
          HStack(spacing: MemoraSpacing.sm) {
            Text(isOverviewExpanded ? "もとになったノート" : "直近のノートから")
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.listSecondary)
            Spacer(minLength: 0)
            if !isOverviewExpanded {
              Image(icon: .chevronDown, size: 14)
                .foregroundStyle(MemoraPalette.listSecondary)
            }
          }
          .contentShape(Rectangle())
        }
        .padding(MemoraSpacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(MemoraPalette.card,
                    in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
      }
      .buttonStyle(.plain)
      .accessibilityLabel("\(topic.summary)、\(isOverviewExpanded ? "もとになったノート" : "直近のノートから")")
      .accessibilityHint(isOverviewExpanded ? "概要を閉じます" : "もとになったノートを表示します")

      if isOverviewExpanded, let source {
        VStack(alignment: .leading, spacing: 0) {
          NavigationLink(value: LibraryRoute.meeting(source.id)) {
            HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
              Text(source.displayTitle)
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textPrimary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
              Spacer(minLength: MemoraSpacing.sm)
              Text(MinutesDateFormat.relativeOrShortDateTime(source.createdAt))
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.listSecondary)
                .lineLimit(1)
              MemoraDisclosureArrow()
                .foregroundStyle(MemoraPalette.listSecondary)
            }
            .padding(.horizontal, MemoraSpacing.lg)
            .frame(minHeight: 52)
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .navigationLinkIndicatorVisibility(.hidden)
        }
        .background(MemoraPalette.card,
                    in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
        .transition(.opacity)
      }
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
