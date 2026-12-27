#if DEBUG
import SwiftUI

/// Live parameter and lifecycle controls for the DEBUG-only Motion Lab.
struct IntelligenceMotionLabInspector: View {
  var controller: IntelligenceMotionController
  @Binding var appearance: IntelligenceMotionConfiguration.Appearance
  @Binding var stage: IntelligenceMotionLabStage
  var onPlay: () -> Void
  var onPause: () -> Void
  var onRestart: () -> Void
  var onThinking: () -> Void
  var onStreaming: () -> Void
  var onFinish: () -> Void
  var onCancel: () -> Void

  @Environment(\.dismiss) private var dismiss

  var body: some View {
    let _ = controller.configuration
    NavigationStack {
      Form {
        Section {
          Picker("外観", selection: $appearance) {
            Text("Light").tag(IntelligenceMotionConfiguration.Appearance.light)
            Text("Dark").tag(IntelligenceMotionConfiguration.Appearance.dark)
          }
          .pickerStyle(.segmented)
          Picker("フレームレート", selection: frameRateBinding) {
            Text("30fps").tag(IntelligenceMotionConfiguration.FrameRate.thirty)
            Text("60fps").tag(IntelligenceMotionConfiguration.FrameRate.sixty)
          }
          .pickerStyle(.segmented)
          LabeledContent("状態", value: stage.title)
        } header: {
          Text("プレビュー")
        } footer: {
          MemoraFormFooter {
            Text("表示は架空の会話です。記録の保存や外部通信は行いません。")
          }
        }

        Section("再生と状態") {
          Button("Play", icon: .playFill) { onPlay() }
            .disabled(stage.isProcessing && !controller.isPreviewPaused)
          Button("Pause", icon: .pauseFill) { onPause() }
            .disabled(controller.isPreviewPaused || !controller.isEffectRunning)
          Button("Restart", icon: .arrowCounterclockwise) { onRestart() }
          Button("Thinking開始", icon: .playFill) { onThinking() }
            .disabled(stage == .thinking && !controller.isPreviewPaused)
          Button("Streaming開始", icon: .textBubble) { onStreaming() }
            .disabled(stage == .streaming && !controller.isPreviewPaused)
          Button("Thinking終了", icon: .checkmarkCircle) { onFinish() }
            .disabled(!stage.isProcessing)
          Button("キャンセル", icon: .stopFill) { onCancel() }
            .disabled(!stage.isProcessing)
        }

        Section("動き") {
          IntelligenceMotionLabSliderRow(title: "動作速度", value: globalBinding(\.motionSpeed), range: IntelligenceMotionConfiguration.motionSpeedRange)
          IntelligenceMotionLabSliderRow(title: "開始時間", value: globalBinding(\.entryDuration), range: IntelligenceMotionConfiguration.entryDurationRange, suffix: "s")
          IntelligenceMotionLabSliderRow(title: "終了時間", value: globalBinding(\.exitDuration), range: IntelligenceMotionConfiguration.exitDurationRange, suffix: "s")
          IntelligenceMotionLabSliderRow(title: "ストリーミング時の強さ", value: globalBinding(\.streamingIntensity), range: IntelligenceMotionConfiguration.streamingIntensityRange)
          IntelligenceMotionLabSliderRow(title: "ドメインワープ", value: globalBinding(\.domainWarp), range: IntelligenceMotionConfiguration.domainWarpRange)
          IntelligenceMotionLabSliderRow(title: "ディザリング", value: globalBinding(\.dithering), range: IntelligenceMotionConfiguration.ditheringRange)
        }

        Section {
          IntelligenceMotionLabSliderRow(title: "色の強さ", value: schemeBinding(\.colorIntensity), range: IntelligenceMotionConfiguration.colorIntensityRange)
          IntelligenceMotionLabSliderRow(title: "彩度", value: schemeBinding(\.saturation), range: IntelligenceMotionConfiguration.saturationRange)
          IntelligenceMotionLabSliderRow(title: "輝度", value: schemeBinding(\.brightness), range: IntelligenceMotionConfiguration.brightnessRange)
          IntelligenceMotionLabSliderRow(title: "コントラスト", value: schemeBinding(\.contrast), range: IntelligenceMotionConfiguration.contrastRange)
          IntelligenceMotionLabSliderRow(title: "縦方向の広がり", value: schemeBinding(\.verticalExtent), range: IntelligenceMotionConfiguration.verticalExtentRange)
          IntelligenceMotionLabSliderRow(title: "左右の分布", value: schemeBinding(\.horizontalDistribution), range: IntelligenceMotionConfiguration.horizontalDistributionRange)
          IntelligenceMotionLabSliderRow(title: "色の中心位置", value: schemeBinding(\.fieldPosition), range: IntelligenceMotionConfiguration.fieldPositionRange)
          IntelligenceMotionLabSliderRow(title: "拡散", value: schemeBinding(\.diffusion), range: IntelligenceMotionConfiguration.diffusionRange)
        } header: {
          Text("色と分布（\(appearance == .light ? "Light" : "Dark")）")
        } footer: {
          MemoraFormFooter {
            Text("LightとDarkは別々に保存されます。現在の外観の調整値だけが変わります。")
          }
        }

        Section("調整値") {
          Button("初期値に戻す", icon: .arrowCounterclockwise) {
            controller.resetConfiguration()
          }
          NavigationLink {
            IntelligenceMotionJSONView(controller: controller)
          } label: {
            Label("調整値の書き出しと復元", icon: .docOnDoc)
          }
        }
      }
      .navigationTitle("Motion Lab")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          ToolbarIconButton("閉じる", icon: .xmark) { dismiss() }
        }
      }
    }
  }

  private func schemeBinding(_ keyPath: WritableKeyPath<IntelligenceMotionConfiguration.Scheme, Double>) -> Binding<Double> {
    Binding {
      controller.configuration.scheme(for: appearance)[keyPath: keyPath]
    } set: { value in
      controller.updateConfiguration { configuration in
        configuration.updateScheme(appearance) { scheme in
          scheme[keyPath: keyPath] = value
        }
      }
    }
  }

  private func globalBinding(_ keyPath: WritableKeyPath<IntelligenceMotionConfiguration, Double>) -> Binding<Double> {
    Binding {
      controller.configuration[keyPath: keyPath]
    } set: { value in
      controller.updateConfiguration { configuration in
        configuration[keyPath: keyPath] = value
      }
    }
  }

  private var frameRateBinding: Binding<IntelligenceMotionConfiguration.FrameRate> {
    Binding {
      controller.configuration.frameRate
    } set: { value in
      controller.updateConfiguration { $0.frameRate = value }
    }
  }
}
#endif
