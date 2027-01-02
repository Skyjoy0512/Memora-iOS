import SwiftUI

struct WatchRootView: View {
  @State private var model = WatchAppRuntime.shared.model
  @Environment(\.isLuminanceReduced) private var luminanceReduced
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.scenePhase) private var scenePhase

  var body: some View {
    GeometryReader { geometry in
      let scale = geometry.size.width / WatchDesign.width
      ZStack {
        WatchPalette.background.ignoresSafeArea()
        if luminanceReduced && model.isRecording {
          WatchWristDownView(model: model, scale: scale)
        } else {
          screen(scale: scale)
        }
        #if DEBUG
        if model.isDebugPanelPresented {
          WatchDebugPanel(model: model, scale: scale)
        }
        #endif
      }
      .frame(width: geometry.size.width, height: geometry.size.height, alignment: .top)
    }
    .ignoresSafeArea()
    .background(WatchPalette.background)
    .onOpenURL { model.handleURL($0) }
    .onAppear {
      model.reduceMotion = reduceMotion
      model.isWristDown = luminanceReduced
      model.onAppear()
    }
    .onChange(of: reduceMotion) { _, value in
      model.reduceMotion = value
    }
    .onChange(of: luminanceReduced) { _, value in
      model.isWristDown = value
    }
    .onChange(of: scenePhase) { _, phase in
      if phase == .active {
        model.handleAppBecameActive()
      }
    }
  }

  @ViewBuilder
  private func screen(scale: CGFloat) -> some View {
    switch model.screen {
    case .main:
      WatchMainView(model: model, scale: scale)
    case .recording:
      WatchRecordingView(model: model, scale: scale)
    case .confirm:
      WatchConfirmView(model: model, scale: scale)
    case .saving:
      WatchSavingView(model: model, scale: scale)
    case .saved:
      WatchSavedView(model: model, scale: scale)
    case .list:
      WatchListView(model: model, scale: scale)
    case .interrupted:
      WatchInterruptedView(model: model, scale: scale)
    case .micUnavailable:
      WatchMicUnavailableView(model: model, scale: scale)
    case .lowBattery(let percent):
      WatchLowBatteryView(model: model, scale: scale, percent: percent)
    case .batteryTooLow(let percent):
      WatchBatteryTooLowView(model: model, scale: scale, percent: percent)
    case .batteryStopped(let duration):
      WatchStoppedView(model: model, scale: scale, duration: duration, reason: .battery)
    case .storageLowBefore:
      WatchStorageLowView(model: model, scale: scale)
    case .storageStopped(let duration):
      WatchStoppedView(model: model, scale: scale, duration: duration, reason: .storage)
    case .longRecording:
      WatchLongRecordingView(model: model, scale: scale)
    case .saveFailed:
      WatchSaveFailedView(model: model, scale: scale)
    case .saveUnreadable:
      WatchSaveUnreadableView(model: model, scale: scale)
    case .startFailed:
      WatchStartFailedView(model: model, scale: scale)
    }
  }
}

// MARK: - Shared controls

struct WatchActionButton: View {
  enum Kind {
    case primary(dot: Bool)
    case secondary
  }

  let title: String
  let kind: Kind
  let scale: CGFloat
  var compact = false
  let action: () -> Void

  private var height: CGFloat {
    max(44, (compact ? 44 : 46) * scale)
  }

  private var backgroundColor: Color {
    switch kind {
    case .primary: WatchPalette.buttonPrimary
    case .secondary: WatchPalette.buttonSecondary
    }
  }

  private var textColor: Color {
    switch kind {
    case .primary: WatchPalette.buttonPrimaryText
    case .secondary: WatchPalette.buttonSecondaryText
    }
  }

  private var showsDot: Bool {
    if case .primary(let dot) = kind { return dot }
    return false
  }

