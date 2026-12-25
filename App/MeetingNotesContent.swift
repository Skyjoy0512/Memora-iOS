import SwiftUI
import PhotosUI
import UIKit

struct MeetingNotesContent: View {
  @Environment(MemoraModel.self) private var model
  var meetingID: UUID
  @State private var photoItem: PhotosPickerItem?
  @State private var isPhotoLoading = false
  @State private var editingPhoto: PhotoEditRequest?
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var photoImages: [String: UIImage] = [:]

  var body: some View {
    let photos = model.meeting(id: meetingID)?.photoFileNames ?? []
    let noteText = model.meeting(id: meetingID)?.notes ?? ""

    VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
      InlineMarkdownEditor(
        text: noteText,
        placeholder: "タップして入力",
        minHeight: 360,
        rendersBlocks: true,
        draftKey: "meeting.\(meetingID).notes",
        animatesReading: true,
        onCommit: { await model.updateMeetingNotes(meetingID, notes: $0) }
      )

      ScrollView(.horizontal) {
        HStack(spacing: MemoraSpacing.md) {
          ForEach(Array(photos.enumerated()), id: \.offset) { index, name in
            if let image = photoImages[name] {
              Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 160, height: 160)
                .clipShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
                .accessibilityLabel("\(index + 1)枚目の写真")
                .overlay(alignment: .topTrailing) {
                  Button {
                    model.removeMeetingPhoto(meetingID, index: index)
                  } label: {
                    Image(icon: .xmark, size: MemoraIconMetrics.accessory)
                      .foregroundStyle(.white)
                      .frame(width: 26, height: 26)
                      .background(.black.opacity(0.45), in: Circle())
                      .frame(width: 44, height: 44)
                      .contentShape(Rectangle())
                  }
                  .buttonStyle(.plain)
                  .accessibilityLabel("\(index + 1)枚目の写真を削除")
                }
            }
          }

          PhotosPicker(selection: $photoItem, matching: .images) {
            VStack(spacing: MemoraSpacing.sm) {
              Image(icon: .photoBadgePlus, size: MemoraIconMetrics.glyph)
              Text("写真を追加")
                .font(MemoraTypography.metadata.weight(.medium))
            }
            .foregroundStyle(MemoraPalette.textPrimary)
            .frame(width: 160, height: 160)
            .background(MemoraPalette.selection, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
          }
          .buttonStyle(.plain)
          .accessibilityLabel("写真を追加")
          .disabled(isPhotoLoading)
        }
      }
      .scrollIndicators(.hidden)
    }
    .animation(reduceMotion ? nil : .smooth, value: photos.count)
    .loadsSelectedPhoto($photoItem, isLoading: $isPhotoLoading) { data in
      editingPhoto = PhotoEditRequest(data: data)
    }
    .task(id: photos) {
      for name in photos where photoImages[name] == nil {
        photoImages[name] = await MediaImageCache.image(named: name, maxPixelSize: 480)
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
