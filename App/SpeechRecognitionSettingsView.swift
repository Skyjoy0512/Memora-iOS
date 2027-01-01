import SwiftUI

struct SpeechRecognitionSettingsView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dynamicTypeSize) private var typeSize
  @AppStorage("memora.transcriptionEngine") private var engine = TranscriptionEngine.automatic
  @AppStorage("memora.transcriptionLanguage") private var language = RecognitionLanguage.japanese
  @AppStorage("memora.transcriptionProvider") private var provider = CloudProvider.openAI
  @AppStorage(RecordingChunkTranscriptionFeature.defaultsKey) private var transcribesWhileRecording = false
  @AppStorage("memora.liveTranscription") private var liveTranscription = true
  @AppStorage(OpenAITranscriptionModel.triesNewModelKey) private var triesNewOpenAI = false
  @AppStorage(RecordingMicrophoneChoice.storageKey) private var microphone = RecordingMicrophoneChoice.iPhone
  @State private var isMicrophonePresented = false
  @State private var isKeySheetPresented = false
  @State private var availability = EngineAvailability.Status()
  @State private var modelAvailability = EngineAvailability.Status()
  @State private var cloudKeySaved = false
  @State private var refreshTick = 0

  private let engineRows: [TranscriptionEngine] = [.automatic, .speechAnalyzer, .cloud]

  var body: some View {
    MemoraForm {
      Section {
        ForEach(engineRows) { option in
          engineRow(option)
        }
      }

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
        statusRow("クラウドのキー", value: cloudKeySaved ? "保存済み" : "まだありません")
      } header: {
        MemoraFormHeader {
          Text("今の状態")
        }
      } footer: {
        MemoraFormFooter {
        if let message = availability.isReady ? modelAvailability.message : availability.message {
          Text(message)
        }

        }
      }

      if engine.usesCloud {
        Section {
          Picker(selection: $provider) {
            ForEach(CloudProvider.allCases.filter(\.supportsTranscription)) { option in
              Text(option.label).tag(option)
            }
          } label: {
            Text("AIサービス")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
          }
          .pickerStyle(.navigationLink)

          Button("APIキーを設定", icon: .key, size: 22) {
            isKeySheetPresented = true
          }
          if provider == .openAI, Date.now < OpenAITranscriptionModel.switchDate {
            Toggle("新しい文字起こしをためす", isOn: $triesNewOpenAI)
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
              .accessibilityIdentifier("settings.openAI.newModel")
          }
        } header: {
          MemoraFormHeader {
            Text("クラウド")
          }
        } footer: {
          MemoraFormFooter {
          if provider == .openAI, Date.now < OpenAITranscriptionModel.switchDate {
            Text("キーはiPhoneの安全な場所に保存し、設定画面にも再表示しません。OpenAIの今の文字起こしは、2027年2月26日に終わります。新しいほうは、文ごとの時刻が粗くなります。")
          } else {
            Text("キーはiPhoneの安全な場所に保存し、設定画面にも再表示しません。")
          }

          }
        }
      }
    }
    .navigationTitle("文字起こし")
    .navigationBarTitleDisplayMode(.inline)
    .memoraBackButton()
    .memoraScreenEntrance()
    .onChange(of: liveTranscription) { _, _ in model.refreshRecordingResources() }
    .sheet(isPresented: $isKeySheetPresented, onDismiss: { refreshTick += 1 }) {
      APIKeySheet(provider: provider.label, account: "transcription.\(provider.rawValue)")
    }
    .onAppear {
      if !provider.supportsTranscription {
        provider = .openAI
      }
    }
    .task(id: "\(engine.rawValue)-\(language.rawValue)-\(provider.rawValue)-\(refreshTick)") {
      let device = await EngineAvailability.transcription(.speechAnalyzer, language: language, provider: provider)
      let effectiveEngine = engine == .onDevice ? TranscriptionEngine.speechAnalyzer : engine
      let current = await EngineAvailability.transcription(effectiveEngine, language: language, provider: provider)
      modelAvailability = device
      availability = current
      cloudKeySaved = EngineAvailability.hasKey("transcription.\(provider.rawValue)")
    }
  }

  private func engineRow(_ option: TranscriptionEngine) -> some View {
    let selected = isSelected(option)
    return Button {
      guard !selected || option == .speechAnalyzer else { return }
      engine = option
      InteractionFeedback.shared.send(.selection)
    } label: {
      HStack(alignment: .center, spacing: MemoraSpacing.sm) {
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          Text(engineTitle(option))
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
          Text(engineSubtitle(option))
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        Spacer(minLength: MemoraSpacing.sm)
        if selected {
          Image(icon: .checkmark, size: 20)
            .foregroundStyle(MemoraPalette.textPrimary)
        }
      }
      .memoraFormRow()
      .frame(maxWidth: .infinity, alignment: .leading)
      .contentShape(Rectangle())
    }
    .buttonStyle(MemoraRowButtonStyle())
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(selected ? .isSelected : [])
    .accessibilityIdentifier("transcription.engine.\(option.rawValue)")
    .memoraEnter()
  }

  private func isSelected(_ option: TranscriptionEngine) -> Bool {
    switch option {
    case .automatic: engine == .automatic
    case .speechAnalyzer: engine == .speechAnalyzer || engine == .onDevice
    case .cloud: engine == .cloud
    case .onDevice: engine == .onDevice
    }
  }

  private func engineTitle(_ option: TranscriptionEngine) -> String {
    switch option {
    case .automatic: "おまかせ"
    case .speechAnalyzer, .onDevice: "いつも端末内"
    case .cloud: "いつもクラウド"
    }
  }

  private func engineSubtitle(_ option: TranscriptionEngine) -> String {
    switch option {
    case .automatic: "まず端末内。必要な時だけクラウド"
    case .speechAnalyzer, .onDevice: "音声はiPhoneの外に出ません"
    case .cloud: "音声をAIサービスに送ります。キーが要ります"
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