  var body: some View {
    Button(action: action) {
      HStack(spacing: 7 * scale) {
        if showsDot {
          Circle()
            .fill(WatchPalette.buttonRecordingDot)
            .frame(width: 12 * scale, height: 12 * scale)
            .accessibilityHidden(true)
        }
        Text(title)
          .watchFont(16, weight: .semibold, scale: scale, relativeTo: .body)
          .lineLimit(1)
          .minimumScaleFactor(0.75)
      }
      .foregroundStyle(textColor)
      .frame(maxWidth: .infinity, minHeight: height)
      .background(backgroundColor, in: RoundedRectangle(cornerRadius: height / 2, style: .continuous))
      .contentShape(RoundedRectangle(cornerRadius: height / 2, style: .continuous))
    }
    .buttonStyle(.plain)
    .accessibilityLabel(title)
  }
}

// MARK: - Main

struct WatchMainView: View {
  let model: WatchAppModel
  let scale: CGFloat

  var body: some View {
    VStack(spacing: 0) {
      HStack {
        #if DEBUG
        Text("Memora")
          .watchFont(15, weight: .semibold, scale: scale, relativeTo: .headline)
          .foregroundStyle(WatchPalette.textPrimary)
          .onTapGesture(count: 3) { model.isDebugPanelPresented = true }
        #else
        Text("Memora")
          .watchFont(15, weight: .semibold, scale: scale, relativeTo: .headline)
          .foregroundStyle(WatchPalette.textPrimary)
        #endif
        Spacer()
      }
      .padding(.horizontal, 20 * scale)
      .padding(.top, 15 * scale)
      .frame(height: 38 * scale, alignment: .topLeading)

      VStack(spacing: 7 * scale) {
        HStack {
          Spacer()
          MemoraSymbol(width: 110 * scale, style: .white, variant: .full)
          Spacer()
        }
        .frame(maxHeight: .infinity)

        WatchActionButton(title: "録音する", kind: .primary(dot: true), scale: scale) {
          model.requestStartFromMain()
        }

        Button {
          model.openList()
        } label: {
          Text("未送信 \(model.unsentCount)件")
            .watchFont(14, scale: scale, relativeTo: .body)
            .foregroundStyle(WatchPalette.textSecondary)
            .frame(maxWidth: .infinity, minHeight: max(44, 44 * scale))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("未送信 \(model.unsentCount)件")
        .accessibilityHint("録音の一覧を開きます")
      }
      .padding(.horizontal, 12 * scale)
      .padding(.top, 4 * scale)
      .padding(.bottom, 14 * scale)
    }
  }
}

// MARK: - Recording

struct WatchRecordingView: View {
  let model: WatchAppModel
  let scale: CGFloat

