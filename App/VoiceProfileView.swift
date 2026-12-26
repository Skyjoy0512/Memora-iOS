import SwiftUI

struct VoiceProfileView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.scenePhase) private var scenePhase
  @State private var enrollment = VoiceEnrollmentService()
  @State private var player = AudioPlayerService()
  @State private var isDeleteConfirmationPresented = false
  @State private var saveError: String?
  @State private var consentsToEmbedding = false
  @State private var keepsSample = false
  @State private var isGeneratingEmbedding = false
  @State private var registrationTask: Task<Void, Never>?
  @State private var processingSampleNumber = 1
  @State private var processingSampleCount = 1

  var body: some View {
    ScrollView {
      VStack(spacing: 0) {
        MemoraLivingIllustration(illustration: .voice, width: 232)
          .padding(.top, MemoraSpacing.sm)
          .memoraEnter()

        Text("自分の声を登録")
          .memoraDrawingTitle()
          .foregroundStyle(MemoraPalette.textPrimary)
          .multilineTextAlignment(.center)
          .memoraTitleReveal()
          .accessibilityAddTraits(.isHeader)
          .padding(.top, MemoraSpacing.xl)

        Text("録音の中から、あなたの発言を見つけやすくなります。静かな場所で20〜40秒話してください。")
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textSecondary)
          .multilineTextAlignment(.center)
          .lineSpacing(MemoraSpacing.xs)
          .fixedSize(horizontal: false, vertical: true)
          .padding(.horizontal, MemoraSpacing.xl)
          .padding(.top, MemoraSpacing.sm)
          .memoraEnter()

        readAloudCard
          .padding(.horizontal, MemoraSpacing.xl)
          .padding(.top, MemoraSpacing.md)
          .memoraEnter()

        extraContent
      }
      .padding(.bottom, MemoraSpacing.section)
      .frame(maxWidth: MemoraSpacing.readingWidth)
      .frame(maxWidth: .infinity)
    }
    .background(MemoraPalette.background)
    .scrollBounceBehavior(.basedOnSize)
    .safeAreaInset(edge: .bottom, spacing: 0) {
      bottomAction
    }
    .navigationTitle("声の登録")
    .navigationBarTitleDisplayMode(.inline)
    .memoraBackButton()
    .memoraScreenEntrance()
    .confirmationDialog("登録した声を削除しますか？", isPresented: $isDeleteConfirmationPresented, titleVisibility: .visible) {
      Button("削除", role: .destructive) {
        player.stop()
        let embeddingDeleted = model.removeSpeakerEmbedding()
        let sampleDeleted = model.voiceProfile == nil || model.removeVoiceProfile()
        if !embeddingDeleted || !sampleDeleted { saveError = "保存データを削除できませんでした。もう一度お試しください。" }
      }
    } message: {
      Text("声の特徴量・暗号化キー・登録用の音声を削除します。過去の録音や手動の話者名は変更しません。")
    }
    .onChange(of: scenePhase) { _, phase in
      if phase != .active {
        if enrollment.isRecording { enrollment.finish() }
        if phase == .background, enrollment.isPreparing { enrollment.cancel() }
        player.stop()
      }
    }
    .onDisappear {
      registrationTask?.cancel()
      player.stop()
      enrollment.close()
    }
    .task { model.reloadSpeakerProfile() }
  }

  private var readAloudCard: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      Text("読み上げ例")
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
      Text("これは私の声のサンプルです。今日は、これから取り組みたいことについて話します。")
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textPrimary)
        .lineSpacing(MemoraTypography.readingLineSpacing)
        .fixedSize(horizontal: false, vertical: true)
        .textSelection(.enabled)
    }
    .padding(MemoraSpacing.lg)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    .accessibilityElement(children: .combine)
  }

  @ViewBuilder
  private var extraContent: some View {
    if enrollment.isRecording || isGeneratingEmbedding || enrollment.isPreparing
      || !SpeakerModelAssets.isInstalled || model.speakerProfile != nil || model.voiceProfile != nil
      || model.speakerProfileReference != nil || enrollment.candidateURL != nil
      || !enrollment.pendingSamples.isEmpty || saveError != nil
      || enrollment.errorMessage != nil || player.errorMessage != nil {
      VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
        if enrollment.isRecording {
          card {
            VoiceEnrollmentProgress(enrollment: enrollment)
          }
        }

        if isGeneratingEmbedding {
          card {
            MemoraLoadingLabel(label: "サンプル\(processingSampleNumber) / \(processingSampleCount)：発話・音質を確認しています…")
          }
        } else if enrollment.isPreparing {
          card {
            MemoraLoadingLabel(label: "マイクを準備しています…")
          }
        }

        if !SpeakerModelAssets.isInstalled {
          modelSetupRow
        }

        profileStatusContent
        enrollmentContent
        errorsContent
        registeredVoiceContent
        deleteContent
      }
      .padding(.horizontal, MemoraSpacing.xl)
      .padding(.top, MemoraSpacing.xl)
    }
  }

  private var modelSetupRow: some View {
    NavigationLink {
      SpeakerIdentificationSettingsView()
    } label: {
      HStack(spacing: MemoraSpacing.md) {
        Image(icon: .arrowDownDoc, size: 22)
          .foregroundStyle(MemoraPalette.textPrimary)
          .frame(width: MemoraIconMetrics.slot)
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
          Text("音声モデルを準備")
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
          Text("声の特徴量を生成する前に、音声モデルをダウンロードしてください。")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        Spacer(minLength: MemoraSpacing.sm)
        MemoraDisclosureArrow()
      }
      .padding(MemoraSpacing.lg)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
      .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    }
    .buttonStyle(MemoraRowButtonStyle())
    .navigationLinkIndicatorVisibility(.hidden)
    .memoraEnter()
  }

  @ViewBuilder
  private var profileStatusContent: some View {
    if let profile = model.speakerProfile {
      card {
        VStack(alignment: .leading, spacing: MemoraSpacing.md) {
          Text("声の特徴量を登録済み")
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
          statusLine("登録日", value: profile.createdAt.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(Locale(identifier: "ja_JP"))))
          statusLine("発話を検出", value: "\(Int(profile.qualityMetadata.speechDuration))秒")
          statusLine("登録サンプル", value: "\(profile.sampleCount)件")
          Toggle("登録した声の照合を有効にする", isOn: Binding {
            model.speakerProfile?.isEnabled == true
          } set: { model.setSpeakerProfileEnabled($0) })
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
          .disabled(isGeneratingEmbedding || enrollment.isRecording || enrollment.isPreparing || model.isRestoring || model.isStoreProtected)
          if profile.embeddingModelVersion != SpeakerModelAssets.revision {
            Text("モデルが変わっています。再登録してください。")
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.danger)
          }
        }
      }
      .memoraEnter()
    } else if model.voiceProfile != nil {
      card {
        Text("以前の登録は音声サンプルのみです。特徴量を生成するには再登録してください。")
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
      }
      .memoraEnter()
    } else if model.speakerProfileReference != nil {
      card {
        Text("声の特徴量を読み込めません。ロック解除後に開き直すか、このiPhoneで再登録してください。")
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
      }
      .memoraEnter()
    }
  }

  @ViewBuilder
  private var enrollmentContent: some View {
    if !enrollment.pendingSamples.isEmpty || enrollment.candidateURL != nil || enrollment.isRecording || isGeneratingEmbedding || consentsToEmbedding || enrollment.errorMessage != nil {
      VStack(spacing: MemoraSpacing.lg) {
        if !enrollment.pendingSamples.isEmpty {
          card {
            VStack(alignment: .leading, spacing: MemoraSpacing.md) {
              Text("登録するサンプル")
                .font(MemoraTypography.secondary.weight(.semibold))
                .foregroundStyle(MemoraPalette.textPrimary)
              ForEach(Array(enrollment.pendingSamples.enumerated()), id: \.element.id) { index, sample in
                VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
                  HStack {
                    Text("サンプル\(index + 1)")
                      .font(MemoraTypography.body)
                      .foregroundStyle(MemoraPalette.textPrimary)
                    Spacer(minLength: MemoraSpacing.sm)
                    Text("\(Int(sample.duration))秒")
                      .font(MemoraTypography.metadata)
                      .foregroundStyle(MemoraPalette.textSecondary)
                  }
                  HStack(spacing: MemoraSpacing.md) {
                    playbackButton("サンプル\(index + 1)を確認", isPlaying: player.isPlaying) {
                      play(sample.url)
                    }
                    .frame(minHeight: MemoraSpacing.touchTarget)
                    Button("サンプル\(index + 1)を削除", role: .destructive) {
                      player.stop()
                      enrollment.removeSample(sample)
                    }
                    .frame(minHeight: MemoraSpacing.touchTarget)
                  }
                  .font(MemoraTypography.secondary)
                }
              }
            }
          }
          .disabled(isGeneratingEmbedding || enrollment.isRecording || enrollment.isPreparing)
          .memoraEnter()
        }

        if enrollment.candidateURL != nil || enrollment.isRecording || isGeneratingEmbedding || !SpeakerModelAssets.isInstalled || consentsToEmbedding || model.speakerProfile != nil {
          consentCard
            .disabled(isGeneratingEmbedding)
            .memoraEnter()
        }

        if let candidate = enrollment.candidateURL, !enrollment.isRecording, !enrollment.isPreparing {
          card {
            VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
              playbackButton(player.isPlaying ? "確認を停止" : "サンプルを確認",
                             isPlaying: player.isPlaying) {
                play(candidate)
              }
              .disabled(isGeneratingEmbedding)
              .frame(minHeight: MemoraSpacing.touchTarget)

              if enrollment.pendingSamples.count < VoiceEnrollmentBuilder.maximumSamples - 1 {
                Button("別のサンプルを追加", icon: .mic, size: 18) {
                  player.stop()
                  saveError = nil
                  if enrollment.queueCandidate() { Task { await enrollment.start() } }
                }
                .disabled(isGeneratingEmbedding || model.isRecording || model.isPreparingCapture || model.isRestoring || model.isStoreProtected)
                .frame(minHeight: MemoraSpacing.touchTarget)
              }

              Button("このサンプルを破棄", role: .destructive) {
                player.stop()
                enrollment.cancel()
              }
              .disabled(isGeneratingEmbedding)
              .frame(minHeight: MemoraSpacing.touchTarget)

              Button("この声を登録", icon: .checkmark, size: 18) {
                registerSamples()
              }
              .disabled(!consentsToEmbedding || !SpeakerModelAssets.isInstalled || isGeneratingEmbedding || model.isRecording || model.isPreparingCapture || model.isRestoring || model.isStoreProtected)
              .frame(minHeight: MemoraSpacing.touchTarget)
            }
            .font(MemoraTypography.body)
          }
          .memoraEnter()
        }
      }
    }
  }

  private var consentCard: some View {
    card {
      VStack(alignment: .leading, spacing: MemoraSpacing.md) {
        Text("保存への同意")
          .font(MemoraTypography.secondary.weight(.semibold))
          .foregroundStyle(MemoraPalette.textPrimary)
        Toggle("話者識別のため、声の特徴量をこのiPhoneに保存することに同意する", isOn: $consentsToEmbedding)
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textPrimary)
        Toggle("最後の登録用音声を残す", isOn: $keepsSample)
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textPrimary)
        Text("音声は初期設定で、特徴量の保存後にすべて削除します。残す場合も最後の1件のみ保存します。特徴量・登録用音声はバックアップやチーム共有の対象外です。複数サンプルはすべて自分だけの声で録音してください。")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
      }
    }
  }

  @ViewBuilder
  private var errorsContent: some View {
    if let reason = enrollment.errorMessage ?? saveError ?? player.errorMessage {
      Text(reason)
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
        .fixedSize(horizontal: false, vertical: true)
        .memoraEnter()
    }
    if model.isRecording || model.isPreparingCapture {
      Text("会話の録音を終えてから声を登録してください。")
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
        .fixedSize(horizontal: false, vertical: true)
        .memoraEnter()
    }
  }

  @ViewBuilder
  private var registeredVoiceContent: some View {
    if let profile = model.voiceProfile {
      card {
        VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
          if let url = VoiceProfileFiles.resolve(profile.fileName), FileManager.default.fileExists(atPath: url.path) {
            playbackButton(player.isPlaying ? "再生を停止" : "登録した声を再生",
                           isPlaying: player.isPlaying) {
              play(url)
            }
            .disabled(enrollment.isRecording || enrollment.isPreparing || isGeneratingEmbedding)
            .frame(minHeight: MemoraSpacing.touchTarget)
          } else {
            Text("音声ファイルが見つかりません。もう一度録音して登録してください。")
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
          }
        }
        .font(MemoraTypography.body)
      }
      .memoraEnter()
    }
  }

  @ViewBuilder
  private var deleteContent: some View {
    if model.speakerProfileReference != nil || model.speakerProfile != nil || model.voiceProfile != nil || SpeakerProfileStore.hasStoredProfile {
      Button(role: .destructive) {
        isDeleteConfirmationPresented = true
      } label: {
        Text("登録した声を削除")
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.danger)
          .frame(maxWidth: .infinity, minHeight: 52)
          .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
      }
      .buttonStyle(MemoraRowButtonStyle())
      .disabled(isGeneratingEmbedding || enrollment.isRecording || enrollment.isPreparing || model.isRestoring || model.isStoreProtected)
      .memoraEnter()
    }
  }

  private var bottomAction: some View {
    VStack(spacing: 0) {
      Group {
        if enrollment.isRecording {
          Button {
            enrollment.finish()
          } label: {
            Label("録音を終了", icon: .stopFill)
              .frame(maxWidth: .infinity)
          }
          .buttonStyle(MemoraButtonStyle(height: 48))
        } else if isGeneratingEmbedding {
          Button("登録処理を中止", role: .cancel) {
            registrationTask?.cancel()
          }
          .frame(maxWidth: .infinity, minHeight: 48)
          .buttonStyle(MemoraButtonStyle(emphasis: .secondary, height: 48))
        } else if enrollment.isPreparing {
          Label("マイクを準備しています…", icon: .mic)
            .font(MemoraTypography.rowTitle)
            .foregroundStyle(MemoraPalette.textSecondary)
            .frame(maxWidth: .infinity, minHeight: 48)
        } else {
          Button {
            player.stop()
            saveError = nil
            Task { await enrollment.start() }
          } label: {
            Label(enrollment.candidateURL != nil || model.voiceProfile != nil ? "もう一度録音" : "録音を開始",
                  icon: .mic)
              .frame(maxWidth: .infinity)
          }
          .buttonStyle(MemoraButtonStyle(height: 48))
          .disabled(model.isRecording || model.isPreparingCapture || model.isRestoring || model.isStoreProtected)
          .accessibilityHint("静かな場所で20〜40秒話してください。音声はこのiPhoneの中だけに置きます。")
          .memoraEnter()
        }
      }
    }
    .padding(.horizontal, MemoraSpacing.xxl)
    .padding(.top, MemoraSpacing.sm)
    .padding(.bottom, MemoraSpacing.sm)
    .background(MemoraPalette.background)
  }

  private func card<Content: View>(@ViewBuilder content: () -> Content) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      content()
    }
    .padding(MemoraSpacing.lg)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
  }

  private func statusLine(_ title: String, value: String) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.md) {
      Text(title)
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textPrimary)
      Spacer(minLength: MemoraSpacing.sm)
      Text(value)
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textSecondary)
    }
  }

  private func playbackButton(_ title: String, isPlaying: Bool, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      Label {
        Text(title)
      } icon: {
        MemoraPlayPauseIcon(isPlaying: isPlaying, size: 18)
      }
    }
  }

  private func play(_ url: URL) {
    if player.isPlaying {
      player.stop()
    } else {
      player.load(url, title: "自分の声のサンプル")
      player.play()
    }
  }

  private func registerSamples() {
    player.stop()
    isGeneratingEmbedding = true
    saveError = nil
    let consentAt = Date.now
    let shouldKeepSample = keepsSample
    var urls = enrollment.pendingSamples.map(\.url)
    if let candidate = enrollment.candidateURL { urls.append(candidate) }
    processingSampleNumber = 1
    processingSampleCount = urls.count
    registrationTask = Task {
      defer { isGeneratingEmbedding = false }
      do {
        try await model.enrollCurrentSpeaker(fileURLs: urls, consentAt: consentAt, keepsSample: shouldKeepSample) { current, total in
          processingSampleNumber = current
          processingSampleCount = total
        }
        enrollment.didSave()
        consentsToEmbedding = false
      } catch is CancellationError {
        saveError = "登録処理を中止しました。サンプルを確認して、もう一度登録できます。"
      } catch {
        saveError = "声の登録を完了できませんでした。\(error.localizedDescription)"
      }
    }
  }
}
