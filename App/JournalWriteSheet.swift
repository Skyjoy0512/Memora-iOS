import PhotosUI
import SwiftUI
import UIKit

/// One small thing left for the day: speak it, type it or add a photo. The
/// voice line uses the same speech input as the rest of the app and refuses
/// while a recording owns the microphone.
struct JournalWriteSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.dynamicTypeSize) private var typeSize
  @Environment(\.colorScheme) private var colorScheme

  /// How the sheet opens: listening, ready to type, or choosing a photo.
  enum Start {
    case voice, text, photo
  }

  var date: Date
  /// A review question, stored with the answer. Without one the sheet is a
  /// free note.
  var question: String?
  var start = Start.voice

  @State private var text = ""
  @State private var photoData: Data?
  @State private var photoItem: PhotosPickerItem?
  @State private var isPhotoLoading = false
  @State private var editingPhoto: PhotoEditRequest?
  @State private var speechInput = SpeechInputService()
  @State private var speechTask: Task<Void, Never>?
  @State private var levels: [Double] = []
  @State private var saveAttempts = 0
  @State private var showsMissing = false
  @State private var saveError = false
  @State private var hasStarted = false
  @State private var choosesPhoto = false
  @FocusState private var isEditorFocused: Bool

  private var trimmedText: String {
    text.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private var canSave: Bool {
    !trimmedText.isEmpty || photoData != nil
  }

  var body: some View {
    NavigationStack {
      GeometryReader { proxy in
        ScrollView {
          VStack(spacing: 0) {
            Text(JournalPreferences.dayLabel(date, calendar: .current))
              .font(MemoraTypography.metadata)
              .foregroundStyle(.memoraQuiet)
              .frame(maxWidth: .infinity)
              .multilineTextAlignment(.center)

            Text(question ?? "今のこと")
              .memoraDrawingTitle()
              .foregroundStyle(MemoraPalette.textPrimary)
              .multilineTextAlignment(.center)
              .fixedSize(horizontal: false, vertical: true)
              .frame(maxWidth: .infinity)
              .padding(.top, MemoraSpacing.sm)
              .accessibilityAddTraits(.isHeader)

            VStack(alignment: .leading, spacing: MemoraSpacing.md) {
              TextField("", text: $text, prompt: Text("ひとことを書く")
                .foregroundStyle(.memoraQuiet), axis: .vertical)
                .memoraCalmTitle(26)
                .lineSpacing(MemoraTypography.readingLineSpacing)
                .multilineTextAlignment(.leading)
                .focused($isEditorFocused)
                .accessibilityLabel("ひとこと")
                .frame(maxWidth: .infinity, minHeight: 108, alignment: .topLeading)

              if let photoData, let image = UIImage(data: photoData) {
                Image(uiImage: image)
                  .resizable()
                  .scaledToFill()
                  .frame(width: 88, height: 88)
                  .clipShape(RoundedRectangle(cornerRadius: JournalRadius.tile, style: .continuous))
                  .overlay(alignment: .topTrailing) {
                    Button {
                      self.photoData = nil
                    } label: {
                      Image(icon: .xmark, size: MemoraIconMetrics.accessory)
                        .foregroundStyle(MemoraPalette.actionLabel)
                        .frame(width: 28, height: 28)
                        .background(MemoraPalette.action, in: Circle())
                        .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("写真を外す")
                  }
              }
            }
            .frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
            .padding(.horizontal, MemoraSpacing.xxl)
            .padding(.top, MemoraSpacing.xl)
            .memoraShake(on: saveAttempts)

            if showsMissing {
              Text("ひとことを入力するか、写真を選んでください。")
                .font(MemoraTypography.metadata)
                .foregroundStyle(.memoraQuiet)
                .multilineTextAlignment(.center)
                .padding(.horizontal, MemoraSpacing.xl)
                .padding(.top, MemoraSpacing.sm)
            }

            MemoraVoiceLine(levels: levels, isPaused: !speechInput.isListening)
              .frame(height: 54)
              .padding(.horizontal, MemoraSpacing.group)
              .padding(.top, MemoraSpacing.xxl)
              .accessibilityHidden(true)

            Text("話した言葉が、文字になります")
              .font(MemoraTypography.metadata)
              .foregroundStyle(.memoraQuiet)
              .multilineTextAlignment(.center)
              .padding(.top, MemoraSpacing.xl)

            Spacer(minLength: MemoraSpacing.xxl)

            controls
              .padding(.bottom, MemoraSpacing.xl)
          }
          .frame(maxWidth: 520)
          .frame(maxWidth: .infinity)
          .frame(minHeight: proxy.size.height, alignment: .top)
          .padding(.top, MemoraSpacing.sm)
        }
        .scrollDismissesKeyboard(.interactively)
        .background { MemoraToneFill(tone: .suna).ignoresSafeArea() }
      }
      .navigationBarTitleDisplayMode(.inline)
      .toolbarBackground(.hidden, for: .navigationBar)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("閉じる", icon: .xmark) {
            close()
          }
        }
        ToolbarActionItem(usesSystemBackground: false, placement: .confirmationAction) {
          Button {
            save()
          } label: {
            Image(icon: .checkmark, size: 21)
              .foregroundStyle(MemoraPalette.actionLabel)
              .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
              .background(MemoraPalette.action, in: Circle())
              .contentShape(Circle())
          }
          .buttonStyle(.plain)
          .accessibilityLabel("保存")
        }
      }
      .alert("音声入力を利用できません", isPresented: speechErrorPresented) {
        Button("閉じる") { speechInput.clearError() }
      } message: {
        Text(speechInput.errorMessage ?? "")
      }
      .alert("保存できませんでした", isPresented: $saveError) {
        Button("閉じる", role: .cancel) {}
      } message: {
        Text("入力内容はこの画面に残っています。保存先を確認して、もう一度お試しください。")
      }
      .photosPicker(isPresented: $choosesPhoto, selection: $photoItem, matching: .images)
      .loadsSelectedPhoto($photoItem, isLoading: $isPhotoLoading) { data in
        editingPhoto = PhotoEditRequest(data: data)
      }
      .sheet(item: $editingPhoto) { request in
        PhotoEditorView(source: request.data) { edited in
          guard let original = ImageDownscale.jpeg(edited, maxSide: 2048, quality: 0.85) else { return }
          photoData = original
          showsMissing = false
        }
      }
      .onChange(of: text) { _, newValue in
        if !newValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
          showsMissing = false
        }
      }
      .onChange(of: speechInput.audioLevel) { _, level in
        levels.append(level)
        if levels.count > 80 { levels.removeFirst(levels.count - 80) }
      }
    }
    // The whole sheet is one sand page for the person's own words.
    .memoraToneContents(.suna)
    .memoraSheet(MemoraSheetConfiguration(
      detents: typeSize.isAccessibilitySize ? [.large] : [.fraction(0.79), .large],
      background: MemoraTone.suna.ink(isDark: colorScheme == .dark).surface
    ))
    .task {
      guard !hasStarted else { return }
      hasStarted = true
      switch start {
      case .voice: startVoiceIfPossible()
      case .text:
        // Let the sheet finish presenting before claiming focus.
        try? await Task.sleep(for: .milliseconds(250))
        guard !Task.isCancelled else { return }
        isEditorFocused = true
      case .photo:
        try? await Task.sleep(for: .milliseconds(350))
        guard !Task.isCancelled else { return }
        choosesPhoto = true
      }
    }
    .onDisappear {
      speechTask?.cancel()
      speechInput.stop()
      isEditorFocused = false
    }
  }

  private var speechErrorPresented: Binding<Bool> {
    Binding(
      get: { speechInput.errorMessage != nil },
      set: { if !$0 { speechInput.clearError() } }
    )
  }

  private var controls: some View {
    ZStack {
      HStack {
        glassButton("文字で書く", icon: .textformat) {
          InteractionFeedback.shared.send(.tap)
          if speechInput.isListening { speechInput.stop() }
          isEditorFocused = true
        }
        Spacer(minLength: 0)
        PhotosPicker(selection: $photoItem, matching: .images) {
          Image(icon: .photo, size: MemoraIconMetrics.glyph)
            .foregroundStyle(MemoraPalette.textPrimary)
            .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
            .contentShape(Circle())
            .memoraGlass(in: Circle(), interactive: true, backed: false)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("写真を追加")
        .disabled(isPhotoLoading)
      }
      .padding(.horizontal, MemoraSpacing.group)

      Button {
        toggleVoice()
      } label: {
        Image(icon: speechInput.isListening ? .pauseFill : .mic, size: 28)
          .foregroundStyle(MemoraPalette.actionLabel)
          .frame(width: 76, height: 76)
          .background(MemoraPalette.action, in: Circle())
          .contentShape(Circle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel(speechInput.isListening ? "音声入力を一時停止" : "音声で入力")
      .accessibilityHint("話した言葉が文字になります")
    }
    .frame(minHeight: 76)
  }

  private func glassButton(_ label: LocalizedStringKey, icon: MemoraIcon, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      Image(icon: icon, size: MemoraIconMetrics.glyph)
        .foregroundStyle(MemoraPalette.textPrimary)
        .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
        .contentShape(Circle())
        .memoraGlass(in: Circle(), interactive: true, backed: false)
    }
    .buttonStyle(.plain)
    .accessibilityLabel(label)
  }

  private func toggleVoice() {
    if speechInput.isListening {
      speechInput.stop()
      return
    }
    startVoiceIfPossible()
  }

  private func startVoiceIfPossible() {
    guard !speechInput.isListening else { return }
    guard !model.isRecording else {
      speechInput.refuse("録音中は音声入力を使用できません。録音を終えてからお試しください。")
      return
    }
    speechTask?.cancel()
    let prefix = trimmedText.isEmpty ? "" : trimmedText + "\n"
    speechTask = Task { @MainActor in
      await speechInput.toggle { transcript in
        text = prefix + transcript
      }
    }
  }

  private func close() {
    speechTask?.cancel()
    speechInput.stop()
    dismiss()
  }

  private func save() {
    guard canSave else {
      showsMissing = true
      saveAttempts += 1
      InteractionFeedback.shared.send(.error)
      return
    }
    speechTask?.cancel()
    speechInput.stop()
    let createdAt = entryDate()
    let saved = model.handlingPersistenceFailureLocally {
      model.addLifeLogEntry(
        kind: photoData == nil ? .memo : .photo,
        title: trimmedText,
        summary: "",
        createdAt: createdAt,
        photoData: photoData,
        eventDate: nil,
        locationName: nil,
        promptQuestion: question
      )
    }
    if saved {
      InteractionFeedback.shared.send(.success)
      dismiss()
    } else {
      saveError = true
    }
  }

  private func entryDate() -> Date {
    let calendar = Calendar.current
    guard !calendar.isDateInToday(date) else { return .now }
    let time = calendar.dateComponents([.hour, .minute, .second], from: .now)
    var parts = calendar.dateComponents([.year, .month, .day], from: date)
    parts.hour = time.hour
    parts.minute = time.minute
    parts.second = time.second
    return calendar.date(from: parts) ?? date
  }
}
