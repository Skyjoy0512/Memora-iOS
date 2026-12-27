import SwiftUI

/// Tags people on a recording, picking from the address book or creating them
/// here. Selected people sit as faces above the registered list.
struct AddPeopleSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var meetingID: UUID

  @State private var newName = ""
  @State private var contacts: [ContactSuggestion] = []
  @State private var isLoadingContacts = false
  @State private var contactsLoaded = false
  @State private var contactAccessDenied = false
  @State private var showsContacts = false

  private var query: String {
    newName.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private var participantIDs: [UUID] {
    model.meeting(id: meetingID)?.participantIDs ?? []
  }

  private var participants: [Person] {
    model.participants(in: meetingID)
  }

  private var matchingPeople: [Person] {
    let needle = PersonIdentity.normalized(query)
    guard !needle.isEmpty else { return model.people }
    return model.people.filter { PersonIdentity.normalized($0.name).contains(needle) }
  }

  private var canCreateFromQuery: Bool {
    guard !query.isEmpty else { return false }
    let needle = PersonIdentity.normalized(query)
    return !model.people.contains { PersonIdentity.normalized($0.name) == needle }
  }

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          searchField
            .memoraEnter()

          if !participants.isEmpty {
            selectedFaces
              .padding(.top, MemoraSpacing.xl)
          }

          Text("登録した人")
            .font(MemoraTypography.secondary.weight(.semibold))
            .foregroundStyle(MemoraPalette.textPrimary)
            .padding(.horizontal, MemoraSpacing.xs)
            .padding(.top, MemoraSpacing.xl)
            .accessibilityAddTraits(.isHeader)

          peopleCard
            .padding(.top, MemoraSpacing.md)
            .memoraEnter()

          contactsSection
            .padding(.top, MemoraSpacing.lg)
            .memoraEnter()
        }
        .padding(.horizontal, MemoraSpacing.lg)
        .padding(.top, MemoraSpacing.xs)
        .padding(.bottom, MemoraSpacing.section)
      }
      .background(MemoraPalette.background)
      .scrollBounceBehavior(.basedOnSize)
      .navigationTitle("参加者")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("閉じる", icon: .xmark) { dismiss() }
        }
        ToolbarActionItem(usesSystemBackground: false, placement: .confirmationAction) {
          MinutesConfirmButton("完了") { dismiss() }
        }
      }
    }
    .memoraScreenEntrance()
    .memoraSheet(MemoraSheetConfiguration(detents: [.large]))
  }

  private var searchField: some View {
    HStack(spacing: MemoraSpacing.sm) {
      Image(icon: .magnifyingglass, size: 19)
        .foregroundStyle(MemoraPalette.textSecondary)
        .accessibilityHidden(true)
      TextField("名前で検索、または入れる", text: $newName)
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textPrimary)
        .onSubmit(addNew)
        .accessibilityLabel("名前で検索、または入れる")
    }
    .padding(.horizontal, MemoraSpacing.lg)
    .frame(minHeight: MemoraSpacing.touchTarget)
    .background(MemoraPalette.card, in: Capsule())
  }

  private var selectedFaces: some View {
    ScrollView(.horizontal) {
      HStack(alignment: .top, spacing: MemoraSpacing.lg) {
        ForEach(participants) { person in
          VStack(spacing: MemoraSpacing.sm) {
            PersonAvatar(
              name: person.name,
              size: MinutesLayout.selectedFaceSize,
              photoData: person.photoData
            )
            .overlay(alignment: .topTrailing) {
              Button {
                InteractionFeedback.shared.send(.selection)
                model.toggleParticipant(personID: person.id, meeting: meetingID)
              } label: {
                ZStack(alignment: .topTrailing) {
                  Color.clear.frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
                  Image(icon: .xmark, size: 12)
                    .foregroundStyle(MemoraPalette.actionLabel)
                    .frame(width: 20, height: 20)
                    .background(MemoraPalette.action, in: Circle())
                }
                .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
                .contentShape(Rectangle())
              }
              .buttonStyle(.plain)
              .offset(x: MemoraSpacing.xxs, y: -MemoraSpacing.xxs)
              .accessibilityLabel("\(person.name)を参加者から外す")
            }
            Text(person.name)
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textPrimary)
              .lineLimit(1)
              .fixedSize(horizontal: true, vertical: false)
          }
          .transition(reduceMotion ? .opacity : .scale(scale: 0.75).combined(with: .opacity))
        }
      }
      .padding(.horizontal, MemoraSpacing.xs)
      .padding(.top, MemoraSpacing.xs)
    }
    .scrollIndicators(.hidden)
    .animation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0.3), value: participantIDs)
  }

  private var peopleCard: some View {
    VStack(spacing: 0) {
      if canCreateFromQuery {
        Button {
          addNew()
        } label: {
          HStack(spacing: MemoraSpacing.md) {
            Image(icon: .personBadgePlus, size: 24)
              .foregroundStyle(MemoraPalette.textPrimary)
              .frame(width: 30, height: 30)
              .accessibilityHidden(true)
            Text("「\(query)」を追加")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
              .lineLimit(2)
            Spacer(minLength: MemoraSpacing.sm)
            PeopleSelectionMark(isSelected: false)
          }
          .padding(.horizontal, MemoraSpacing.lg)
          .frame(minHeight: 52)
          .contentShape(Rectangle())
        }
        .buttonStyle(MemoraRowButtonStyle())
        .accessibilityLabel("\(query)を追加して参加者にする")
        if !matchingPeople.isEmpty { MemoraRowDivider(leadingInset: 62, trailingInset: MemoraSpacing.lg) }
      }
      ForEach(Array(matchingPeople.enumerated()), id: \.element.id) { index, person in
        if index > 0 { MemoraRowDivider(leadingInset: 62, trailingInset: MemoraSpacing.lg) }
        personRow(person)
      }
    }
    .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    .clipShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
  }

  private func personRow(_ person: Person) -> some View {
    let isSelected = participantIDs.contains(person.id)
    return Button {
      InteractionFeedback.shared.send(.selection)
      model.toggleParticipant(personID: person.id, meeting: meetingID)
    } label: {
      HStack(spacing: MemoraSpacing.md) {
        PersonAvatar(name: person.name, size: 30, photoData: person.photoData)
        Text(person.name)
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
          .lineLimit(2)
        Spacer(minLength: MemoraSpacing.sm)
        PeopleSelectionMark(isSelected: isSelected)
      }
      .padding(.horizontal, MemoraSpacing.lg)
      .frame(minHeight: 52)
      .contentShape(Rectangle())
    }
    .buttonStyle(MemoraRowButtonStyle())
    .accessibilityLabel(person.name)
    .accessibilityValue(isSelected ? "参加者" : "参加者ではありません")
    .accessibilityAddTraits(isSelected ? .isSelected : [])
  }

  private var contactsSection: some View {
    VStack(alignment: .leading, spacing: 0) {
      VStack(spacing: 0) {
        Button {
          InteractionFeedback.shared.send(.tap)
          toggleContacts()
        } label: {
          HStack(spacing: MemoraSpacing.md) {
            if isLoadingContacts {
              MemoraSpinner(size: 20, color: MemoraPalette.textPrimary)
            } else {
              Image(icon: .personWave2, size: MinutesLayout.cardIcon)
                .foregroundStyle(MemoraPalette.textPrimary)
                .frame(width: 26, alignment: .leading)
                .accessibilityHidden(true)
            }
            Text("連絡先から選ぶ")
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
        .accessibilityLabel("連絡先から選ぶ")
        .accessibilityValue(showsContacts ? "開いています" : "閉じています")
        .accessibilityIdentifier("addPeople.contacts")
      }
      .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
      .clipShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))

      if showsContacts {
        VStack(alignment: .leading, spacing: 0) {
          if isLoadingContacts {
            HStack(spacing: MemoraSpacing.md) {
              MemoraSpinner(color: MemoraPalette.textSecondary)
              Text("連絡先を読み込んでいます")
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textSecondary)
            }
            .padding(.horizontal, MemoraSpacing.lg)
            .frame(minHeight: 52)
          } else if contactAccessDenied {
            Text("設定で連絡先へのアクセスを許可すると、連絡先から選べます。")
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
              .fixedSize(horizontal: false, vertical: true)
              .padding(MemoraSpacing.lg)
          } else if contacts.isEmpty {
            MemoraEmptyNote("連絡先が見つかりません")
              .padding(MemoraSpacing.lg)
          } else {
            ForEach(Array(contacts.enumerated()), id: \.element.id) { index, contact in
              if index > 0 { MemoraRowDivider(leadingInset: 62, trailingInset: MemoraSpacing.lg) }
              contactRow(contact)
            }
          }
        }
        .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
        .padding(.top, MemoraSpacing.md)
      }
    }
  }

  private func contactRow(_ contact: ContactSuggestion) -> some View {
    let isSelected = isContactParticipant(contact)
    return Button {
      InteractionFeedback.shared.send(.selection)
      toggle(contact)
    } label: {
      HStack(spacing: MemoraSpacing.md) {
        PersonAvatar(name: contact.name, size: 30)
        Text(contact.name)
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
        Spacer(minLength: MemoraSpacing.sm)
        PeopleSelectionMark(isSelected: isSelected)
      }
      .padding(.horizontal, MemoraSpacing.lg)
      .frame(minHeight: 52)
      .contentShape(Rectangle())
    }
    .buttonStyle(MemoraRowButtonStyle())
    .accessibilityLabel(contact.name)
    .accessibilityValue(isSelected ? "参加者" : "参加者ではありません")
  }

  private func toggleContacts() {
    if showsContacts {
      showsContacts = false
      return
    }
    if contactsLoaded {
      showsContacts = true
      return
    }
    isLoadingContacts = true
    showsContacts = true
    Task {
      await loadContacts()
    }
  }

  private func isParticipant(_ personID: UUID) -> Bool {
    participantIDs.contains(personID)
  }

  private func isContactParticipant(_ contact: ContactSuggestion) -> Bool {
    model.people.contains { person in
      person.contactIdentifier == contact.id && isParticipant(person.id)
    }
  }

  private func toggle(_ contact: ContactSuggestion) {
    guard let person = model.addPerson(name: contact.name, contactIdentifier: contact.id) else { return }
    model.toggleParticipant(personID: person.id, meeting: meetingID)
  }

  private func addNew() {
    guard let person = model.addPerson(name: newName) else { return }
    newName = ""
    if !isParticipant(person.id) {
      InteractionFeedback.shared.send(.selection)
      model.toggleParticipant(personID: person.id, meeting: meetingID)
    }
  }

  private func loadContacts() async {
    guard !contactsLoaded else {
      isLoadingContacts = false
      return
    }
    guard await ContactsService.requestAccess() else {
      contactAccessDenied = true
      isLoadingContacts = false
      showsContacts = false
      return
    }
    contacts = await ContactsService.fetchContacts()
    contactsLoaded = true
    isLoadingContacts = false
  }
}
