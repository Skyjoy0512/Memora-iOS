import SwiftUI

struct SpeakerIdentificationSettingsView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var isInstalling = false
  @State private var completedFiles = 0
  @State private var totalFiles = 25
  @State private var errorMessage: String?
  @State private var downloadTask: Task<Void, Never>?
  @State private var confirmsDownload = false
  @State private var isProbing = false
  @State private var probeResult: String?
  @State private var showsModelSetup = false
  @State private var showsVoiceProfile = false
  @State private var forgetting: SpeakerProfile?

  var body: some View {
    @Bindable var model = model
    MemoraForm {
      Section {
        MemoraTonePanel(tone: .suna, illustration: .voice, title: "自分の声",
                        message: "登録すると、自分の発言を見つけやすくなります。", minHeight: 230) {
          Button {
            showsVoiceProfile = true
          } label: {
            Text(voiceStatus == "まだ" ? "始める" : voiceStatus)
          }
          .buttonStyle(MemoraButtonStyle(height: 44, fillsWidth: false))
          .accessibilityIdentifier("settings.voiceProfile")
        }
        .listRowSeparator(.hidden)
        .memoraEnter()
        .listRowBackground(MemoraToneFill(tone: .suna))

        if showsModelSetup && !SpeakerModelAssets.isInstalled && !isInstalling {
          MemoraSetupHeader(illustration: .download, title: "音声モデルを準備",
                            message: "FluidAudio / Community-1。音声や特徴量は外部に送信しません。")
            .listRowBackground(MemoraToneFill(tone: .suna))
        }
      }

      Section {
        NavigationLink { OwnVoicePickView() } label: {
          VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
            Text("録音の中から自分の声を選ぶ")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
            Text("文を読み上げなくても登録できます")
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
          }
          .memoraFormRow()
        }
        .accessibilityIdentifier("settings.ownVoicePick")
      }

      if !model.knownVoices.isEmpty {
        Section {
          ForEach(model.knownVoices) { voice in knownVoiceRow(voice) }
        } header: {
          MemoraFormHeader { Text("見分ける人") }
        } footer: {
          MemoraFormFooter { Text("本人がいいと言った人だけです。名前を長く押すと、声を消せます。") }
        }
      }

      Section {
        Toggle("録音のあとに声ごとに分ける", isOn: $model.automaticallyAnalyzesSpeakers)
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
          .memoraEnter()

        modelRow
      } header: {
        MemoraFormHeader {
          Text("だれが話したか")
        }
      } footer: {
        MemoraFormFooter {
          Text("分けたあと、名前を付ける画面を1回だけ出します。似た声でも、勝手に名前は決めません。声の情報は、このiPhoneの中だけに置きます。バックアップやチームの共有にも入りません。")
 .fixedSize(horizontal: false, vertical: true)
        }
      }
    }
    .navigationTitle("声と人")
    .navigationBarTitleDisplayMode(.inline)
    .navigationDestination(isPresented: $showsVoiceProfile) { VoiceProfileView() }
    .memoraBackButton()
    .memoraScreenEntrance()
    .confirmationDialog("音声モデルをダウンロードしますか？", isPresented: $confirmsDownload) {
      Button("約22MBをダウンロード") { install() }
    } message: {
      Text("モデル取得のためHugging Faceへ接続します。録音や声の特徴は送信しません。")
    }
    .confirmationDialog("声を消しますか？", isPresented: Binding(get: { forgetting != nil }, set: { if !$0 { forgetting = nil } }),
                        titleVisibility: .visible, presenting: forgetting) { voice in
      Button("消す", role: .destructive) {
        if let id = voice.personID { model.forgetVoice(of: id) }
      }
    } message: { voice in
      Text("\(voice.displayName)さんの声の特徴だけを消します。録音と、付けた名前は残ります。")
    }
    .task { model.reloadKnownVoices() }
    .onDisappear { downloadTask?.cancel() }
  }

  private func knownVoiceRow(_ voice: SpeakerProfile) -> some View {
    let person = voice.personID.flatMap { model.person(id: $0) }
    let name = person?.name ?? voice.displayName
    return Toggle(isOn: Binding(get: { voice.isEnabled }, set: { model.setKnownVoice(voice.id, enabled: $0) })) {
      HStack(spacing: MemoraSpacing.md) {
        PersonAvatar(name: name, size: 36, photoData: person?.photoData)
        VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
          Text(name)
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
          Text(knownVoiceNote(voice))
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
      }
    }
    .contextMenu {
      Button("声を消す", icon: .trash, role: .destructive) { forgetting = voice }
    }
    .accessibilityAction(named: "声を消す") { forgetting = voice }
  }

  /// Only what was counted; no guess about how well it works.
  private func knownVoiceNote(_ voice: SpeakerProfile) -> String {
    guard voice.isEnabled else { return "毎回名前を付ける" }
    let right = voice.confirmedCount ?? 0
    let wrong = voice.mistakenCount ?? 0
    if right + wrong == 0 { return "次の録音から見分けます" }
    return wrong == 0 ? "\(right)回見分けた" : "\(right)回見分けた · \(wrong)回まちがえた"
  }

  private var voiceStatus: String {
    if model.speakerProfile != nil { return "登録済み" }
    return model.voiceProfile != nil ? "音声のみ" : "まだ"
  }

  private var modelSubtitle: String {
    if isInstalling { return "22MB · 取得しています" }
    return SpeakerModelAssets.isInstalled ? "22MB · iPhoneに入っています" : "22MB · まだ入っていません"
  }

  private var installProgress: Double {
    totalFiles > 0 ? Double(completedFiles) / Double(totalFiles) : 0
  }

  @ViewBuilder
  private var modelRow: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      Button {
        withAnimation(reduceMotion ? nil : MemoraMotion.control) {
          showsModelSetup.toggle()
        }
        if showsModelSetup, !SpeakerModelAssets.isInstalled, !isInstalling {
          confirmsDownload = true
        }
      } label: {
        HStack(alignment: .center, spacing: MemoraSpacing.sm) {
          VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
            Text("話者を分けるモデル")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
            Text(modelSubtitle)
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
              .fixedSize(horizontal: false, vertical: true)
          }
          Spacer(minLength: MemoraSpacing.sm)
          if SpeakerModelAssets.isInstalled {
            Image(icon: .checkmarkCircle, size: 22)
              .foregroundStyle(MemoraPalette.textPrimary)
          } else if !isInstalling {
            MemoraOpenArrow(isOpen: showsModelSetup)
          }
        }
        .memoraFormRow()
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
      }
      .buttonStyle(MemoraRowButtonStyle())
      .accessibilityHint(SpeakerModelAssets.isInstalled ? "モデルの確認や再取得を開きます" : "音声モデルの準備を開きます")
      .memoraEnter()

      if isInstalling {
        VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
          MemoraLoadingLabel(label: "取得・検証中（\(completedFiles)/\(totalFiles)）", immediate: true)
          MemoraJarProgress(value: installProgress, label: "モデルの取得")
          Button("ダウンロードを中止", role: .cancel) { downloadTask?.cancel() }
            .frame(minHeight: MemoraSpacing.touchTarget)
        }
      }

      if showsModelSetup {
        modelSetupDetails
      }
    }
  }

  @ViewBuilder
  private var modelSetupDetails: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      if let errorMessage {
        Text(errorMessage)
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
      }

      MemoraExpandableNote(text: "声の登録と録音後の話者分離に同じモデルを使います。初回は約22MBの通信が必要です。空き容量に余裕がある状態で、Wi-Fiでの取得をおすすめします。")

      if !isInstalling {
        Button(SpeakerModelAssets.isInstalled ? "モデルを検証・再取得" : "モデルをダウンロード",
               icon: .arrowDownDoc, size: 22) {
          confirmsDownload = true
        }
        .frame(minHeight: MemoraSpacing.touchTarget)
      }

      #if DEBUG
      if SpeakerModelAssets.isInstalled {
        Button(isProbing ? "モデル動作チェック中…" : "モデル動作チェック（無音）") {
          isProbing = true
          Task {
            probeResult = await SpeakerModelProbe.run()
            isProbing = false
          }
        }
        .disabled(isProbing || isInstalling)
        .frame(minHeight: MemoraSpacing.touchTarget)
        if let probeResult {
          Text(probeResult)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
      }
      #endif

      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        MemoraExpandableNote(text: "声の特徴の登録・照合計算は利用できます。『自分』の自動確定は実機での判定基準の検証待ちです。類似度は本人である確率ではありません。認証用途には使いません。\npyannote・WeSpeaker・BUT Speech@FIT・Fluid InferenceによるCommunity-1のCore ML変換モデル（変更あり）。モデルは対象ファイルに限りCC BY 4.0、SDKはApache 2.0です。")
        Link("モデルの出典・ライセンス", destination: URL(string: "https://huggingface.co/FluidInference/speaker-diarization-coreml/blob/df2625ac79a7ac6b65ad868fee6d80f320da4232/NOTICE.md")!)
        Link("CC BY 4.0", destination: URL(string: "https://creativecommons.org/licenses/by/4.0/")!)
        Link("FluidAudioのライセンス", destination: URL(string: "https://github.com/FluidInference/FluidAudio/blob/v0.17.7/LICENSE")!)
      }
      .font(MemoraTypography.metadata)
      .foregroundStyle(MemoraPalette.textSecondary)
      .fixedSize(horizontal: false, vertical: true)
    }
    .padding(.top, MemoraSpacing.xs)
    .memoraEnter()
  }

  private func install() {
    isInstalling = true
    completedFiles = 0
    errorMessage = nil
    showsModelSetup = true
    downloadTask = Task {
      defer { isInstalling = false }
      do {
        try await SpeakerModelAssets.shared.install { completed, total in
          await MainActor.run {
            completedFiles = completed
            totalFiles = total
          }
        }
        InteractionFeedback.shared.send(.success)
      } catch is CancellationError {
        errorMessage = "取得を中断しました。次回は検証済みのファイルを再利用します。"
      } catch {
        errorMessage = "モデルを準備できませんでした。\(error.memoraUserMessage)"
      }
    }
  }
}
