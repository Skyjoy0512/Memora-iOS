import Foundation
import simd

/// Perceptual mixing for the intelligence motion. Palette colours are converted
/// to OKLab once on the CPU; the shader mixes weights in OKLab and converts the
/// single resulting colour to linear light for premultiplied compositing.
enum IntelligenceMotionColorMath {
  static func parseHex(_ value: String) -> SIMD3<Float>? {
    let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
    let digits = trimmed.hasPrefix("#") ? String(trimmed.dropFirst()) : trimmed
    guard digits.count == 6, let rgb = UInt32(digits, radix: 16) else { return nil }
    return SIMD3(
      Float((rgb >> 16) & 0xFF) / 255,
      Float((rgb >> 8) & 0xFF) / 255,
      Float(rgb & 0xFF) / 255
    )
  }

  static func srgbToLinearComponent(_ value: Float) -> Float {
    let clamped = min(max(value, 0), 1)
    return clamped <= 0.04045
      ? clamped / 12.92
      : pow((clamped + 0.055) / 1.055, 2.4)
  }

  static func linearToSRGBComponent(_ value: Float) -> Float {
    let clamped = min(max(value, 0), 1)
    return clamped <= 0.0031308
      ? clamped * 12.92
      : 1.055 * pow(clamped, 1 / 2.4) - 0.055
  }

  static func linearRGB(fromSRGB color: SIMD3<Float>) -> SIMD3<Float> {
    SIMD3(
      srgbToLinearComponent(color.x),
      srgbToLinearComponent(color.y),
      srgbToLinearComponent(color.z)
    )
  }

  static func srgb(fromLinear color: SIMD3<Float>) -> SIMD3<Float> {
    SIMD3(
      linearToSRGBComponent(color.x),
      linearToSRGBComponent(color.y),
      linearToSRGBComponent(color.z)
    )
  }

  static func linearToOKLab(_ rgb: SIMD3<Float>) -> SIMD3<Float> {
    let l = cbrt(0.4122214708 * rgb.x + 0.5363325363 * rgb.y + 0.0514459929 * rgb.z)
    let m = cbrt(0.2119034982 * rgb.x + 0.6806995451 * rgb.y + 0.1073969566 * rgb.z)
    let s = cbrt(0.0883024619 * rgb.x + 0.2817188376 * rgb.y + 0.6299787005 * rgb.z)
    return SIMD3(
      0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
      1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
      0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
    )
  }

  static func linearFromOKLab(_ lab: SIMD3<Float>) -> SIMD3<Float> {
    let l_ = lab.x + 0.3963377774 * lab.y + 0.2158037573 * lab.z
    let m_ = lab.x - 0.1055613458 * lab.y - 0.0638541728 * lab.z
    let s_ = lab.x - 0.0894841775 * lab.y - 1.2914855480 * lab.z
    let l = l_ * l_ * l_
    let m = m_ * m_ * m_
    let s = s_ * s_ * s_
    return SIMD3(
      4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
      -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
      -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s
    )
  }

  static func oklab(fromHex value: String) -> SIMD3<Float>? {
    guard let srgb = parseHex(value) else { return nil }
    return linearToOKLab(linearRGB(fromSRGB: srgb))
  }
}
