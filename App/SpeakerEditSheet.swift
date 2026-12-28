import SwiftUI

/// Corrects one speaker name, either for the line that was tapped or for every
/// line that shares the speaker. Registered people can be picked by name, which
/// also tags them on the recording.
struct SpeakerEditSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  var meetingID: UUID
  var segment: TranscriptSegment
  var onSaved: ((String, String) -> Void)?
  @State private var name: String
  @State private var appliesToAllSegments = true
  /// The registered person chosen by name, added to the recording only when the
  /// change is saved, so cancelling leaves the participants as they were.
  @State private var selectedPersonID: UUID?
  @State private var isSaving = false
  @State private var isEnteringName = false
  @FocusState private var isNameFocused: Bool

  init(meetingID: UUID, segment: TranscriptSegment, onSaved: ((String, String) -> Void)? = nil) {
    self.meetingID = meetingID
    self.segment = segment
    self.onSaved = onSaved
    _name = State(initialValue: segment.speaker)
    _appliesToAllSegments = State(initialValue: segment.speakerID != nil || segment.speakerIsCertain)
  }

  private var trimmedName: String {
    name.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private var canGroup: Bool {
    segment.speakerID != nil || segment.speakerIsCertain
  }

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          quoteCard
            .memoraEnter()

          Text("この発言をした人")
            .font(MemoraTypography.secondary.weight(.semibold))
            .foregroundStyle(MemoraPalette.textPrimary)
            .padding(.horizontal, MemoraSpacing.xs)
            .padding(.top, MemoraSpacing.xxl)
            .accessibilityAddTraits(.isHeader)

          peopleCard
            .padding(.top, MemoraSpacing.md)
            .memoraEnter()

          allSegmentsCard
            .padding(.top, MemoraSpacing.lg)
            .memoraEnter()

          VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
            if appliesToAllSegments {
              Text(changeSummary)
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("speaker.changeCount")
            } else {
              Text("この発言の話者名だけを修正します。話者分離が曖昧な箇所は「？」で示します。")
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            }
            Text("手動のラベル変更です。声の特徴は登録・更新しません。")
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
              .fixedSize(horizontal: false, vertical: true)
          }
          .padding(.horizontal, MemoraSpacing.xs)
          .padding(.top, MemoraSpacing.lg)
        }
        .padding(.horizontal, MemoraSpacing.lg)
        .padding(.top, MemoraSpacing.sm)
        .padding(.bottom, MemoraSpacing.section)
      }
      .background(MemoraPalette.background)
      .scrollBounceBehavior(.basedOnSize)
      .navigationTitle("話者を直す")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("やめる", icon: .xmark) { dismiss() }
        }
        ToolbarActionItem(usesSystemBackground: false, placement: .confirmationAction) {
          MinutesConfirmButton("保存") { save() }
            .disabled(isSaving || trimmedName.isEmpty)
        }
      }
      .disabled(isSaving)
      .onAppear {
        if !startsWithKnownName { isEnteringName = true }
      }
    }
    .memoraScreenEntrance()
    .memoraSheet(MemoraSheetConfiguration(detents: [.large]))
    .interactiveDismissDisabled(isSaving)
  }

  private var startsWithKnownName: Bool {
    let trimmed = segment.speaker.trimmingCharacters(in: .whitespacesAndNewlines)
    return trimmed == "自分" || model.people.contains { $0.name == trimmed }
  }

  private var quoteCard: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      Text(MemoraFormat.duration(segment.timestamp))
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
      Text(TranscriptReadability.cleaned(segment.text))
        .font(MemoraTypography.secondary)
        .foregroundStyle(MemoraPalette.textPrimary)
        .fixedSize(horizontal: false, vertical: true)
    }
    .padding(.horizontal, MemoraSpacing.lg)
    .padding(.vertical, MemoraSpacing.md)
    .frame(maxWidth: .infinity, minHeight: MinutesLayout.quoteCardMinHeight, alignment: .leading)
    .background(
      MemoraPalette.selection,
      in: RoundedRectangle(cornerRadius: MinutesLayout.quoteCardRadius, style: .continuous)
    )
    .accessibilityElement(children: .combine)
  }

  private var peopleCard: some View {
    VStack(spacing: 0) {
      ForEach(Array(model.people.enumerated()), id: \.element.id) { index, person in
        if index > 0 { MemoraRowDivider(leadingInset: 48, trailingInset: MemoraSpacing.lg) }
        personRow(person)
      }
      if !model.people.isEmpty { MemoraRowDivider(leadingInset: 48, trailingInset: MemoraSpacing.lg) }
      selfRow
      MemoraRowDivider(leadingInset: 48, trailingInset: MemoraSpacing.lg)
      newNameRow
    }
    .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    .clipShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
  }

  private func personRow(_ person: Person) -> some View {
    let isSelected = selectedPersonID == person.id
      || (selectedPersonID == nil && trimmedName == person.name && !isEnteringName)
    return Button {
      selectedPersonID = person.id
      name = person.name
      isEnteringName = false
      isNameFocused = false
      InteractionFeedback.shared.send(.selection)
    } label: {
      HStack(spacing: MemoraSpacing.md) {
        PersonAvatar(name: person.name, size: 30, photoData: person.photoData)
        Text(person.name)
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
          .lineLimit(2)
        Spacer(minLength: MemoraSpacing.sm)
        if isSelected {
          Image(icon: .checkmark, size: MemoraIconMetrics.glyph)
            .foregroundStyle(MemoraPalette.textPrimary)
            .accessibilityHidden(true)
        }
      }
      .padding(.horizontal, MemoraSpacing.lg)
      .frame(minHeight: MinutesLayout.speakerRowMinHeight)
      .contentShape(Rectangle())
    }
    .buttonStyle(MemoraRowButtonStyle())
    .accessibilityLabel("\(person.name)を話者にする")
    .accessibilityAddTraits(isSelected ? .isSelected : [])
  }

  private var selfRow: some View {
    let isSelected = selectedPersonID == nil && trimmedName == "自分" && !isEnteringName
    return Button {
      selectedPersonID = nil
      name = "自分"
      isEnteringName = false
      isNameFocused = false
      InteractionFeedback.shared.send(.selection)
    } label: {
      HStack(spacing: MemoraSpacing.md) {
        Image(icon: .person, size: 24)
          .foregroundStyle(MemoraPalette.textPrimary)
          .frame(width: 30, height: 30)
          .accessibilityHidden(true)
        Text("自分")
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
        Spacer(minLength: MemoraSpacing.sm)
        if isSelected {
          Image(icon: .checkmark, size: MemoraIconMetrics.glyph)
            .foregroundStyle(MemoraPalette.textPrimary)
            .accessibilityHidden(true)
        }
      }
      .padding(.horizontal, MemoraSpacing.lg)
      .frame(minHeight: MinutesLayout.speakerRowMinHeight)
      .contentShape(Rectangle())
    }
    .buttonStyle(MemoraRowButtonStyle())
    .accessibilityLabel("自分の発言として確認")
    .accessibilityAddTraits(isSelected ? .isSelected : [])
  }

  @ViewBuilder
  private var newNameRow: some View {
    if isEnteringName {
      HStack(spacing: MemoraSpacing.md) {
        Image(icon: .personBadgePlus, size: 24)
          .foregroundStyle(MemoraPalette.textPrimary)
          .frame(width: 30, height: 30)
          .accessibilityHidden(true)
        TextField("名前を入れる", text: Binding(
          get: { name },
          set: { value in
            name = value
            selectedPersonID = nil
          }
        ))
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textPrimary)
        .focused($isNameFocused)
        .textInputAutocapitalization(.never)
        .submitLabel(.done)
        .accessibilityLabel("名前")
      }
      .padding(.horizontal, MemoraSpacing.lg)
      .frame(minHeight: MinutesLayout.speakerRowMinHeight)
    } else {
      Button {
        isEnteringName = true
        selectedPersonID = nil
        if startsWithKnownName { name = "" }
        InteractionFeedback.shared.send(.tap)
      } label: {
        HStack(spacing: MemoraSpacing.md) {
          Image(icon: .personBadgePlus, size: 24)
            .foregroundStyle(MemoraPalette.textPrimary)
            .frame(width: 30, height: 30)
            .accessibilityHidden(true)
          Text("新しい人の名前を入れる")
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
          Spacer(minLength: MemoraSpacing.sm)
        }
        .padding(.horizontal, MemoraSpacing.lg)
        .frame(minHeight: MinutesLayout.speakerRowMinHeight)
        .contentShape(Rectangle())
      }
      .buttonStyle(MemoraRowButtonStyle())
      .accessibilityLabel("新しい人の名前を入れる")
    }
  }

  private var allSegmentsCard: some View {
    HStack(spacing: MemoraSpacing.md) {
      Text("この人の発言をすべて変える")
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textPrimary)
      Spacer(minLength: MemoraSpacing.sm)
      Toggle("この人の発言をすべて変える", isOn: $appliesToAllSegments)
        .labelsHidden()
        .tint(MemoraPalette.switchOn)
        .disabled(!canGroup)
    }
    .padding(.horizontal, MemoraSpacing.lg)
    .frame(minHeight: MinutesLayout.speakerRowMinHeight)
    .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
  }

  private var changeSummary: String {
    let displayName = trimmedName.isEmpty ? segment.speaker : trimmedName
    return "同じ声の\(matchingSegmentCount)か所が「\(displayName)」に変わります。"
  }

  private var matchingSegmentCount: Int {
    guard let meeting = model.meeting(id: meetingID) else { return 1 }
    if let id = segment.speakerID {
      return max(1, meeting.transcript.filter { $0.speakerID == id }.count)
    }
    if segment.speakerIsCertain {
      return max(1, meeting.transcript.filter { $0.speaker == segment.speaker }.count)
    }
    return 1
  }

  private func save() {
    guard !isSaving else { return }
    isSaving = true
    Task {
      let saved = await model.renameSpeaker(
        meetingID: meetingID, segmentID: segment.id, name: name,
        appliesToAllSegments: appliesToAllSegments)
      isSaving = false
      guard saved else { return }
      let oldName = segment.speaker
      let newName = name.trimmingCharacters(in: .whitespacesAndNewlines)
      if let personID = selectedPersonID { addParticipant(personID) }
      onSaved?(oldName, newName)
      dismiss()
    }
  }

  /// Tags a chosen person on the recording unless they are already there.
  private func addParticipant(_ personID: UUID) {
    let alreadyTagged = model.participants(in: meetingID).contains { $0.id == personID }
    guard !alreadyTagged else { return }
    model.toggleParticipant(personID: personID, meeting: meetingID)
  }
}
