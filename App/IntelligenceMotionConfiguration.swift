import Foundation

/// Tuning for the B — Flow intelligence motion. Light and dark keep independent
/// palettes and compositing values; the Lab edits one scheme at a time.
struct IntelligenceMotionConfiguration: Codable, Equatable, Sendable {
  enum Appearance: String, Codable, CaseIterable, Sendable {
    case light
    case dark
  }

  enum FrameRate: Int, Codable, CaseIterable, Identifiable, Sendable {
    case thirty = 30
    case sixty = 60

    var id: Int { rawValue }
    var interval: Double { 1 / Double(rawValue) }
  }

  struct Scheme: Codable, Equatable, Sendable {
    var colors: [String]
    var colorIntensity: Double
    var saturation: Double
    var brightness: Double
    var contrast: Double
    var verticalExtent: Double
    var horizontalDistribution: Double
    var fieldPosition: Double
    var diffusion: Double

    init(colors: [String] = ["#F8B488", "#F0A3AE", "#FCD8A0", "#CDB9E8"],
         colorIntensity: Double = 0.86, saturation: Double = 1.0,
         brightness: Double = 1.0, contrast: Double = 1.0,
         verticalExtent: Double = 0.55, horizontalDistribution: Double = 0.5,
         fieldPosition: Double = 0.42, diffusion: Double = 0.45) {
      self.colors = colors
      self.colorIntensity = colorIntensity
      self.saturation = saturation
      self.brightness = brightness
      self.contrast = contrast
      self.verticalExtent = verticalExtent
      self.horizontalDistribution = horizontalDistribution
      self.fieldPosition = fieldPosition
      self.diffusion = diffusion
    }
  }

  enum ValidationError: LocalizedError, Equatable {
    case invalidJSON
    case unsupportedVersion(Int)
    case invalidColor(String)
    case outOfRange(String)

    var errorDescription: String? {
      switch self {
      case .invalidJSON:
        "調整値を読み込めませんでした。形式を確認してください。"
      case .unsupportedVersion(let version):
        "対応していない調整値のバージョンです（\(version)）。"
      case .invalidColor(let value):
        "色の値 \(value) を読み込めませんでした。#RRGGBB 形式で指定してください。"
      case .outOfRange(let key):
        "\(key) が設定できる範囲を外れています。"
      }
    }
  }

  static let supportedVersion = 1
  static let colorCount = 4

  /// The palette shipped before the sunrise colours. Only a configuration
  /// whose values still match these exact defaults is migrated; a palette the
  /// person adjusted is left alone.
  static let legacyLightColors = ["#699CF5", "#AB91E6", "#82CAE3", "#EDB8C2"]
  static let legacyDarkColors = ["#214299", "#57338C", "#1F667D", "#75384F"]

  mutating func migrateLegacyPalette() {
    if light == Scheme(colors: Self.legacyLightColors) { light = Scheme() }
    if dark == Scheme(colors: Self.legacyDarkColors, colorIntensity: 0.90,
                      saturation: 1.02, brightness: 1.10, contrast: 1.03,
                      verticalExtent: 0.57, horizontalDistribution: 0.52,
                      fieldPosition: 0.40, diffusion: 0.48) {
      dark = Self.standardDarkScheme
    }
  }

  static let motionSpeedRange = 0.2...2.5
  static let colorIntensityRange = 0.0...1.0
  static let saturationRange = 0.4...1.8
  static let brightnessRange = 0.6...1.4
  static let contrastRange = 0.7...1.3
  static let verticalExtentRange = 0.35...0.78
  static let horizontalDistributionRange = 0.0...1.0
  static let fieldPositionRange = 0.0...1.0
  static let diffusionRange = 0.0...1.0
  static let domainWarpRange = 0.0...1.0
  static let ditheringRange = 0.0...1.0
  static let entryDurationRange = 0.2...1.5
  static let exitDurationRange = 0.3...2.0
  static let streamingIntensityRange = 0.0...1.0

  static let standardDarkScheme = Scheme(
    colors: ["#874736", "#733853", "#966A33", "#443F73"],
    colorIntensity: 0.90,
    saturation: 1.02,
    brightness: 1.10,
    contrast: 1.03,
    verticalExtent: 0.57,
    horizontalDistribution: 0.52,
    fieldPosition: 0.40,
    diffusion: 0.48
  )

  var schemaVersion = IntelligenceMotionConfiguration.supportedVersion
  var motionSpeed = 1.0
  var domainWarp = 0.34
  var dithering = 0.25
  var entryDuration = 0.6
  var exitDuration = 0.9
  var streamingIntensity = 0.38
  var frameRate = FrameRate.sixty
  var light = Scheme()
  var dark = IntelligenceMotionConfiguration.standardDarkScheme

  init() {}

