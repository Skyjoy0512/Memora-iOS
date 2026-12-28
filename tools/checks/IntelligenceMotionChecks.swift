import Foundation
import simd

@main
@MainActor
struct IntelligenceMotionChecks {
  static func main() async throws {
    try configurationAndColor()
    lifecycleEnvelope()
    streamingAndContinuity()
    exitingAndReentry()
    try await controllerContract()
    print("IntelligenceMotionChecks: passed (JSON/range/color roundtrip, OKLab palette, 0.6s enter/0.9s exit, streaming attenuation, tool continuity, pause/resume, exit re-entry, controller cleanup; no GPU/device claim)")
  }

  static func close(_ lhs: Double, _ rhs: Double, tolerance: Double = 0.001, _ message: String = "value") {
    precondition(abs(lhs - rhs) <= tolerance, "\(message): \(lhs) vs \(rhs)")
  }

  static func configurationAndColor() throws {
    let configuration = IntelligenceMotionConfiguration()
    precondition(configuration.schemaVersion == 1 && configuration.frameRate == .sixty)
    precondition(configuration.light.colors == ["#F8B488", "#F0A3AE", "#FCD8A0", "#CDB9E8"])
    precondition(configuration.dark.colors == ["#874736", "#733853", "#966A33", "#443F73"])
    precondition(configuration.light.colors != configuration.dark.colors)

    let blue = IntelligenceMotionColorMath.parseHex("#699CF5")!
    let deepBlue = IntelligenceMotionColorMath.parseHex("#214299")!
    precondition(abs(blue.x - 0.4117647) < 0.0001)
    precondition(deepBlue.x < blue.x && deepBlue.y < blue.y && deepBlue.z < blue.z)
    precondition(IntelligenceMotionColorMath.parseHex("699CF5") == blue)
    precondition(IntelligenceMotionColorMath.parseHex("#FFF") == nil)
    precondition(IntelligenceMotionColorMath.parseHex("#GGGGGG") == nil)
    precondition(IntelligenceMotionColorMath.parseHex("#699CF5 ") == blue)

    for hex in configuration.light.colors + configuration.dark.colors + ["#F8F8F8", "#212121"] {
      let srgb = IntelligenceMotionColorMath.parseHex(hex)!
      let linear = IntelligenceMotionColorMath.linearRGB(fromSRGB: srgb)
      let lab = IntelligenceMotionColorMath.linearToOKLab(linear)
      let restoredLinear = IntelligenceMotionColorMath.linearFromOKLab(lab)
      let restored = IntelligenceMotionColorMath.srgb(fromLinear: restoredLinear)
      close(Double(restored.x), Double(srgb.x), tolerance: 0.0008, "sRGB roundtrip \(hex).r")
      close(Double(restored.y), Double(srgb.y), tolerance: 0.0008, "sRGB roundtrip \(hex).g")
      close(Double(restored.z), Double(srgb.z), tolerance: 0.0008, "sRGB roundtrip \(hex).b")
    }

    let lightPalette = IntelligenceMotionShaderPalette(
      configuration: configuration, appearance: .light,
      baseLinear: IntelligenceMotionColorMath.linearRGB(fromSRGB: SIMD3(0.9725, 0.9725, 0.9725)))
    let darkPalette = IntelligenceMotionShaderPalette(
      configuration: configuration, appearance: .dark,
      baseLinear: IntelligenceMotionColorMath.linearRGB(fromSRGB: SIMD3(0.1294, 0.1294, 0.1294)))
    precondition(lightPalette.colors.count == 4 && darkPalette.colors.count == 4)
    precondition(lightPalette.colors.map(\.w) == IntelligenceMotionShaderPalette.fieldWeights)
    precondition(lightPalette.colors[0] != darkPalette.colors[0])
    precondition(lightPalette.base.w == 1 && darkPalette.base.w == 1)

    // A stored configuration that still holds the untouched old blue palette
    // migrates to the sunrise palette; a hand-adjusted palette is preserved.
    var oldPalette = configuration
    oldPalette.light.colors = IntelligenceMotionConfiguration.legacyLightColors
    oldPalette.dark.colors = IntelligenceMotionConfiguration.legacyDarkColors
    let migrated = try IntelligenceMotionConfiguration.decode(json: oldPalette.jsonString())
    precondition(migrated.light.colors == configuration.light.colors)
    precondition(migrated.dark.colors == configuration.dark.colors)
    var adjustedOldPalette = oldPalette
    adjustedOldPalette.light.saturation = 1.37
    let adjusted = try IntelligenceMotionConfiguration.decode(json: adjustedOldPalette.jsonString())
    precondition(adjusted.light.colors == IntelligenceMotionConfiguration.legacyLightColors)
    precondition(adjusted.light.saturation == 1.37)
    precondition(adjusted.dark.colors == configuration.dark.colors)

    let encoded = try configuration.jsonString()
    precondition(encoded.contains("\"schemaVersion\" : 1"))
    precondition(encoded.contains("#F8B488") && encoded.contains("#874736"))
    let restored = try IntelligenceMotionConfiguration.decode(json: encoded)
    precondition(restored == configuration)

    var edited = configuration
    edited.light.saturation = 1.25
    edited.dark.brightness = 1.22
    let editedDecoded = try IntelligenceMotionConfiguration.decode(json: edited.jsonString())
    precondition(editedDecoded.light.saturation == 1.25 && editedDecoded.dark.brightness == 1.22)
    precondition(editedDecoded.dark.saturation == configuration.dark.saturation)
    precondition(editedDecoded.light.brightness == configuration.light.brightness)

    var brokenRange = configuration
    brokenRange.entryDuration = 9
    try expectFailure("range") {
      _ = try IntelligenceMotionConfiguration.decode(json: brokenRange.jsonString())
    }
    var brokenColor = configuration
    brokenColor.light.colors[0] = "#12"
    try expectFailure("color") {
      _ = try IntelligenceMotionConfiguration.decode(json: brokenColor.jsonString())
    }
    try expectFailure("invalid JSON") {
      _ = try IntelligenceMotionConfiguration.decode(json: "{not json")
    }
    try expectFailure("unsupported schema") {
      var newer = configuration
      newer.schemaVersion = 2
      let data = try JSONEncoder().encode(newer)
      _ = try IntelligenceMotionConfiguration.decode(json: String(decoding: data, as: UTF8.self))
    }

    var clamped = configuration
    clamped.motionSpeed = 100
    clamped.dithering = -5
    clamped.domainWarp = .nan
    clamped.light.colors = ["bad"]
    clamped.clamp()
    precondition(clamped.motionSpeed == IntelligenceMotionConfiguration.motionSpeedRange.upperBound)
    precondition(clamped.dithering == 0)
    precondition(clamped.domainWarp == 0.34)
    precondition(clamped.light.colors == configuration.light.colors)
  }