  var body: some View {
    ZStack(alignment: .top) {
      WatchRecordingRing(baseElapsed: model.elapsed, level: model.voiceLevel)
        .frame(maxWidth: .infinity, maxHeight: .infinity)

      VStack(spacing: 2 * scale) {
        Text(WatchFormat.elapsed(model.elapsed))
          .watchFont(34, weight: .medium, scale: scale, relativeTo: .largeTitle)
          .monospacedDigit()
          .foregroundStyle(WatchPalette.textPrimary)
          .lineLimit(1)
          .minimumScaleFactor(0.55)
        Text("押して終える")
          .watchFont(13, scale: scale, relativeTo: .body)
          .foregroundStyle(WatchPalette.textSecondary)
      }
      .padding(.horizontal, 44 * scale)
      .frame(maxWidth: .infinity)
      .frame(height: 90 * scale)
      .padding(.top, 81 * scale)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .contentShape(Rectangle())
    .onTapGesture {
      model.showConfirm()
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("録音中")
    .accessibilityValue(WatchFormat.elapsed(model.elapsed))
    .accessibilityHint("押すと、録音を終えるか確認します")
    .accessibilityAddTraits(.isButton)
    .accessibilityAction(named: "録音を終える") {
      model.showConfirm()
    }
  }
}

/// The always-on, wrist-down recording screen: the line stops in dim gray and
/// a single red dot marks that recording is still running.
struct WatchWristDownView: View {
  let model: WatchAppModel
  let scale: CGFloat

  private var statusText: String {
    if model.screen == .longRecording || model.elapsed >= 7_200 {
      return "まだ録音中です"
    }
    return "録音を続けています"
  }

  var body: some View {
    ZStack(alignment: .top) {
      WatchStaticRing(color: WatchPalette.ringDim, level: 0.58)
        .frame(maxWidth: .infinity, maxHeight: .infinity)

      VStack(spacing: 2 * scale) {
        Circle()
          .fill(WatchPalette.wristDownDot)
          .frame(width: 10 * scale, height: 10 * scale)
          .padding(.bottom, 3 * scale)
          .accessibilityHidden(true)
        Text(WatchFormat.minutes(model.elapsed))
          .watchFont(34, weight: .medium, scale: scale, relativeTo: .largeTitle)
          .monospacedDigit()
          .foregroundStyle(WatchPalette.wristDownText)
          .lineLimit(1)
          .minimumScaleFactor(0.55)
        Text(statusText)
          .watchFont(12, scale: scale, relativeTo: .body)
          .foregroundStyle(WatchPalette.textSecondary)
          .multilineTextAlignment(.center)
      }
      .padding(.horizontal, 44 * scale)
      .frame(maxWidth: .infinity)
      .frame(height: 90 * scale)
      .padding(.top, 81 * scale)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("録音中")
    .accessibilityValue("\(WatchFormat.elapsed(model.elapsed))、\(statusText)")
  }
}

struct WatchConfirmView: View {
  let model: WatchAppModel
  let scale: CGFloat

  var body: some View {
    VStack(spacing: 0) {
      Color.clear.frame(height: 38 * scale)
      VStack(spacing: 7 * scale) {
        Text("録音を終えますか")
          .watchFont(18, weight: .semibold, scale: scale, relativeTo: .title3)
          .foregroundStyle(WatchPalette.textPrimary)
          .multilineTextAlignment(.center)
          .lineLimit(2)
        Text(WatchFormat.elapsed(model.elapsed))
          .watchFont(16, scale: scale, relativeTo: .body)
          .monospacedDigit()
          .foregroundStyle(WatchPalette.textSecondary)
        Spacer(minLength: 0)
        WatchActionButton(title: "終了して保存", kind: .primary(dot: false), scale: scale) {
          model.finishRecording()
        }
        WatchActionButton(title: "録音を続ける", kind: .secondary, scale: scale) {
          model.continueRecording()
        }
      }
      .padding(.horizontal, 12 * scale)
      .padding(.top, 4 * scale)
      .padding(.bottom, 14 * scale)
    }
  }
}

// MARK: - Saving and saved

struct WatchSavingView: View {
  let model: WatchAppModel
  let scale: CGFloat

  var body: some View {
    WatchSavingRing(start: model.savingStart, saved: true)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .accessibilityElement(children: .ignore)
      .accessibilityLabel("Watchに保存しています")
  }
}

struct WatchSavedView: View {
  let model: WatchAppModel
  let scale: CGFloat

  var body: some View {
    ZStack(alignment: .top) {
      WatchSavedMark()
        .frame(maxWidth: .infinity, maxHeight: .infinity)

      VStack(spacing: 2 * scale) {
        Text("Watchに保存しました")
          .watchFont(17, weight: .semibold, scale: scale, relativeTo: .title3)
          .foregroundStyle(WatchPalette.textPrimary)
          .multilineTextAlignment(.center)
        Text("iPhoneへ自動で送ります。")
          .watchFont(14, scale: scale, relativeTo: .body)
          .foregroundStyle(WatchPalette.textSecondary)
          .multilineTextAlignment(.center)
      }
      .padding(.horizontal, 12 * scale)
      .padding(.top, 131 * scale)
      .frame(maxWidth: .infinity)

      WatchActionButton(title: "閉じる", kind: .secondary, scale: scale) {
        model.closeSaved()
      }
      .padding(.horizontal, 12 * scale)
      .padding(.top, 188 * scale)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .accessibilityElement(children: .contain)
  }
}

// MARK: - List

struct WatchListView: View {
  let model: WatchAppModel
  let scale: CGFloat

  var body: some View {
    VStack(spacing: 0) {
      HStack {
        Button {
          model.backToMain()
        } label: {
          Text("‹ 録音")
            .watchFont(15, weight: .semibold, scale: scale, relativeTo: .headline)
            .foregroundStyle(WatchPalette.textPrimary)
            .frame(minHeight: 32 * scale)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("戻る")
        Spacer()
      }
      .padding(.horizontal, 20 * scale)
      .padding(.top, 15 * scale)
      .frame(height: 38 * scale, alignment: .topLeading)

      ScrollView {
        VStack(spacing: 7 * scale) {
          if model.recordings.isEmpty {
            Text("録音はまだありません")
              .watchFont(13, scale: scale, relativeTo: .body)
              .foregroundStyle(WatchPalette.textSecondary)
              .frame(maxWidth: .infinity, minHeight: 88 * scale)
          } else {
            ForEach(model.recordings) { recording in
              WatchRecordingRow(recording: recording, model: model, scale: scale)
            }
          }
        }
        .padding(.horizontal, 12 * scale)
        .padding(.top, 4 * scale)
        .padding(.bottom, 14 * scale)
      }
    }
  }
}

private struct WatchRecordingRow: View {
  let recording: WatchRecording
  let model: WatchAppModel
  let scale: CGFloat

  private var status: WatchTransferStatus {
    model.status(for: recording)
  }

  private var hasReadableParts: Bool {
    recording.parts.contains(where: \.isReadable)
  }

  private var hasUnreadableParts: Bool {
    recording.parts.contains { !$0.isReadable }
  }

  private var isUnreadableOnly: Bool {
    !recording.parts.isEmpty && !hasReadableParts
  }

  private var statusText: String {
    if isUnreadableOnly { return "音声を読み込めませんでした" }
    switch status {
    case .saved: return "iPhoneに保存済み"
    case .sending: return "iPhoneへ送っています"
    case .waiting: return "iPhoneを待っています"
    }
  }

  private var statusColor: Color {
    if isUnreadableOnly { return WatchPalette.wristDownDot }
    return status == .saved ? WatchPalette.success : WatchPalette.textSecondary
  }

  private var detailWarning: String? {
    hasReadableParts && hasUnreadableParts ? "読めない区切りがあります" : nil
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 2 * scale) {
      Text("\(WatchFormat.listStart(recording.startedAt)) · \(WatchFormat.listDuration(recording.totalDuration))")
        .watchFont(15, weight: .semibold, scale: scale, relativeTo: .headline)
        .foregroundStyle(WatchPalette.textPrimary)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
      Text(statusText)
        .watchFont(13, scale: scale, relativeTo: .body)
        .foregroundStyle(statusColor)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
      if let detailWarning {
        Text(detailWarning)
          .watchFont(11.5, scale: scale, relativeTo: .caption)
          .foregroundStyle(WatchPalette.wristDownDot)
          .lineLimit(1)
          .minimumScaleFactor(0.7)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(.vertical, 8 * scale)
    .padding(.horizontal, 12 * scale)
    .background(WatchPalette.card, in: RoundedRectangle(cornerRadius: 15 * scale, style: .continuous))
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("\(WatchFormat.listStart(recording.startedAt))、\(WatchFormat.listDuration(recording.totalDuration))、\(statusText)\(detailWarning.map { "、\($0)" } ?? "")")
  }
}

// MARK: - Interrupted, microphone and battery screens

struct WatchInterruptedView: View {
  let model: WatchAppModel
  let scale: CGFloat

  var body: some View {
    VStack(spacing: 0) {
      Color.clear.frame(height: 17 * scale)
      VStack(spacing: 5 * scale) {
        WatchInterruptedIllustration(scale: scale)
        Text("録音が止まりました")
          .watchFont(17, weight: .semibold, scale: scale, relativeTo: .title3)
          .foregroundStyle(WatchPalette.textPrimary)
          .multilineTextAlignment(.center)
        Text("\(WatchFormat.elapsed(model.elapsed))まで残っています。")
          .watchFont(13.5, scale: scale, relativeTo: .body)
          .foregroundStyle(WatchPalette.textSecondary)
          .monospacedDigit()
          .multilineTextAlignment(.center)
        Spacer(minLength: 0)
        WatchActionButton(title: "録音を続ける", kind: .primary(dot: true), scale: scale, compact: true) {
          model.resumeRecording()
        }
        WatchActionButton(title: "終了して保存", kind: .secondary, scale: scale, compact: true) {
          model.finishRecording()
        }
      }
      .padding(.horizontal, 12 * scale)
      .padding(.bottom, 14 * scale)
    }
  }
}

struct WatchMicUnavailableView: View {
  let model: WatchAppModel
  let scale: CGFloat

  var body: some View {
    VStack(spacing: 0) {
      Color.clear.frame(height: 20 * scale)
      VStack(spacing: 5 * scale) {
        WatchMicIllustration(scale: scale)
        Text("マイクを使えません")
          .watchFont(17, weight: .semibold, scale: scale, relativeTo: .title3)
          .foregroundStyle(WatchPalette.textPrimary)
          .multilineTextAlignment(.center)
        Text("Watchの設定で\nMemoraのマイクを\nオンにしてください。")
          .watchFont(13.5, scale: scale, relativeTo: .body)
          .foregroundStyle(WatchPalette.textSecondary)
          .multilineTextAlignment(.center)
        Spacer(minLength: 0)
        WatchActionButton(title: "閉じる", kind: .secondary, scale: scale) {
          model.closeMicUnavailable()
        }
      }
      .padding(.horizontal, 12 * scale)
      .padding(.bottom, 14 * scale)
    }
  }
}

struct WatchLowBatteryView: View {
  let model: WatchAppModel
  let scale: CGFloat
  let percent: Int

  var body: some View {
    VStack(spacing: 0) {
      Color.clear.frame(height: 17 * scale)
      VStack(spacing: 5 * scale) {
        WatchBatteryIllustration(targetLevel: 0.18, scale: scale)
        Text("電池が残り\(percent)%です")
          .watchFont(17, weight: .semibold, scale: scale, relativeTo: .title3)
          .foregroundStyle(WatchPalette.textPrimary)
          .monospacedDigit()
          .multilineTextAlignment(.center)
        Text("切れる前に保存します。")
          .watchFont(13.5, scale: scale, relativeTo: .body)
          .foregroundStyle(WatchPalette.textSecondary)
          .multilineTextAlignment(.center)
        Spacer(minLength: 0)
        WatchActionButton(title: "録音する", kind: .primary(dot: true), scale: scale, compact: true) {
          model.startAfterLowBatteryApproval()
        }
        WatchActionButton(title: "やめる", kind: .secondary, scale: scale, compact: true) {
          model.cancelLowBatteryStart()
        }
      }
      .padding(.horizontal, 12 * scale)
      .padding(.bottom, 14 * scale)
    }
  }
}

struct WatchBatteryTooLowView: View {
  let model: WatchAppModel
  let scale: CGFloat
  let percent: Int

  var body: some View {
    VStack(spacing: 0) {
      Color.clear.frame(height: 22 * scale)
      VStack(spacing: 5 * scale) {
        WatchBatteryIllustration(targetLevel: 0.05, scale: scale)
        Text("電池が残り\(percent)%です")
          .watchFont(17, weight: .semibold, scale: scale, relativeTo: .title3)
          .foregroundStyle(WatchPalette.textPrimary)
          .monospacedDigit()
          .multilineTextAlignment(.center)
        Text("電池が残り少ないため、\n録音を始められません。\n充電してから、もう一度お試しください。")
          .watchFont(13.5, scale: scale, relativeTo: .body)
          .foregroundStyle(WatchPalette.textSecondary)
          .multilineTextAlignment(.center)
        Spacer(minLength: 0)
        WatchActionButton(title: "閉じる", kind: .secondary, scale: scale, compact: true) {
          model.closeBatteryTooLow()
        }
      }
      .padding(.horizontal, 12 * scale)
      .padding(.bottom, 14 * scale)
    }
  }
}

struct WatchStoppedView: View {
  enum Reason {
    case battery
    case storage
  }

  let model: WatchAppModel
  let scale: CGFloat
  let duration: TimeInterval
  let reason: Reason

  private var detail: String {
    let lead = reason == .battery ? "電池が残り少ないため、" : "空き容量が足りないため、"
    return "\(lead)\n\(WatchFormat.stopRemainder(duration))までを\nWatchに保存しました。"
  }

  var body: some View {
    VStack(spacing: 0) {
      Color.clear.frame(height: 22 * scale)
      VStack(spacing: 5 * scale) {
        WatchBatteryIllustration(targetLevel: 0.05, scale: scale)
        Text("録音を止めました")
          .watchFont(17, weight: .semibold, scale: scale, relativeTo: .title3)
          .foregroundStyle(WatchPalette.textPrimary)
          .multilineTextAlignment(.center)
        Text(detail)
          .watchFont(13.5, scale: scale, relativeTo: .body)
          .foregroundStyle(WatchPalette.textSecondary)
          .monospacedDigit()
          .multilineTextAlignment(.center)
        Spacer(minLength: 0)
        WatchActionButton(title: "閉じる", kind: .secondary, scale: scale, compact: true) {
          if reason == .battery {
            model.closeBatteryStopped()
          } else {
            model.closeStorageStopped()
          }
        }
      }
      .padding(.horizontal, 12 * scale)
      .padding(.bottom, 14 * scale)
    }
  }
}

struct WatchLongRecordingView: View {
  let model: WatchAppModel
  let scale: CGFloat

  var body: some View {
    VStack(spacing: 0) {
      Color.clear.frame(height: 17 * scale)
      VStack(spacing: 5 * scale) {
        WatchLongRecordingIllustration(scale: scale)
        Text("まだ録音中です")
          .watchFont(17, weight: .semibold, scale: scale, relativeTo: .title3)
          .foregroundStyle(WatchPalette.textPrimary)
          .multilineTextAlignment(.center)
        Text(WatchFormat.hoursElapsed(model.elapsed))
          .watchFont(13.5, scale: scale, relativeTo: .body)
          .foregroundStyle(WatchPalette.textSecondary)
          .monospacedDigit()
        Spacer(minLength: 0)
        WatchActionButton(title: "録音を続ける", kind: .primary(dot: false), scale: scale, compact: true) {
          model.continueFromLongReminder()
        }
        WatchActionButton(title: "終了して保存", kind: .secondary, scale: scale, compact: true) {
          model.finishRecording()
        }
      }
      .padding(.horizontal, 12 * scale)
      .padding(.bottom, 14 * scale)
    }
  }
}

struct WatchStorageLowView: View {
  let model: WatchAppModel
  let scale: CGFloat

  var body: some View {
    VStack(spacing: 0) {
      Spacer(minLength: 0)
      VStack(spacing: 5 * scale) {
        Text("空き容量が足りません")
          .watchFont(17, weight: .semibold, scale: scale, relativeTo: .title3)
          .foregroundStyle(WatchPalette.textPrimary)
          .multilineTextAlignment(.center)
        Text("録音を始められません。\nWatchの空き容量を増やしてから、\nもう一度お試しください。")
          .watchFont(13.5, scale: scale, relativeTo: .body)
          .foregroundStyle(WatchPalette.textSecondary)
          .multilineTextAlignment(.center)
      }
      .padding(.horizontal, 12 * scale)
      Spacer(minLength: 0)
      WatchActionButton(title: "閉じる", kind: .secondary, scale: scale) {
        model.closeStorageLow()
      }
      .padding(.horizontal, 12 * scale)
      .padding(.bottom, 14 * scale)
    }
  }
}

struct WatchSaveFailedView: View {
  let model: WatchAppModel
  let scale: CGFloat

  var body: some View {
    VStack(spacing: 0) {
      Spacer(minLength: 0)
      VStack(spacing: 5 * scale) {
        Text("保存できませんでした")
          .watchFont(17, weight: .semibold, scale: scale, relativeTo: .title3)
          .foregroundStyle(WatchPalette.textPrimary)
          .multilineTextAlignment(.center)
        Text("録音はWatchに残っています。\nもう一度お試しください。")
          .watchFont(13.5, scale: scale, relativeTo: .body)
          .foregroundStyle(WatchPalette.textSecondary)
          .multilineTextAlignment(.center)
      }
      .padding(.horizontal, 12 * scale)
      Spacer(minLength: 0)
      VStack(spacing: 7 * scale) {
        WatchActionButton(title: "もう一度保存する", kind: .primary(dot: false), scale: scale, compact: true) {
          model.retrySave()
        }
        WatchActionButton(title: "閉じる", kind: .secondary, scale: scale, compact: true) {
          model.closeSaveFailure()
        }
      }
      .padding(.horizontal, 12 * scale)
      .padding(.bottom, 14 * scale)
    }
  }
}

struct WatchSaveUnreadableView: View {
  let model: WatchAppModel
  let scale: CGFloat

  var body: some View {
    VStack(spacing: 0) {
      Spacer(minLength: 0)
      VStack(spacing: 5 * scale) {
        Text("音声を読み込めませんでした")
          .watchFont(17, weight: .semibold, scale: scale, relativeTo: .title3)
          .foregroundStyle(WatchPalette.textPrimary)
          .multilineTextAlignment(.center)
        Text("録音はWatchに残っています。\n録音を続けるか、閉じてください。")
          .watchFont(13.5, scale: scale, relativeTo: .body)
          .foregroundStyle(WatchPalette.textSecondary)
          .multilineTextAlignment(.center)
      }
      .padding(.horizontal, 12 * scale)
      Spacer(minLength: 0)
      VStack(spacing: 7 * scale) {
        WatchActionButton(title: "録音を続ける", kind: .primary(dot: true), scale: scale, compact: true) {
          model.resumeRecording()
        }
        WatchActionButton(title: "閉じる", kind: .secondary, scale: scale, compact: true) {
          model.closeSaveUnreadable()
        }
      }
      .padding(.horizontal, 12 * scale)
      .padding(.bottom, 14 * scale)
    }
  }
}

struct WatchStartFailedView: View {
  let model: WatchAppModel
  let scale: CGFloat

  var body: some View {
    VStack(spacing: 0) {
      Spacer(minLength: 0)
      VStack(spacing: 5 * scale) {
        Text("録音を開始できませんでした")
          .watchFont(17, weight: .semibold, scale: scale, relativeTo: .title3)
          .foregroundStyle(WatchPalette.textPrimary)
          .multilineTextAlignment(.center)
        Text("Watchの状態を確認して、\nもう一度お試しください。")
          .watchFont(13.5, scale: scale, relativeTo: .body)
          .foregroundStyle(WatchPalette.textSecondary)
          .multilineTextAlignment(.center)
      }
      .padding(.horizontal, 12 * scale)
      Spacer(minLength: 0)
      WatchActionButton(title: "閉じる", kind: .secondary, scale: scale, compact: true) {
        model.closeStartFailed()
      }
      .padding(.horizontal, 12 * scale)
      .padding(.bottom, 14 * scale)
    }
  }
}
