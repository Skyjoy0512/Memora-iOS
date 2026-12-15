import SwiftUI
import UIKit

/// The GPU surface for B — Flow. While idle, hidden, backgrounded, under
/// Reduce Motion/Transparency, or critically thermal it renders only the page
/// background and creates no TimelineView or shader. While active, only this
/// small leaf re-evaluates each frame; chat text and scroll views are outside
/// its body.
struct IntelligenceMotionView: View {
  var controller: IntelligenceMotionController
  var isVisible = true

  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.displayScale) private var displayScale
  @Environment(\.scenePhase) private var scenePhase
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
  @State private var isLowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
  @State private var thermalState = ProcessInfo.processInfo.thermalState

  var body: some View {
    GeometryReader { proxy in
      let shouldRender = controller.isEffectRunning && isVisible && scenePhase == .active
        && !reduceMotion && !reduceTransparency && thermalState != .critical
      let appearance = resolvedAppearance
      let scheme = controller.configuration.scheme(for: appearance)
      let palette = IntelligenceMotionShaderPalette(
        configuration: controller.configuration,
        appearance: appearance,
        baseLinear: baseLinearColor(appearance: appearance)
      )
      if shouldRender {
        if controller.isPreviewPaused {
          surface(size: proxy.size, palette: palette, scheme: scheme,
            date: controller.evaluationDate(for: .now))
        } else {
          TimelineView(.animation(minimumInterval: effectiveInterval, paused: false)) { context in
            surface(size: proxy.size, palette: palette, scheme: scheme, date: context.date)
          }
        }
      } else {
        MemoraPalette.background
      }
    }
    .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)) { _ in
      isLowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
    }
    .onReceive(NotificationCenter.default.publisher(for: ProcessInfo.thermalStateDidChangeNotification)) { _ in
      thermalState = ProcessInfo.processInfo.thermalState
    }
  }

  private var resolvedAppearance: IntelligenceMotionConfiguration.Appearance {
    colorScheme == .dark ? .dark : .light
  }

  private var effectiveInterval: Double {
    let selected = controller.configuration.frameRate.rawValue
    let isConstrained = isLowPowerMode || thermalState == .serious || thermalState == .critical
    let fps = isConstrained ? min(selected, 30) : selected
    return 1 / Double(max(fps, 1))
  }

  private func surface(size: CGSize, palette: IntelligenceMotionShaderPalette,
                       scheme: IntelligenceMotionConfiguration.Scheme, date: Date) -> some View {
    let snapshot = controller.snapshot(at: date)
    let time = controller.motionTime(at: date)
    let shader = makeShader(size: size, palette: palette, scheme: scheme, snapshot: snapshot, time: time)
    return Rectangle()
      .fill(MemoraPalette.background)
      .colorEffect(shader)
  }

  private func makeShader(size: CGSize, palette: IntelligenceMotionShaderPalette,
                          scheme: IntelligenceMotionConfiguration.Scheme,
                          snapshot: IntelligenceMotionTimeline.Snapshot,
                          time: Float) -> Shader {
    let configuration = controller.configuration
    let base = SIMD4<Float>(palette.base.x, palette.base.y, palette.base.z, Float(max(displayScale, 1)))
    let p0 = SIMD4<Float>(time, Float(snapshot.intensity), Float(snapshot.spread), Float(scheme.colorIntensity))
    let p1 = SIMD4<Float>(Float(scheme.saturation), Float(scheme.brightness), Float(scheme.contrast),
      Float(scheme.horizontalDistribution))
    let p2 = SIMD4<Float>(Float(scheme.fieldPosition), Float(scheme.diffusion),
      Float(configuration.domainWarp), Float(configuration.dithering))
    let colors = palette.colors
    var shader = ShaderLibrary.default.intelligenceFlow(
      .float2(Float(size.width), Float(size.height)),
      .float4(base.x, base.y, base.z, base.w),
      .float4(p0.x, p0.y, p0.z, p0.w),
      .float4(p1.x, p1.y, p1.z, p1.w),
      .float4(p2.x, p2.y, p2.z, p2.w),
      .float4(colors[0].x, colors[0].y, colors[0].z, colors[0].w),
      .float4(colors[1].x, colors[1].y, colors[1].z, colors[1].w),
      .float4(colors[2].x, colors[2].y, colors[2].z, colors[2].w),
      .float4(colors[3].x, colors[3].y, colors[3].z, colors[3].w)
    )
    shader.dithersColor = false
    return shader
  }

  /// Resolve the exact adaptive palette colour instead of duplicating hex
  /// values, so the bottom of the flow can never meet a slightly different base.
  private func baseLinearColor(appearance: IntelligenceMotionConfiguration.Appearance) -> SIMD3<Float> {
    let style: UIUserInterfaceStyle = appearance == .dark ? .dark : .light
    let resolved = UIColor(MemoraPalette.background).resolvedColor(with: UITraitCollection(userInterfaceStyle: style))
    var red: CGFloat = 0
    var green: CGFloat = 0
    var blue: CGFloat = 0
    var alpha: CGFloat = 0
    if resolved.getRed(&red, green: &green, blue: &blue, alpha: &alpha) {
      return IntelligenceMotionColorMath.linearRGB(
        fromSRGB: SIMD3(Float(red), Float(green), Float(blue))
      )
    }
    return appearance == .dark
      ? SIMD3(0.016, 0.016, 0.016)
      : SIMD3(0.94, 0.94, 0.94)
  }
}
