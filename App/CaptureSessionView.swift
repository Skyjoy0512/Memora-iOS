import SwiftUI

struct CaptureSessionView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize
  @Environment(\.scenePhase) private var scenePhase
  @AppStorage("memora.haptics.enabled") private var hapticsEnabled = true
  @State private var section = CaptureSessionDetails.Section.notes
  @State private var isShowingDetails = false
  @State private var isDiscardConfirmationPresented = false
  @State private var selectedDetent = PresentationDetent.height(400)
  @State private var markerFeedback = 0

  private var isCompact: Bool {
    selectedDetent == .height(400) && !dynamicTypeSize.isAccessibilitySize
  }

  var body: some View {
    Group {
      if isCompact {
        compact
      } else {
        expanded
      }
    }
    .memoraSheet(MemoraSheetConfiguration(
      detents: dynamicTypeSize.isAccessibilitySize ? [.large] : [.height(400), .large]))
    .presentationDetents(
      dynamicTypeSize.isAccessibilitySize ? [.large] : [.height(400), .large],
      selection: $selectedDetent
    )
    .onChange(of: selectedDetent) { _, detent in
      if detent == .large {
        isShowingDetails = true
      } else {
        isShowingDetails = false
      }
    }
    .onChange(of: dynamicTypeSize, initial: true) { _, size in
      selectedDetent = size.isAccessibilitySize ? .large : .height(400)
    }
    .onChange(of: canShowInputMeter, initial: true) { _, visible in
      model.setRecordingMeterVisible(visible)
    }
    .onDisappear { model.setRecordingMeterVisible(false) }
    #if DEBUG
    .task {
      guard DebugUIPreview.isRequested("recording-discard") else { return }
      try? await Task.sleep(for: .milliseconds(700))
      isDiscardConfirmationPresented = true
    }
    #endif
    .fullScreenCover(isPresented: $isDiscardConfirmationPresented) {
      RecordDiscardAlert(
        onContinue: { isDiscardConfirmationPresented = false },
        onDiscard: {
          isDiscardConfirmationPresented = false
          Task { await model.cancelCapture() }
        }
      )
    }
  }

  // MARK: - The 400 pt card

  private var compact: some View {
    VStack(spacing: 0) {
      ZStack {
        Text(model.recordingTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
             ? "新規のレコーディング" : model.recordingTitle)
          .font(MemoraTypography.body.weight(.medium))
          .foregroundStyle(MemoraPalette.textPrimary)
          .lineLimit(1)
          .truncationMode(.tail)
          .padding(.horizontal, MemoraSpacing.page)

        HStack {
          Button { model.isCapturePresented = false } label: {
            Image(icon: .xmark, size: MemoraIconMetrics.glyph)
              .foregroundStyle(MemoraPalette.textPrimary)
              .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
              .memoraGlass(in: Circle(), interactive: true)
              .contentShape(Circle())
          }
          .buttonStyle(.plain)
          .accessibilityLabel("録音画面を閉じる")
          .accessibilityHint("録音は続きます")
          Spacer()
        }
      }
      .padding(.top, MemoraSpacing.sm)

      RecordingTimerText()
        .padding(.top, MemoraSpacing.touchTarget)

      RecordingWaveform()
        .frame(height: MemoraSpacing.xxl)
        .padding(.top, MemoraSpacing.xl)

      Spacer(minLength: MemoraSpacing.md)

      HStack(spacing: MemoraSpacing.xs) {
        Button {
          model.toggleCapturePause()
          InteractionFeedback.shared.send(.selection)
        } label: {
          Text(model.isRecordingPaused ? "再開" : "一時停止")
            .font(MemoraTypography.body.weight(.medium))
            .foregroundStyle(MemoraPalette.textPrimary)
            .frame(maxWidth: .infinity, minHeight: MemoraSpacing.touchTarget)
            .background(MemoraPalette.selection, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(model.isSavingCapture || !model.isRecording)

        Button {
          Task {
            guard model.isRecording, !model.isSavingCapture else { return }
            await model.stopCapture()
            InteractionFeedback.shared.send(model.hasUnsavedRecording ? .error : .success)
          }
        } label: {
          Text(model.isSavingCapture ? "保存中…" : "完了")
            .font(MemoraTypography.body.weight(.medium))
            .foregroundStyle(MemoraPalette.actionLabel)
            .frame(maxWidth: .infinity, minHeight: MemoraSpacing.touchTarget)
            .background(MemoraPalette.action, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(model.isSavingCapture || !model.isRecording)
      }
      .padding(.bottom, MemoraSpacing.xxl)
    }
    .padding(.horizontal, MemoraSpacing.sm)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }

  // MARK: - Expanded editor

  private var expanded: some View {
    VStack(spacing: MemoraSpacing.sm) {
      toolbar
      if isShowingDetails {
        RecordingElapsedLabel(compact: true)
        CaptureSessionDetails(section: $section)
          .frame(maxHeight: .infinity)
        detailsButton
      } else {
        overview
        controls
      }
    }
    .padding(.horizontal, MemoraSpacing.xl)
    .padding(.top, MemoraSpacing.md)
    .padding(.bottom, MemoraSpacing.sm)
  }

  private var canShowInputMeter: Bool {
    // The compact card draws the live waveform, so the level meter must stay
    // active there too. Reduce Motion is about animation, not about hiding the
    // fact that the microphone is receiving sound.
    RecordingMeterPolicy.isActive(isShowingDetails: isShowingDetails,
                                  sceneActive: scenePhase == .active)
  }

  private var toolbar: some View {
    HStack(spacing: MemoraSpacing.sm) {
      Button {
        InteractionFeedback.shared.send(.tap)
        model.isCapturePresented = false
      } label: {
        Label("録音画面を閉じる", icon: .xmark)
          .labelStyle(.iconOnly)
          .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityHint("録音は続きます")

      Spacer()

      markerButton
      Menu {
        Toggle("省電力", isOn: Binding(
          get: { model.recordingPowerMode == .lowPower },
          set: { model.recordingPowerMode = $0 ? .lowPower : .standard }
        ))
        Button("録音を破棄", icon: .trash, role: .destructive) {
          isDiscardConfirmationPresented = true
        }
        .disabled(model.isSavingCapture || !model.isRecording || model.hasUnsavedRecording)
      } label: {
        Label("録音のオプション", icon: .ellipsis)
          .labelStyle(.iconOnly)
          .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityIdentifier("recording.options")
    }
  }

  private var markerButton: some View {
    Button {
      if model.addRecordingMarker() {
        markerFeedback += 1
        AccessibilityNotification.Announcement("重要マークを追加しました。\(model.recordingMarkers.count)件").post()
      }
    } label: {
      HStack(spacing: MemoraSpacing.xs) {
        Image(icon: .flag, size: MemoraIconMetrics.glyph)
        if !model.recordingMarkers.isEmpty {
          Text("\(model.recordingMarkers.count)").font(MemoraTypography.caption.monospacedDigit())
        }
      }
      .frame(minWidth: MemoraSpacing.touchTarget, minHeight: MemoraSpacing.touchTarget)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .disabled(!model.isRecording || model.isRecordingPaused || model.isSavingCapture)
    .accessibilityLabel("重要マークを追加")
    .accessibilityValue("\(model.recordingMarkers.count)件")
    .accessibilityHint(model.isRecordingPaused ? "録音を再開してから追加できます" : "今の録音位置を保存します")
    .sensoryFeedback(.success, trigger: markerFeedback) { _, _ in hapticsEnabled }
  }

  private var overview: some View {
    GeometryReader { geometry in
      ScrollView {
        VStack(spacing: MemoraSpacing.sm) {
          Spacer(minLength: MemoraSpacing.xs)
          RecordingElapsedLabel()
          if canShowInputMeter && model.isRecording && !model.isRecordingPaused
            && !model.recordingConservesResources && !model.isSavingCapture {
            RecordingInputMeter()
          }
          if model.recordingConservesResources {
            Text("省電力動作中")
              .font(MemoraTypography.caption)
              .foregroundStyle(MemoraPalette.textSecondary)
              .accessibilityHint("ライブ認識は休止します。録音品質は変わりません。")
          }
          if let spaceID = model.recordingSpaceID, let space = model.space(id: spaceID) {
            Label("保存先：\(space.name)", icon: .folder)
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
          }
          if let message = model.recordingStatusMessage {
            Label(message, icon: .exclamationmarkTriangle)
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
          }
          Spacer(minLength: MemoraSpacing.xs)
          detailsButton
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity, minHeight: geometry.size.height)
      }
      .scrollBounceBehavior(.basedOnSize)
    }
  }

  private var detailsButton: some View {
    Button {
      withAnimation(reduceMotion ? nil : MemoraMotion.control) {
        isShowingDetails.toggle()
        if !dynamicTypeSize.isAccessibilitySize {
          selectedDetent = isShowingDetails ? .large : .height(400)
        }
      }
    } label: {
      Label(isShowingDetails ? "録音の概要に戻る" : "メモ・文字起こし",
        icon: isShowingDetails ? .chevronDown : .noteText)
        .font(MemoraTypography.secondary)
        .frame(minHeight: MemoraSpacing.touchTarget)
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .foregroundStyle(MemoraPalette.textSecondary)
    .accessibilityIdentifier("recording.details")
  }

  private var controls: some View {
    let layout = dynamicTypeSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(spacing: MemoraSpacing.sm))
      : AnyLayout(HStackLayout(spacing: MemoraSpacing.sm))
    return layout {
      Button {
        model.toggleCapturePause()
        InteractionFeedback.shared.send(.selection)
      } label: {
        Label(model.isRecordingPaused ? "再開" : "一時停止",
          icon: model.isRecordingPaused ? .playFill : .pauseFill)
          .frame(maxWidth: .infinity)
      }
      .buttonStyle(MemoraButtonStyle(emphasis: .secondary))
      .disabled(model.isSavingCapture || !model.isRecording)

      Button {
        Task {
          guard model.isRecording, !model.isSavingCapture else { return }
          await model.stopCapture()
          InteractionFeedback.shared.send(model.hasUnsavedRecording ? .error : .success)
        }
      } label: {
        Text(model.isSavingCapture ? "保存しています…" : "終了して保存")
          .frame(maxWidth: .infinity)
      }
      .buttonStyle(MemoraButtonStyle())
      .disabled(model.isSavingCapture || !model.isRecording)
    }
  }
}