  static func expectFailure(_ label: String, _ body: () throws -> Void) throws {
    do {
      try body()
      preconditionFailure("\(label) should have failed")
    } catch {}
  }

  static func lifecycleEnvelope() {
    let configuration = IntelligenceMotionConfiguration()
    let start = Date(timeIntervalSince1970: 1_000_000)
    var timeline = IntelligenceMotionTimeline()
    precondition(timeline.snapshot(at: start) == .idle)
    precondition(!timeline.snapshot(at: start).isRendering)

    timeline.apply(.thinking, configuration: configuration, at: start)
    let initial = timeline.snapshot(at: start)
    precondition(initial.phase == .entering && initial.isRendering)
    close(initial.intensity, 0, "enter starts from zero")
    close(initial.spread, 0.18, "enter starts compact")

    let middle = timeline.snapshot(at: start.addingTimeInterval(0.3))
    precondition(middle.phase == .entering && middle.intensity > 0.49 && middle.intensity < 0.51)
    precondition(middle.spread > initial.spread && middle.spread < 1)

    let entered = timeline.snapshot(at: start.addingTimeInterval(0.6))
    precondition(entered.phase == .thinking && entered.isRendering)
    close(entered.intensity, 1, "enter reaches full intensity")
    close(entered.spread, 1, "enter reaches full spread")

    // Asking for the same state again—such as multiple tool steps—must not
    // restart the ramp or reset the field.
    let rampBeforeRepeat = timeline.intensity
    timeline.apply(.thinking, configuration: configuration, at: start.addingTimeInterval(0.2))
    precondition(timeline.intensity == rampBeforeRepeat)
    let later = timeline.snapshot(at: start.addingTimeInterval(4))
    close(later.intensity, 1)
    close(later.spread, 1)
  }

