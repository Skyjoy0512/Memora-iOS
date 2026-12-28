import PhotosUI
import SwiftUI
import UIKit

/// Adds people, gives them a photo, and removes them. Reachable from the
/// Home people strip.
struct PeopleManagerSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  @State private var newName = ""
  @State private var newPhotoData: Data?
  @State private var isPhotoPickerPresented = false
  @State private var photoTarget: PhotoTarget?
  @State private var photoItem: PhotosPickerItem?
  @State private var isPhotoLoading = false
  @State private var editingPhoto: PhotoEditRequest?
  @State private var editingPerson: Person?
  @State private var deletingPerson: Person?
  @State private var deleteFailed = false

  private enum PhotoTarget: Equatable {
    case new
    case person(UUID)
  }

  private var query: String {
    newName.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private var filteredPeople: [Person] {
    let needle = PersonIdentity.normalized(query)
    guard !needle.isEmpty else { return model.people }
    return model.people.filter {
      PersonIdentity.normalized($0.name).contains(needle)
        || PersonIdentity.normalized($0.note ?? "").contains(needle)
    }
  }

  private var canCreateFromQuery: Bool {
    guard !query.isEmpty else { return false }
    let needle = PersonIdentity.normalized(query)
    return !model.people.contains { PersonIdentity.normalized($0.name) == needle }
  }

  var body: some View {
    let canDeletePerson = model.currentTeamID == nil && !model.isRestoring && !model.isStoreProtected
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          searchField
            .memoraEnter()

          if !model.people.isEmpty {
            peopleFaces
              .padding(.top, MemoraSpacing.xl)
          }

          Text("登録した人")
            .font(MemoraTypography.secondary.weight(.semibold))
            .foregroundStyle(MemoraPalette.textPrimary)
            .padding(.horizontal, MemoraSpacing.xs)
            .padding(.top, MemoraSpacing.xl)
            .accessibilityAddTraits(.isHeader)

          peopleCard(canDeletePerson: canDeletePerson)
            .padding(.top, MemoraSpacing.md)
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
      .photosPicker(isPresented: $isPhotoPickerPresented, selection: $photoItem, matching: .images)
      .loadsSelectedPhoto($photoItem, isLoading: $isPhotoLoading) { data in
        editingPhoto = PhotoEditRequest(data: data)
      }
      .sheet(item: $editingPerson) { person in
        PersonEditSheet(personID: person.id)
      }
      .alert("この人物を削除しますか？", isPresented: Binding(
        get: { deletingPerson != nil }, set: { if !$0 { deletingPerson = nil } }
      ), presenting: deletingPerson) { person in
        Button("削除", role: .destructive) {
          if !model.deletePerson(person.id) { deleteFailed = true }
        }
        Button("やめる", role: .cancel) {}
      } message: { person in
        let label = PersonSelectionOption.options(model.people).first { $0.id == person.id }?.label ?? person.name
        Text("「\(label)」と、記録に付いた参加者の関連付けを削除します。記録・タスク・ジャーナルの内容は残ります。同じ名前で登録し直しても、関連付けは戻りません。")
      }
      .alert("人物を削除できませんでした", isPresented: $deleteFailed) {
        Button("閉じる", role: .cancel) {}
      } message: {
        Text("保存先の状態を確認して、もう一度お試しください。")
      }
      .sheet(item: $editingPhoto) { request in
        PhotoEditorView(source: request.data) { edited in
          guard let small = ImageDownscale.jpeg(edited) else { return }
          switch photoTarget {
          case .new:
            newPhotoData = small
          case .person(let id):
            model.setPersonPhoto(id, data: small)
          case nil:
            break
          }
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
        .onSubmit(add)
        .accessibilityLabel("名前で検索、または入れる")
    }
    .padding(.horizontal, MemoraSpacing.lg)
    .frame(minHeight: MemoraSpacing.touchTarget)
    .background(MemoraPalette.card, in: Capsule())
  }

  private var peopleFaces: some View {
    ScrollView(.horizontal) {
      HStack(alignment: .top, spacing: MemoraSpacing.lg) {
        ForEach(model.people) { person in
          Button {
            editingPerson = person
          } label: {
            VStack(spacing: MemoraSpacing.sm) {
              PersonAvatar(name: person.name, size: MinutesLayout.selectedFaceSize, photoData: person.photoData)
              Text(person.name)
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textPrimary)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
            }
          }
          .buttonStyle(.plain)
          .accessibilityLabel("\(person.name)を編集")
          .accessibilityValue(person.note ?? "")
        }
      }
      .padding(.horizontal, MemoraSpacing.xs)
      .padding(.top, MemoraSpacing.xs)
    }
    .scrollIndicators(.hidden)
    .animation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0.3), value: model.people.count)
  }

  private func peopleCard(canDeletePerson: Bool) -> some View {
    VStack(spacing: 0) {
      if canCreateFromQuery {
        newPersonRow
        if !filteredPeople.isEmpty { MemoraRowDivider(leadingInset: 62, trailingInset: MemoraSpacing.lg) }
      }
      ForEach(Array(filteredPeople.enumerated()), id: \.element.id) { index, person in
        if index > 0 { MemoraRowDivider(leadingInset: 62, trailingInset: MemoraSpacing.lg) }
        personRow(person, canDeletePerson: canDeletePerson)
      }
    }
    .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    .clipShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
  }

  private var newPersonRow: some View {
    HStack(spacing: MemoraSpacing.md) {
      Button {
        photoTarget = .new
        isPhotoPickerPresented = true
      } label: {
        PersonAvatar(
          name: query.isEmpty ? "?" : query,
          size: 30,
          photoData: newPhotoData
        )
        .frame(width: 30, height: 30)
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel("写真を選ぶ")
      .disabled(isPhotoLoading)
      .memoraNod()

      Button(action: add) {
        HStack(spacing: MemoraSpacing.sm) {
          Text("「\(query)」を追加")
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
            .lineLimit(2)
          Spacer(minLength: MemoraSpacing.sm)
          Image(icon: .personBadgePlus, size: MinutesLayout.cardIcon)
            .foregroundStyle(MemoraPalette.textPrimary)
            .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel("\(query)を追加")
    }
    .padding(.horizontal, MemoraSpacing.lg)
  }

  private func personRow(_ person: Person, canDeletePerson: Bool) -> some View {
    HStack(spacing: MemoraSpacing.md) {
      PersonAvatar(name: person.name, size: 30, photoData: person.photoData)

      Button {
        editingPerson = person
      } label: {
        VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
          Text(person.name)
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
            .lineLimit(2)
          if let note = person.note, !note.isEmpty {
            Text(note)
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
              .fixedSize(horizontal: false, vertical: true)
          }
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel("\(person.name)を編集")
      .accessibilityValue(person.note ?? "")
      .accessibilityActions {
        if canDeletePerson {
          Button("削除") { deletingPerson = person }
        }
      }

      Button {
        photoTarget = .person(person.id)
        isPhotoPickerPresented = true
      } label: {
        Label("\(person.name)の写真を変更", icon: .photo).labelStyle(.iconOnly)
          .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .disabled(isPhotoLoading)
      .foregroundStyle(MemoraPalette.textSecondary)

      Menu {
        Button("編集", icon: .pencil) { editingPerson = person }
        if canDeletePerson {
          Button("削除", icon: .trash, role: .destructive) { deletingPerson = person }
        }
      } label: {
        Image(icon: .ellipsis, size: MemoraIconMetrics.accessory)
          .foregroundStyle(MemoraPalette.textSecondary)
          .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
          .contentShape(Rectangle())
      }
      .accessibilityLabel("\(person.name)のその他")
    }
    .padding(.horizontal, MemoraSpacing.lg)
    .frame(minHeight: 52)
    .contextMenu {
      Button("編集", icon: .pencil) { editingPerson = person }
      if canDeletePerson {
        Button("削除", icon: .trash, role: .destructive) { deletingPerson = person }
      }
    }
  }

  private func deletePerson(_ person: Person) {
    if !model.deletePerson(person.id) { deleteFailed = true }
  }

  private func add() {
    guard let person = model.addPerson(name: newName) else { return }
    if let newPhotoData {
      model.setPersonPhoto(person.id, data: newPhotoData)
    }
    newName = ""
    newPhotoData = nil
    InteractionFeedback.shared.send(.selection)
  }
}
