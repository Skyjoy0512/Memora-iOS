import PhotosUI
import SwiftUI
import UIKit

/// Picks the drawn face (or a photo) for one person. The large face answers a
/// pick with a short nod and open mouth; Reduce Motion keeps it still.
struct PersonFacePickerSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var person: Person
  @State private var selectedFace: MemoraFace?
  @State private var originalFace: MemoraFace
  @State private var isSpeaking = false
  @State private var tilt: Double = 0
  @State private var faceScale: Double = 1
  @State private var photoItem: PhotosPickerItem?
  @State private var showsPhotoPicker = false
  @State private var reactionTask: Task<Void, Never>?

  init(person: Person) {
    self.person = person
    let current = MemoraFaceBook.shared.face(for: person.name)
    _originalFace = State(initialValue: current)
    _selectedFace = State(initialValue: person.photoData == nil ? current : nil)
  }

  private var faces: [MemoraFace] { MemoraFace.allCases }

  var body: some View {
    ZStack {
      MemoraPalette.background.ignoresSafeArea()
      ScrollView {
        VStack(alignment: .leading, spacing: MemoraSpacing.xl) {
          header
          VStack(spacing: MemoraSpacing.md) {
            Group {
              if let face = selectedFace {
                MemoraFaceView(face: face, size: 124, isSpeaking: isSpeaking, isIdle: true)
              } else if let data = person.photoData, let image = UIImage(data: data) {
                Image(uiImage: image)
                  .resizable()
                  .scaledToFill()
                  .frame(width: 124, height: 124)
                  .clipShape(Circle())
              } else {
                MemoraFaceView(face: originalFace, size: 124, isSpeaking: isSpeaking, isIdle: true)
              }
            }
              .rotationEffect(.degrees(tilt))
              .scaleEffect(faceScale)
              .padding(MemoraSpacing.lg)
              .memoraTone(.suna, radius: MemoraRadius.cover)
              .accessibilityHidden(true)
            Text(person.name)
              .memoraCalmTitle(22)
              .foregroundStyle(MemoraPalette.textPrimary)
              .multilineTextAlignment(.center)
          }
          .frame(maxWidth: .infinity)
          .memoraEnter()

          LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: MemoraSpacing.sm), count: 4),
                    spacing: MemoraSpacing.md) {
            ForEach(faces, id: \.self) { face in
              let isSelected = selectedFace == face
              Button {
                choose(face)
              } label: {
                MemoraFaceView(face: face, size: 56)
                  .frame(width: 72, height: 72)
                  .background {
                    if isSelected {
                      RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous)
                        .fill(MemoraPalette.selection)
                    }
                  }
                  .overlay {
                    if isSelected {
                      RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous)
                        .strokeBorder(MemoraPalette.textPrimary, lineWidth: 2)
                    }
                  }
                  .scaleEffect(isSelected ? faceScale : 1)
                  .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
              }
              .buttonStyle(.plain)
              .accessibilityLabel(faceAccessibilityName(face))
              .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
          }
          .padding(MemoraSpacing.lg)
          .background(MemoraPalette.card,
                      in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
          .memoraEnter()

          VStack(spacing: 0) {
            PhotosPicker(selection: $photoItem, matching: .images) {
              HStack(spacing: MemoraSpacing.md) {
                Image(icon: .photo, size: 22)
                  .foregroundStyle(MemoraPalette.textPrimary)
                Text("写真を選ぶ")
                  .font(MemoraTypography.body)
                  .foregroundStyle(MemoraPalette.textPrimary)
                Spacer(minLength: 0)
              }
              .padding(.horizontal, MemoraSpacing.lg)
              .frame(minHeight: 52)
              .contentShape(Rectangle())
            }
            .accessibilityLabel("写真を選ぶ")
            MemoraRowDivider().padding(.horizontal, MemoraSpacing.lg)
            Button {
              InteractionFeedback.shared.send(.tap)
              MemoraFaceBook.shared.reset(for: person.name)
              _ = model.setPersonPhoto(person.id, data: nil)
              dismiss()
            } label: {
              HStack(spacing: MemoraSpacing.md) {
                Image(icon: .arrowCounterclockwise, size: 22)
                  .foregroundStyle(MemoraPalette.textPrimary)
                Text("自動に戻す")
                  .font(MemoraTypography.body)
                  .foregroundStyle(MemoraPalette.textPrimary)
                Spacer(minLength: 0)
              }
              .padding(.horizontal, MemoraSpacing.lg)
              .frame(minHeight: 52)
              .contentShape(Rectangle())
            }
            .buttonStyle(MemoraRowButtonStyle())
            .accessibilityLabel("自動に戻す")
          }
          .background(MemoraPalette.card,
                      in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
          .memoraEnter()
        }
        .padding(.horizontal, MemoraSpacing.lg)
        .padding(.top, MemoraSpacing.md)
        .padding(.bottom, MemoraSpacing.xxl)
        .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
        .frame(maxWidth: .infinity)
      }
    }
    .memoraScreenEntrance()
    .onChange(of: photoItem) { _, item in
      guard let item else { return }
      Task { @MainActor in
        if let data = try? await item.loadTransferable(type: Data.self),
           model.setPersonPhoto(person.id, data: data) {
          InteractionFeedback.shared.send(.success)
          dismiss()
        }
        photoItem = nil
      }
    }
    .onDisappear { reactionTask?.cancel() }
    .presentationDetents([.fraction(0.88), .large])
    .presentationDragIndicator(.visible)
    .presentationBackground(MemoraPalette.background)
  }

  private var header: some View {
    ZStack {
      Text("顔を選ぶ")
        .font(MemoraTypography.rowTitle)
        .foregroundStyle(MemoraPalette.textPrimary)
        .accessibilityAddTraits(.isHeader)
      HStack {
        Button {
          InteractionFeedback.shared.send(.tap)
          dismiss()
        } label: {
          Image(icon: .xmark, size: MemoraIconMetrics.glyph)
            .foregroundStyle(MemoraPalette.textPrimary)
            .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
            .contentShape(Circle())
            .memoraGlass(in: Circle(), interactive: true, backed: false)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("閉じる")
        Spacer(minLength: MemoraSpacing.touchTarget)
        Button {
          InteractionFeedback.shared.send(.tap)
          commitAndDismiss()
        } label: {
          Image(icon: .checkmark, size: MemoraIconMetrics.glyph)
            .foregroundStyle(MemoraPalette.actionLabel)
            .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
            .background(MemoraPalette.action, in: Circle())
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("完了")
      }
    }
  }

  private func commitAndDismiss() {
    if let face = selectedFace,
       person.photoData != nil || face != originalFace {
      MemoraFaceBook.shared.choose(face, for: person.name)
      if person.photoData != nil { _ = model.setPersonPhoto(person.id, data: nil) }
    }
    dismiss()
  }

  private func choose(_ face: MemoraFace) {
    guard face != selectedFace else { return }
    InteractionFeedback.shared.send(.selection)
    withAnimation(reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.72)) {
      selectedFace = face
      faceScale = reduceMotion ? 1 : 0.88
    }
    guard !reduceMotion else { faceScale = 1; return }
    reactionTask?.cancel()
    isSpeaking = true
    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.22)) { tilt = 7 }
    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.34).delay(0.1)) { faceScale = 1 }
    reactionTask = Task { @MainActor in
      try? await Task.sleep(for: .milliseconds(280))
      guard !Task.isCancelled else { return }
      withAnimation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.7)) { tilt = -4 }
      try? await Task.sleep(for: .milliseconds(200))
      guard !Task.isCancelled else { return }
      withAnimation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.7)) { tilt = 0 }
      try? await Task.sleep(for: .milliseconds(220))
      guard !Task.isCancelled else { return }
      isSpeaking = false
    }
  }

  private func faceAccessibilityName(_ face: MemoraFace) -> String {
    switch face {
    case .sweep: "短い髪"
    case .curls: "巻き毛"
    case .bun: "おだんご"
    case .glasses: "めがね"
    case .cap: "ぼうし"
    case .spikes: "とがった髪"
    case .bob: "ボブ"
    case .beanie: "ニット帽"
    case .headphones: "ヘッドホン"
    case .long: "長い髪"
    case .loops: "ループの髪"
    case .tuft: "ひと房の髪"
    }
  }
}