  static func streamingAndContinuity() {
    let configuration = IntelligenceMotionConfiguration()
    let start = Date(timeIntervalSince1970: 2_000_000)
    var timeline = IntelligenceMotionTimeline()
    timeline.apply(.thinking, configuration: configuration, at: start)
    timeline.settle(at: start.addingTimeInterval(2))
    precondition(timeline.phase == .thinking)
    let before = timeline.snapshot(at: start.addingTimeInterval(2))

    timeline.apply(.streaming, configuration: configuration, at: start.addingTimeInterval(2))
    let atSwitch = timeline.snapshot(at: start.addingTimeInterval(2))
    precondition(atSwitch.phase == .streaming)
    close(atSwitch.intensity, before.intensity, "streaming switch is continuous")
    let easing = timeline.snapshot(at: start.addingTimeInterval(2.3))
    precondition(easing.intensity < before.intensity && easing.intensity > configuration.streamingIntensity)
    let settled = timeline.snapshot(at: start.addingTimeInterval(2.7))
    close(settled.intensity, configuration.streamingIntensity, "streaming settles to its lower intensity")

    // Re-entering thinking while the answer continues must come back from the
    // current value without a new entry flash.
    timeline.apply(.thinking, configuration: configuration, at: start.addingTimeInterval(3))
    let resumed = timeline.snapshot(at: start.addingTimeInterval(3))
    close(resumed.intensity, configuration.streamingIntensity, "thinking resume is continuous")
    precondition(resumed.spread == 1)
    timeline.apply(.thinking, configuration: configuration, at: start.addingTimeInterval(3.2))
    let fullAgain = timeline.snapshot(at: start.addingTimeInterval(3.5))
    close(fullAgain.intensity, 1, "thinking returns to full")

    // A short answer begins exiting from whatever it reached, never snaps to 0.
    var quick = IntelligenceMotionTimeline()
    let quickStart = Date(timeIntervalSince1970: 3_000_000)
    quick.apply(.thinking, configuration: configuration, at: quickStart)
    let reach = quickStart.addingTimeInterval(0.1)
    let reached = quick.snapshot(at: reach).intensity
    precondition(reached > 0 && reached < 0.2)
    quick.apply(.idle, configuration: configuration, at: reach)
    close(quick.snapshot(at: reach).intensity, reached, "quick completion has no jump")
    close(quick.snapshot(at: reach.addingTimeInterval(0.9)).intensity, 0, "quick completion fades out")
    precondition(quick.snapshot(at: reach.addingTimeInterval(0.9)) == .idle)

    // Completing at the exact start of entering does not schedule a flash.
    var instant = IntelligenceMotionTimeline()
    instant.apply(.thinking, configuration: configuration, at: quickStart)
    instant.apply(.idle, configuration: configuration, at: quickStart)
    precondition(instant.snapshot(at: quickStart) == .idle)
    precondition(instant.phase == .idle)

    // Cancel and failed completion follow the same visual envelope as finish.
    var finish = IntelligenceMotionTimeline()
    var cancel = IntelligenceMotionTimeline()
    let base = Date(timeIntervalSince1970: 4_000_000)
    finish.apply(.thinking, configuration: configuration, at: base)
    cancel.apply(.thinking, configuration: configuration, at: base)
    let doneAt = base.addingTimeInterval(2)
    finish.apply(.idle, configuration: configuration, at: doneAt)
    cancel.apply(.idle, configuration: configuration, at: doneAt)
    precondition(finish.snapshot(at: doneAt.addingTimeInterval(0.45)) == cancel.snapshot(at: doneAt.addingTimeInterval(0.45)))
  }

