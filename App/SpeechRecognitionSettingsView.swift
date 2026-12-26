import SwiftUI

struct SpeechRecognitionSettingsView: View {
  @Environment(MemoraModel.self) private var model
  @AppStorage("memora.transcriptionEngine") private var engine = TranscriptionEngine.automatic
  @AppStorage("memora.transcriptionLanguage") private var language = RecognitionLanguage.japanese
  @AppStorage("memora.transcriptionProvider") private var provider = CloudProvider.openAI
  @AppStorage("memora.liveTranscription") private var liveTranscription = true
  @State private var isKeySheetPresented = false
  @State private var availability = EngineAvailability.Status()

  var body: some View {
    MemoraForm {
      Section {
        Picker(selection: $engine) {
          ForEach(TranscriptionEngine.allCases) { option in
            Text(option.label).tag(option)
          }
        } label: {
          SettingsLabel("方法", icon: .waveform)
        }
        Text(engine.detail)
          .font(.footnote)
          .foregroundStyle(.secondary)
      } header: {
        SettingsSectionTitle("文字起こし方法")
      } footer: {
        Text("端末内を優先し、必要な時だけクラウドを使います。")
      }

      if engine.usesCloud {
        Section {
          Picker(selection: $provider) {
            ForEach(CloudProvider.allCases.filter(\.supportsTranscription)) { option in
              Text(option.label).tag(option)
            }
          } label: {
            SettingsLabel("AIサービス", icon: .cloud)
          }
          Button("APIキーを設定", icon: .key) {
            isKeySheetPresented = true
          }
        } header: {
          SettingsSectionTitle("クラウド（BYOK）")
        } footer: {
          Text("キーはKeychainに保存し、設定画面にも再表示しません。")
        }
      }

      Section {
        Picker(selection: $language) {
          ForEach(RecognitionLanguage.allCases) { option in
            Text(option.label).tag(option)
          }
        } label: {
          SettingsLabel("主な言語", icon: .textBubble)
        }
      } header: {
        SettingsSectionTitle("言語")
      } footer: {
        Text(language.detail)
      }

      Section {
        NavigationLink {
          GlossaryView()
        } label: {
          LabeledContent {
            Text(model.glossaryTerms.isEmpty ? "未登録" : "\(model.glossaryTerms.count)語")
          } label: {
            SettingsLabel("用語集", icon: .characterBookClosed)
          }
        }
      } footer: {
        Text("社名や製品名を登録すると、文字起こしと要約で正しく書かれやすくなります。")
      }

      Section {
        NavigationLink {
          VoiceProfileView()
        } label: {
          LabeledContent {
            Text(model.voiceProfile == nil ? "未登録" : "サンプル登録済み")
          } label: {
            SettingsLabel("自分の声", icon: .personWave2)
          }
        }
      } footer: {
        Text("自分の声を音声サンプルとして保存できます。発言者の自動識別はまだ利用できません。")
      }

      Section {
        Picker("録音モード", selection: Binding {
          model.recordingPowerMode
        } set: { model.recordingPowerMode = $0 }) {
          ForEach(RecordingPowerMode.allCases) { Text($0.title).tag($0) }
        }
        Toggle(isOn: $liveTranscription) {
          SettingsLabel("録音中に文字起こしを表示", icon: .textDocument)
        }
      } header: {
        SettingsSectionTitle("録音中")
      } footer: {
        Text("通常モードでは、話した内容を端末内で文字にして表示します。省電力モード・低電力モード・高温時は、その表示と音量のアニメーションを休みます。録音の品質は変わりません。正式な文字起こしは、保存後に音声から作ります。")
      }

      Section {
        SettingsValue(title: "この設定での状態", value: availability.summary, icon: .infoCircle)
        if let message = availability.message {
          Text(message)
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
      } header: {
        SettingsSectionTitle("対応状況")
      } footer: {
        Text("対応言語・モデルの準備・キーの有無を、実行前にここで確認できます。")
      }
    }
    .navigationTitle("文字起こし")
    .onChange(of: liveTranscription) { _, _ in model.refreshRecordingResources() }
    .memoraBackButton()
    .sheet(isPresented: $isKeySheetPresented) {
      APIKeySheet(provider: provider.label, account: "transcription.\(provider.rawValue)")
    }
    .onAppear {
      if !provider.supportsTranscription {
        provider = .openAI
      }
    }
    .task(id: "\(engine.rawValue)-\(language.rawValue)-\(provider.rawValue)") {
      availability = await EngineAvailability.transcription(engine, language: language, provider: provider)
    }
  }
}
