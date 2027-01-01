import SwiftUI

struct SpeechRecognitionSettingsView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dynamicTypeSize) private var typeSize
  @AppStorage("memora.transcriptionLanguage") private var language = RecognitionLanguage.japanese
  @AppStorage(RecordingChunkTranscriptionFeature.defaultsKey) private var transcribesWhileRecording = false
  @AppStorage("memora.liveTranscription") private var liveTranscription = true
  @AppStorage(RecordingMicrophoneChoice.storageKey) private var microphone = RecordingMicrophoneChoice.iPhone
  @State private var isMicrophonePresented = false
  @State private var modelAvailability = EngineAvailability.Status()

  var body: some View {
    MemoraForm {
      Section {
        Picker("話す言葉", selection: $language) {
          ForEach(RecognitionLanguage.allCases) { option in
            Text(option.label).tag(option)
          }
        }
        .pickerStyle(.navigationLink)
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textPrimary)
        .frame(minHeight: MemoraSpacing.touchTarget)
        .memoraEnter()

        MemoraMenuLink(dividerLeadingInset: 0) {
          GlossaryView()
        } label: {
          HStack(spacing: MemoraSpacing.sm) {
            Text("用語集")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
            Spacer(minLength: MemoraSpacing.sm)
            Text(model.glossaryTerms.isEmpty ? "未登録" : "\(model.glossaryTerms.count)語")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textSecondary)
          }
        }
        .accessibilityIdentifier("settings.glossary")
        .memoraEnter()
      }

      Section {
        Button { isMicrophonePresented = true } label: {
          HStack(spacing: MemoraSpacing.sm) {
            Text("録音に使うマイク")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
            Spacer(minLength: MemoraSpacing.sm)
            Text(microphone.label)
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textSecondary)
          }
          .frame(minHeight: MemoraSpacing.touchTarget)
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("settings.microphone")
        .sheet(isPresented: $isMicrophonePresented) { RecordingMicrophoneSheet() }
        .memoraEnter()
        Toggle("文字起こしを出す", isOn: $liveTranscription)
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
          .memoraEnter()
        Toggle("録音しながら先に文字起こしする", isOn: $transcribesWhileRecording)
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
          .accessibilityIdentifier("settings.transcribeWhileRecording")
          .memoraEnter()
        Toggle("電池を長持ちさせる", isOn: Binding {
          model.recordingPowerMode == .lowPower
        } set: { model.recordingPowerMode = $0 ? .lowPower : .standard })
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
          .memoraEnter()
      } header: {
        MemoraFormHeader {
          Text("録音中")
        }
      } footer: {
        MemoraFormFooter {
        Text("電池を長持ちさせる間は、文字と声の線の動きを止めます。録音の音はそのままです。先に文字起こしすると、終わったあとの待ち時間が短くなり、電池を多く使います。")

        }
      }

      Section {
        statusRow("\(language.label)のモデル", value: modelAvailability.isReady ? "準備できています" : modelAvailability.summary)
      } header: {
        MemoraFormHeader {
          Text("今の状態")
        }
      } footer: {
        MemoraFormFooter {
        if let message = modelAvailability.message {
          Text(message)
        }

        }
      }
    }
    .navigationTitle("文字起こし")
    .navigationBarTitleDisplayMode(.inline)
    .memoraBackButton()
    .memoraScreenEntrance()
    .onChange(of: liveTranscription) { _, _ in model.refreshRecordingResources() }
    .task(id: language.rawValue) {
      modelAvailability = await EngineAvailability.transcription(language: language)
    }
  }

  private func statusRow(_ title: String, value: String) -> some View {
    Group {
      if typeSize.isAccessibilitySize {
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          Text(title)
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
          Text(value)
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
      } else {
        HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.md) {
          Text(title)
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
          Spacer(minLength: MemoraSpacing.sm)
          Text(value)
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textSecondary)
            .multilineTextAlignment(.trailing)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
    }
    .frame(minHeight: MemoraSpacing.touchTarget)
    .accessibilityElement(children: .combine)
    .memoraEnter()
  }
}