  static func exitingAndReentry() {
    let configuration = IntelligenceMotionConfiguration()
    let base = Date(timeIntervalSince1970: 5_000_000)
    var timeline = IntelligenceMotionTimeline()
    timeline.apply(.thinking, configuration: configuration, at: base)
    timeline.settle(at: base.addingTimeInterval(2))
    timeline.apply(.idle, configuration: configuration, at: base.addingTimeInterval(2))
    let atExit = timeline.snapshot(at: base.addingTimeInterval(2))
    precondition(atExit.phase == .exiting)
    close(atExit.intensity, 1, "exit starts from current")
    let midExitDate = base.addingTimeInterval(2.45)
    let midExit = timeline.snapshot(at: midExitDate)
    precondition(midExit.intensity > 0.45 && midExit.intensity < 0.55)
    close(timeline.snapshot(at: base.addingTimeInterval(2.9)).intensity, 0, "exit fades to background")
    precondition(timeline.snapshot(at: base.addingTimeInterval(2.9)) == .idle)
    timeline.settle(at: base.addingTimeInterval(2.9))
    precondition(timeline.phase == .idle)

    var reentry = IntelligenceMotionTimeline()
    reentry.apply(.thinking, configuration: configuration, at: base)
    reentry.settle(at: base.addingTimeInterval(2))
    reentry.apply(.idle, configuration: configuration, at: base.addingTimeInterval(2))
    let beforeReenter = reentry.snapshot(at: midExitDate)
    reentry.apply(.thinking, configuration: configuration, at: midExitDate)
    let afterReenter = reentry.snapshot(at: midExitDate)
    precondition(afterReenter.phase == .entering)
    close(afterReenter.intensity, beforeReenter.intensity, "exit re-entry is continuous")
    close(afterReenter.spread, beforeReenter.spread, "exit re-entry keeps spread")
    let later = reentry.snapshot(at: midExitDate.addingTimeInterval(0.6))
    close(later.intensity, 1, "exit re-entry reaches full")
    precondition(later.phase == .thinking || later.phase == .entering)

    // Pause freezes ramps; shifting by paused time keeps the frame identical
    // at the resume instant and continues from there.
    var paused = IntelligenceMotionTimeline()
    paused.apply(.streaming, configuration: configuration, at: base)
    let atPause = base.addingTimeInterval(0.3)
    let pausedValue = paused.snapshot(at: atPause)
    paused.shift(by: 10)
    let atResume = atPause.addingTimeInterval(10)
    precondition(paused.snapshot(at: atResume) == pausedValue)
    let resumed = paused.snapshot(at: atResume.addingTimeInterval(0.01))
    precondition(resumed.intensity >= pausedValue.intensity - 0.001)
  }