  /// Keeps live Lab edits inside the same ranges JSON validation enforces.
  mutating func clamp() {
    schemaVersion = Self.supportedVersion
    motionSpeed = Self.clamp(motionSpeed, to: Self.motionSpeedRange, fallback: 1.0)
    domainWarp = Self.clamp(domainWarp, to: Self.domainWarpRange, fallback: 0.34)
    dithering = Self.clamp(dithering, to: Self.ditheringRange, fallback: 0.25)
    entryDuration = Self.clamp(entryDuration, to: Self.entryDurationRange, fallback: 0.6)
    exitDuration = Self.clamp(exitDuration, to: Self.exitDurationRange, fallback: 0.9)
    streamingIntensity = Self.clamp(streamingIntensity, to: Self.streamingIntensityRange, fallback: 0.38)
    light = Self.clamped(light, fallback: Scheme())
    dark = Self.clamped(dark, fallback: Self.standardDarkScheme)
  }

  func validated() throws -> Self {
    guard schemaVersion == Self.supportedVersion else {
      throw ValidationError.unsupportedVersion(schemaVersion)
    }
    try Self.validate(motionSpeed, key: "motionSpeed", in: Self.motionSpeedRange)
    try Self.validate(domainWarp, key: "domainWarp", in: Self.domainWarpRange)
    try Self.validate(dithering, key: "dithering", in: Self.ditheringRange)
    try Self.validate(entryDuration, key: "entryDuration", in: Self.entryDurationRange)
    try Self.validate(exitDuration, key: "exitDuration", in: Self.exitDurationRange)
    try Self.validate(streamingIntensity, key: "streamingIntensity", in: Self.streamingIntensityRange)
    try Self.validate(light, key: "light")
    try Self.validate(dark, key: "dark")
    return self
  }

  func scheme(for appearance: Appearance) -> Scheme {
    appearance == .light ? light : dark
  }

  mutating func updateScheme(_ appearance: Appearance, _ change: (inout Scheme) -> Void) {
    switch appearance {
    case .light: change(&light)
    case .dark: change(&dark)
    }
  }

  /// Used by the Lab to pair a recording with the exact values in code.
  func jsonString() throws -> String {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    return String(decoding: try encoder.encode(validated()), as: UTF8.self)
  }

  static func decode(json: String) throws -> Self {
    let trimmed = json.trimmingCharacters(in: .whitespacesAndNewlines)
    guard let data = trimmed.data(using: .utf8) else { throw ValidationError.invalidJSON }
    let decoded: Self
    do {
      decoded = try JSONDecoder().decode(Self.self, from: data)
    } catch {
      throw ValidationError.invalidJSON
    }
    var migrated = decoded
    migrated.migrateLegacyPalette()
    return try migrated.validated()
  }

  private static func clamp(_ value: Double, to range: ClosedRange<Double>, fallback: Double) -> Double {
    guard value.isFinite else { return fallback }
    return min(max(value, range.lowerBound), range.upperBound)
  }

  private static func clamped(_ scheme: Scheme, fallback: Scheme) -> Scheme {
    var value = scheme
    if value.colors.count != colorCount || value.colors.contains(where: { IntelligenceMotionColorMath.parseHex($0) == nil }) {
      value.colors = fallback.colors
    }
    value.colorIntensity = clamp(value.colorIntensity, to: colorIntensityRange, fallback: fallback.colorIntensity)
    value.saturation = clamp(value.saturation, to: saturationRange, fallback: fallback.saturation)
    value.brightness = clamp(value.brightness, to: brightnessRange, fallback: fallback.brightness)
    value.contrast = clamp(value.contrast, to: contrastRange, fallback: fallback.contrast)
    value.verticalExtent = clamp(value.verticalExtent, to: verticalExtentRange, fallback: fallback.verticalExtent)
    value.horizontalDistribution = clamp(value.horizontalDistribution, to: horizontalDistributionRange,
      fallback: fallback.horizontalDistribution)
    value.fieldPosition = clamp(value.fieldPosition, to: fieldPositionRange, fallback: fallback.fieldPosition)
    value.diffusion = clamp(value.diffusion, to: diffusionRange, fallback: fallback.diffusion)
    return value
  }

  private static func validate(_ scheme: Scheme, key: String) throws {
    guard scheme.colors.count == colorCount else {
      throw ValidationError.outOfRange("\(key).colors")
    }
    for color in scheme.colors where IntelligenceMotionColorMath.parseHex(color) == nil {
      throw ValidationError.invalidColor(color)
    }
    try validate(scheme.colorIntensity, key: "\(key).colorIntensity", in: colorIntensityRange)
    try validate(scheme.saturation, key: "\(key).saturation", in: saturationRange)
    try validate(scheme.brightness, key: "\(key).brightness", in: brightnessRange)
    try validate(scheme.contrast, key: "\(key).contrast", in: contrastRange)
    try validate(scheme.verticalExtent, key: "\(key).verticalExtent", in: verticalExtentRange)
    try validate(scheme.horizontalDistribution, key: "\(key).horizontalDistribution", in: horizontalDistributionRange)
    try validate(scheme.fieldPosition, key: "\(key).fieldPosition", in: fieldPositionRange)
    try validate(scheme.diffusion, key: "\(key).diffusion", in: diffusionRange)
  }

  private static func validate(_ value: Double, key: String, in range: ClosedRange<Double>) throws {
    guard value.isFinite, range.contains(value) else {
      throw ValidationError.outOfRange(key)
    }
  }
}
