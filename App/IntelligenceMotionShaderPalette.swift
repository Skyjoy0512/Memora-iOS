import Foundation
import simd

/// Uniform values sent to the shader. The four field weights are packed into
/// the fourth component of each OKLab colour so the shader carries one palette
/// vector rather than separate alpha and colour arguments.
struct IntelligenceMotionShaderPalette: Equatable, Sendable {
  static let fieldWeights: [Float] = [1.0, 0.98, 0.92, 0.58]

  var base: SIMD4<Float>
  var colors: [SIMD4<Float>]

  init(configuration: IntelligenceMotionConfiguration,
       appearance: IntelligenceMotionConfiguration.Appearance,
       baseLinear: SIMD3<Float>) {
    let scheme = configuration.scheme(for: appearance)
    let fallback = appearance == .light
      ? IntelligenceMotionConfiguration.Scheme().colors
      : IntelligenceMotionConfiguration.standardDarkScheme.colors
    let hexes = scheme.colors.count == IntelligenceMotionShaderPalette.fieldWeights.count
      ? scheme.colors : fallback
    colors = hexes.enumerated().map { index, hex in
      let lab = IntelligenceMotionColorMath.oklab(fromHex: hex) ?? SIMD3<Float>(0, 0, 0)
      return SIMD4(lab.x, lab.y, lab.z, IntelligenceMotionShaderPalette.fieldWeights[index])
    }
    base = SIMD4(baseLinear.x, baseLinear.y, baseLinear.z, 1)
  }

}