  static func controllerContract() async throws {
    let controller = IntelligenceMotionController()
    precondition(!controller.isEffectRunning && controller.currentActivity == .idle)
    precondition(controller.snapshot().phase == .idle)

    let start = Date(timeIntervalSince1970: 6_000_000)
    controller.apply(.thinking, at: start)
    precondition(controller.isEffectRunning && controller.currentActivity == .thinking)
    let atStart = controller.snapshot(at: start)
    close(atStart.intensity, 0)
    close(Double(controller.motionTime(at: start)), 0)
    let full = controller.snapshot(at: start.addingTimeInterval(2))
    close(full.intensity, 1)

    // Speed changes preserve the shader's clock phase and continue at the new speed.
    let timeBeforeSpeed = controller.motionTime(at: start.addingTimeInterval(2))
    controller.updateConfiguration({ $0.motionSpeed = 2 }, at: start.addingTimeInterval(2))
    close(Double(controller.motionTime(at: start.addingTimeInterval(2))), Double(timeBeforeSpeed), tolerance: 0.002)
    let timeAfterSpeed = controller.motionTime(at: start.addingTimeInterval(2.5))
    close(Double(timeAfterSpeed - timeBeforeSpeed), 1.0, tolerance: 0.002, "speed change advances the clock")

    // Switching to streaming never restarts the motion clock; changing the
    // streaming intensity while active retargets the envelope.
    controller.apply(.streaming, at: start.addingTimeInterval(2.5))
    let streamingTime = controller.motionTime(at: start.addingTimeInterval(3))
    precondition(streamingTime > timeAfterSpeed)
    controller.updateConfiguration({ $0.streamingIntensity = 0.2 }, at: start.addingTimeInterval(3.2))
    close(controller.snapshot(at: start.addingTimeInterval(3.5)).intensity, 0.2, "retarget streaming intensity")
    controller.apply(.thinking, at: start.addingTimeInterval(4))
    precondition(controller.motionTime(at: start.addingTimeInterval(4)) > streamingTime)
    close(controller.snapshot(at: start.addingTimeInterval(4)).intensity, 0.2, "thinking resumes from streaming value")

    // Pause freezes both the envelope and the shader clock; resume continues
    // from the frozen frame without a jump.
    controller.pause(at: start.addingTimeInterval(4.1))
    precondition(controller.isPreviewPaused)
    let frozenAt = start.addingTimeInterval(4.1)
    let frozenSnapshot = controller.snapshot(at: frozenAt)
    let frozenTime = controller.motionTime(at: frozenAt.addingTimeInterval(30))
    close(Double(controller.motionTime(at: frozenAt.addingTimeInterval(30))), Double(frozenTime), tolerance: 0.002)
    precondition(controller.snapshot(at: frozenAt.addingTimeInterval(30)) == frozenSnapshot)
    controller.resume(at: frozenAt.addingTimeInterval(30))
    precondition(!controller.isPreviewPaused)
    close(Double(controller.motionTime(at: frozenAt.addingTimeInterval(30))), Double(frozenTime), tolerance: 0.002)
    precondition(controller.snapshot(at: frozenAt.addingTimeInterval(30)) == frozenSnapshot)
    let afterResume = controller.motionTime(at: frozenAt.addingTimeInterval(31))
    precondition(afterResume > frozenTime)

    // Restart resets the entering ramp and the clock.
    controller.restart(at: start.addingTimeInterval(40))
    let restarted = controller.snapshot(at: start.addingTimeInterval(40))
    precondition(restarted.phase == .entering)
    close(restarted.intensity, 0)
    close(Double(controller.motionTime(at: start.addingTimeInterval(40))), 0)
    close(controller.snapshot(at: start.addingTimeInterval(40.6)).intensity, 1)

    // Exit cleanup runs once and leaves no render loop behind.
    let exitController = IntelligenceMotionController()
    exitController.updateConfiguration { $0.exitDuration = 0.3 }
    let exitStart = Date.now
    exitController.apply(.thinking, at: exitStart.addingTimeInterval(-2))
    exitController.apply(.idle, at: exitStart)
    precondition(exitController.isEffectRunning && exitController.snapshot(at: exitStart.addingTimeInterval(0.1)).phase == .exiting)
    try await Task.sleep(for: .milliseconds(430))
    precondition(!exitController.isEffectRunning)
    precondition(exitController.currentActivity == .idle)
    precondition(exitController.snapshot().phase == .idle)
  }
}
