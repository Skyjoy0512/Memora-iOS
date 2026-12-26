import PhotosUI
import SwiftUI
import UIKit

struct MeetingNotesContent: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var meetingID: UUID
  @State private var photoItem: PhotosPickerItem?
  @State private var isPhotoLoading = false
  @State private var editingPhoto: PhotoEditRequest?
  @State private var photoImages: [String: UIImage] = [:]
  @State private var droppingPhotoName: String?
  @State private var tapedPhotoNames: Set<String> = []
  @State private var dropResetTask: Task<Void, Never>?

  var body: some View {
    let photos = model.meeting(id: meetingID)?.photoFileNames ?? []
    let noteText = model.meeting(id: meetingID)?.notes ?? ""

    VStack(alignment: .leading, spacing: MemoraSpacing.lg + MemoraSpacing.xxs) {
      InlineMarkdownEditor(
        text: noteText,
        placeholder: "タップして入力",
        minHeight: 360,
        rendersBlocks: true,
        draftKey: "meeting.\(meetingID).notes",
        animatesReading: true,
        onCommit: { await model.updateMeetingNotes(meetingID, notes: $0) }
      )
      .memoraEnter()

      ScrollView(.horizontal) {
        HStack(spacing: MemoraSpacing.md) {
          ForEach(Array(photos.enumerated()), id: \.element) { index, name in
            if let image = photoImages[name] {
              NotesPhotoTile(
                image: image,
                index: index,
                isNew: droppingPhotoName == name,
                showsTape: tapedPhotoNames.contains(name),
                onDelete: { model.removeMeetingPhoto(meetingID, index: index) }
              )
            }
          }

          PhotosPicker(selection: $photoItem, matching: .images) {
            VStack(spacing: MemoraSpacing.sm) {
              Image(icon: .photoBadgePlus, size: 26)
              Text("写真を追加")
                .font(MemoraTypography.secondary.weight(.semibold))
            }
            .foregroundStyle(MemoraPalette.textPrimary)
            .frame(width: MinutesLayout.photoSize, height: MinutesLayout.photoSize)
            .background(
              MemoraPalette.selection,
              in: RoundedRectangle(cornerRadius: MinutesLayout.photoRadius, style: .continuous)
            )
            .contentShape(RoundedRectangle(cornerRadius: MinutesLayout.photoRadius, style: .continuous))
          }
          .buttonStyle(.plain)
          .accessibilityLabel("写真を追加")
          .disabled(isPhotoLoading)
        }
      }
      .scrollIndicators(.hidden)
      .memoraEnter()
    }
    .animation(reduceMotion ? nil : .smooth, value: photos.count)
    .loadsSelectedPhoto($photoItem, isLoading: $isPhotoLoading) { data in
      editingPhoto = PhotoEditRequest(data: data)
    }
    .task(id: photos) {
      let removed = Set(photoImages.keys).subtracting(photos)
      if !removed.isEmpty {
        tapedPhotoNames.subtract(removed)
        for name in removed { photoImages[name] = nil }
      }
      for name in photos where photoImages[name] == nil {
        photoImages[name] = await MediaImageCache.image(named: name, maxPixelSize: 480)
      }
    }
    .onChange(of: photos) { old, new in
      guard new.count > old.count, let added = new.last else {
        if new.count < old.count {
          droppingPhotoName = nil
        }
        return
      }
      tapedPhotoNames.insert(added)
      droppingPhotoName = added
      InteractionFeedback.shared.send(.tap)
      dropResetTask?.cancel()
      dropResetTask = Task { @MainActor in
        try? await Task.sleep(for: .seconds(0.8))
        guard !Task.isCancelled, droppingPhotoName == added else { return }
        droppingPhotoName = nil
      }
    }
    .sheet(item: $editingPhoto) { request in
      PhotoEditorView(source: request.data) { edited in
        // The full-size photo is what gets stored; lists pay for a small copy.
        guard let original = ImageDownscale.jpeg(edited, maxSide: 1024, quality: 0.85) else { return }
        model.addMeetingPhoto(meetingID, data: original)
      }
    }
  }
}
