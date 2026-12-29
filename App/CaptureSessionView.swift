import SwiftUI

struct CaptureSessionView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize
  @Environment(\.scenePhase) private var scenePhase
  @State private var section = CaptureSessionDetails.Section.notes
  @State private var isShowingDetails = false
  @State private var isDiscardConfirmationPresented = false
  @State private var selectedDetent = PresentationDetent.height(430)
  /// One local history shared by the compact, overview and detail leaves.
  @State private var waveformHistory = Array(repeating: 0.0, count: 56)

  private static let compactHeight: CGFloat = 430
  private static let compactStatusGap = MemoraSpacing.page + MemoraSpacing.md

  private var isCompact: Bool {
    selectedDetent == .height(Self.compactHeight) && !dynamicTypeSize.isAccessibilitySize
  }

  private var isQuiet: Bool {
    model.isRecordingQuiet && model.isRecording && !model.isRecordingPaused && !model.isSavingCapture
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
      detents: dynamicTypeSize.isAccessibilitySize ? [.large] : [.height(Self.compactHeight), .large],
      background: MemoraPalette.card))
    .presentationDetents(
      dynamicTypeSize.isAccessibilitySize ? [.large] : [.height(Self.compactHeight), .large],
      selection: $selectedDetent
    )
    .memoraScreenEntrance()
    .onChange(of: selectedDetent) { _, detent in
      if detent == .height(Self.compactHeight) {
        isShowingDetails = false
      }
    }
    .onChange(of: dynamicTypeSize, initial: true) { _, size in
      selectedDetent = size.isAccessibilitySize ? .large : .height(Self.compactHeight)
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

  private var displayTitle: String {
    let trimmed = model.recordingTitle.trimmingCharacters(in: .whitespacesAndNewlines)
    return trimmed.isEmpty ? "新しい録音" : trimmed
  }

  // MARK: - The compact card

  private var compact: some View {
    VStack(spacing: 0) {
      ZStack {
        Text(displayTitle)
          .font(MemoraTypography.rowTitle)
          .foregroundStyle(MemoraPalette.textPrimary)
          .lineLimit(1)
          .truncationMode(.tail)
          .padding(.horizontal, MemoraSpacing.page)
          .memoraEnter()

        HStack {
          Button { model.isCapturePresented = false } label: {
            Image(icon: .xmark, size: 21)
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
        .memoraEnter()
      }
      .padding(.top, MemoraSpacing.lg)

      RecordingElapsedLabel(history: $waveformHistory, style: .compactCard)
        .padding(.top, Self.compactStatusGap)
        .memoraEnter()

      compactVoiceLine
        .padding(.top, MemoraSpacing.group)
        .memoraEnter()

      if isQuiet {
        CaptureQuietNotice()
          .padding(.top, MemoraSpacing.sm)
          .transition(.offset(y: 6).combined(with: .opacity))
      }

      Spacer(minLength: MemoraSpacing.md)

      controls
        .memoraEnter()
    }
    .padding(.horizontal, MemoraSpacing.screen)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .animation(reduceMotion ? nil : .easeOut(duration: 0.26).delay(0.5), value: isQuiet)
  }

  private var compactVoiceLine: some View {
    Group {
      if model.isSavingCapture {
        MemoraGatheringLine()
          .frame(maxWidth: 300)
          .frame(height: 75)
      } else {
        RecordingWaveform(history: $waveformHistory)
          .frame(maxWidth: 300)
          .frame(height: 75)
          .memoraLineIn()
          .opacity(isQuiet ? 0.4 : 1)
          .scaleEffect(x: 1, y: isQuiet ? 0.03 : 1, anchor: .center)
          .animation(reduceMotion ? nil : .easeOut(duration: 0.40), value: isQuiet)
      }
    }
  }

  // MARK: - Expanded editor

  private var expanded: some View {
    VStack(spacing: MemoraSpacing.sm) {
      toolbar
      if isShowingDetails {
        RecordingElapsedLabel(history: $waveformHistory, style: .details)
          .padding(.top, MemoraSpacing.xs)
          .memoraEnter()
        CaptureSessionDetails(section: $section)
          .frame(maxHeight: .infinity)
        detailsButton
      } else {
        overview
        controls
      }
    }
    .padding(.horizontal, MemoraSpacing.screen)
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
        model.isCapturePresented = false
      } label: {
        Image(icon: .xmark, size: 21)
          .foregroundStyle(MemoraPalette.textPrimary)
          .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel("録音画面を閉じる")
      .accessibilityHint("録音は続きます")

      Spacer()

      markerButton
      Menu {
        Toggle("省電力", isOn: Binding(
          get: { model.recordingPowerMode == .lowPower },
          set: { model.recordingPowerMode = $0 ? .lowPower : .standard }
        ))
        .toggleStyle(.button)
        Button("録音を破棄", icon: .trash, role: .destructive) {
          isDiscardConfirmationPresented = true
        }
        .disabled(model.isSavingCapture || !model.isRecording || model.hasUnsavedRecording)
      } label: {
        Image(icon: .ellipsis, size: 21)
          .foregroundStyle(MemoraPalette.textPrimary)
          .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel("録音のオプション")
      .accessibilityIdentifier("recording.options")
    }
    .foregroundStyle(MemoraPalette.textPrimary)
  }

  private var markerButton: some View {
    Button {
      if model.addRecordingMarker() {
        AccessibilityNotification.Announcement("重要マークを追加しました。\(model.recordingMarkers.count)件").post()
      }
    } label: {
      HStack(spacing: MemoraSpacing.xs) {
        MemoraFlagMark(count: model.recordingMarkers.count, size: 21)
        if !model.recordingMarkers.isEmpty {
          Text("\(model.recordingMarkers.count)")
            .font(MemoraTypography.metadata.monospacedDigit())
            .foregroundStyle(MemoraPalette.textPrimary)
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
  }

  private var overview: some View {
    GeometryReader { geometry in
      ScrollView {
        VStack(spacing: 0) {
          Spacer(minLength: MemoraSpacing.lg)
          Text(displayTitle)
            .memoraDrawingTitle()
            .foregroundStyle(MemoraPalette.textPrimary)
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.bottom, MemoraSpacing.xxl)
            .memoraEnter()
          RecordingElapsedLabel(history: $waveformHistory, style: .overview)
            .memoraEnter()
          overviewVoiceLine
            .padding(.top, MemoraSpacing.xl)
            .memoraEnter()
          if model.isRecording, !model.isRecordingPaused, !model.isSavingCapture, !isQuiet {
            RecordingLatestWords(service: model.realtimeTranscriber)
              .padding(.top, MemoraSpacing.xl)
          }
          if isQuiet {
            CaptureQuietNotice()
              .padding(.top, MemoraSpacing.sm)
              .transition(.offset(y: 6).combined(with: .opacity))
          }
          if model.recordingConservesResources {
            Text("省電力動作中")
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
              .accessibilityHint("ライブ認識は休止します。録音品質は変わりません。")
              .padding(.top, MemoraSpacing.md)
          }
          if let spaceID = model.recordingSpaceID, let space = model.space(id: spaceID) {
            HStack(spacing: MemoraSpacing.xs) {
              Image(icon: .folder, size: 16)
                .accessibilityHidden(true)
              Text("保存先：\(space.name)")
            }
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .padding(.top, MemoraSpacing.xxl)
          }
          if let message = model.recordingInterruptionMessage {
            Label(message, icon: .exclamationmarkTriangle)
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
              .fixedSize(horizontal: false, vertical: true)
              .padding(.top, MemoraSpacing.sm)
          }
          Spacer(minLength: MemoraSpacing.lg)
          detailsButton
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity, minHeight: geometry.size.height)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.26).delay(0.5), value: isQuiet)
      }
      .scrollBounceBehavior(.basedOnSize)
    }
  }

  private var overviewVoiceLine: some View {
    Group {
      if model.isSavingCapture {
        MemoraGatheringLine()
          .frame(maxWidth: 340)
          .frame(height: 85)
      } else {
        RecordingWaveform(history: $waveformHistory)
          .frame(maxWidth: 340)
          .frame(height: 85)
          .memoraLineIn()
          .opacity(isQuiet ? 0.4 : 1)
          .scaleEffect(x: 1, y: isQuiet ? 0.03 : 1, anchor: .center)
          .animation(reduceMotion ? nil : .easeOut(duration: 0.40), value: isQuiet)
      }
    }
  }

  private var detailsButton: some View {
    Button {
      withAnimation(reduceMotion ? nil : MemoraMotion.control) {
        isShowingDetails.toggle()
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
      : AnyLayout(HStackLayout(spacing: MemoraSpacing.md))
    return layout {
      Button {
        model.toggleCapturePause()
      } label: {
        Text(model.isRecordingPaused ? "再開" : "一時停止")
      }
      .buttonStyle(RecordingActionButtonStyle(emphasis: .secondary))
      .disabled(model.isSavingCapture || !model.isRecording)

      Button {
        Task {
          guard model.isRecording, !model.isSavingCapture else { return }
          await model.stopCapture()
          InteractionFeedback.shared.send(model.hasUnsavedRecording ? .error : .success)
        }
      } label: {
        Text(model.isSavingCapture ? "保存しています…" : "終了して保存")
      }
      .buttonStyle(RecordingActionButtonStyle())
      .disabled(model.isSavingCapture || !model.isRecording)
    }
  }
}

/// The small plate when the microphones hear no speech for a while. The mic
/// tilts once (−14° → 12° → −8° → 5° → 0°), never the recording itself.
private struct CaptureQuietNotice: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var tilt = 0.0
  @State private var hasAnimated = false

  var body: some View {
    HStack(spacing: MemoraSpacing.xs) {
      Image(icon: .mic, size: 16)
        .foregroundStyle(MemoraPalette.textSecondary)
        .rotationEffect(.degrees(tilt))
      Text("声が入っていません")
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
    }
    .padding(.horizontal, MemoraSpacing.md)
    .frame(minHeight: MemoraIconMetrics.slot)
    .background(MemoraPalette.selection, in: Capsule())
    .accessibilityElement(children: .combine)
    .onAppear {
      guard !hasAnimated, !reduceMotion else { return }
      hasAnimated = true
      Task { @MainActor in
        let angles: [Double] = [-14, 12, -8, 5, 0]
        let step = 0.49 / Double(angles.count - 1)
        for angle in angles {
          withAnimation(reduceMotion ? nil : .easeInOut(duration: step)) { tilt = angle }
          try? await Task.sleep(for: .seconds(step))
        }
      }
    }
  }
}
