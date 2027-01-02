#if DEBUG
import SwiftUI

/// DEBUG-only simulator controls for battery, elapsed time, interruption and
/// acknowledgement checks. Not compiled into release builds.
struct WatchDebugPanel: View {
  let model: WatchAppModel
  let scale: CGFloat

  var body: some View {
    ZStack {
      WatchPalette.background.ignoresSafeArea()
      ScrollView {
        VStack(spacing: 6 * scale) {
          Text("デバッグ")
            .watchFont(14, weight: .semibold, scale: scale, relativeTo: .headline)
            .foregroundStyle(WatchPalette.textPrimary)
            .padding(.bottom, 2 * scale)
          button("電池18%の確認") { model.debugStartLowBatteryPrompt(percent: 18) }
          button("電池5%の開始画面") { model.debugStartBatteryTooLowPrompt() }
          button("電池5%で停止") { model.debugStartBatteryStopTest() }
          button("2時間の確認") { model.debugStartLongRecordingTest() }
          button("中断の確認") { model.debugStartInterruptionTest() }
          button("15分区切りの確認") { model.debugStartRotationTest() }
          button("空き容量不足の画面") { model.debugShowStorageLowScreen() }
          button("マイク不可の画面") { model.debugShowMicDeniedScreen() }
          button("保存済みの返事を送る") { model.debugSendSavedAcknowledgementForLatestUnsent() }
          button("上書きを解除") { model.debugResetOverrides() }
          button("閉じる") { model.isDebugPanelPresented = false }
        }
        .padding(.horizontal, 10 * scale)
        .padding(.vertical, 12 * scale)
      }
    }
  }

  private func button(_ title: String, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      Text(title)
        .watchFont(12, weight: .semibold, scale: scale, relativeTo: .body)
        .foregroundStyle(WatchPalette.textPrimary)
        .lineLimit(1)
        .minimumScaleFactor(0.75)
        .frame(maxWidth: .infinity, minHeight: 36 * scale)
        .background(WatchPalette.card, in: RoundedRectangle(cornerRadius: 12 * scale, style: .continuous))
    }
    .buttonStyle(.plain)
    .accessibilityLabel(title)
  }
}
#endif
