import SwiftUI

/// Twelve pen faces for people without a photo. Hair and things tell them
/// apart; none of them says anything about the real person.
enum MemoraFace: Int, CaseIterable, Sendable {
  case sweep, curls, bun, glasses, cap, spikes, bob, beanie, headphones, long, loops, tuft

  /// The numbers in `MemoraFacePaths` sit on this square.
  static let unit: CGFloat = 1_200
}

/// Remembers which face a name was given, on this device only. The key is a
/// hash, so no name is stored, and records and backups are not changed.
@MainActor
@Observable
final class MemoraFaceBook {
  static let shared = MemoraFaceBook()

  @ObservationIgnored private let defaults: UserDefaults
  @ObservationIgnored private let storageKey = "memora.faces.v1"
  /// Filled in while a view is being drawn, so views must not observe it.
  @ObservationIgnored private var assigned: [String: Int]
  /// Goes up only when a person picks a face, so every avatar follows.
  private var choices = 0

  init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
    assigned = defaults.dictionary(forKey: storageKey) as? [String: Int] ?? [:]
  }

  /// The same name always gets the same face. A new name gets the least used
  /// face that nobody else in the same record has.
  func face(for name: String, among others: [String] = []) -> MemoraFace {
    _ = choices
    let key = Self.key(name)
    if let index = assigned[key], let face = MemoraFace(rawValue: index) { return face }
    let taken = Set(others.filter { $0 != name }.compactMap { assigned[Self.key($0)] })
    var counts = Array(repeating: 0, count: MemoraFace.allCases.count)
    for index in assigned.values where counts.indices.contains(index) { counts[index] += 1 }
    let start = Int(Self.hash(name) % UInt32(counts.count))
    let order = counts.indices.map { (start + $0) % counts.count }
    let free = order.filter { !taken.contains($0) }
    let choice = (free.isEmpty ? order : free).min { counts[$0] < counts[$1] } ?? start
    assigned[key] = choice
    defaults.set(assigned, forKey: storageKey)
    return MemoraFace(rawValue: choice) ?? .sweep
  }

  /// The face a person picked by hand.
  func choose(_ face: MemoraFace, for name: String) {
    assigned[Self.key(name)] = face.rawValue
    defaults.set(assigned, forKey: storageKey)
    choices += 1
  }

  /// Clears a hand-picked face so the name decides it again.
  func reset(for name: String) {
    let key = Self.key(name)
    guard assigned.removeValue(forKey: key) != nil else { return }
    defaults.set(assigned, forKey: storageKey)
    choices += 1
  }

  private static func key(_ name: String) -> String { String(hash(name), radix: 16) }

  private static func hash(_ name: String) -> UInt32 {
    var value: UInt32 = 2_166_136_261
    for byte in name.trimmingCharacters(in: .whitespacesAndNewlines).utf8 {
      value ^= UInt32(byte)
      value = value &* 16_777_619
    }
    return value
  }
}

/// One face. `isSpeaking` opens and closes the mouth and is only for the line
/// being played: at most one face on a screen moves.
struct MemoraFaceView: View {
  var face: MemoraFace
  var size: CGFloat = 34
  var isSpeaking = false
  /// Blinks and tilts its head now and then. Only for the one large face at
  /// the top of a person or profile screen, never in a list.
  var isIdle = false

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.scenePhase) private var scenePhase
  @Environment(\.memoraInk) private var ink

  private static let rhythm: [Bool] = [true, false, true, true, false, true, false, false]

  var body: some View {
    let drawing = MemoraFaceDrawing.of(face)
    let isActive = isSpeaking && !reduceMotion && scenePhase == .active
    ZStack {
      if isActive {
        TimelineView(.animation(minimumInterval: 0.16)) { context in
          let step = Int(context.date.timeIntervalSinceReferenceDate / 0.16)
          canvas(drawing, isOpen: Self.rhythm[step % Self.rhythm.count])
        }
      } else if isIdle, !reduceMotion, scenePhase == .active {
        TimelineView(.animation(minimumInterval: 1 / 30)) { context in
          let time = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 6)
          canvas(drawing, isOpen: false, eyes: Self.eyes(at: time))
            .rotationEffect(.degrees(Self.tilt(at: time)), anchor: UnitPoint(x: 0.5, y: 0.92))
        }
      } else {
        canvas(drawing, isOpen: false)
      }
    }
    .frame(width: size, height: size)
    .accessibilityHidden(true)
  }

  /// 1 is open. Three blinks in six seconds, the last two close together.
  private static func eyes(at time: Double) -> CGFloat {
    for blink in [2.38, 4.58, 4.78] {
      let distance = abs(time - blink)
      if distance < 0.12 { return CGFloat(max(0.08, distance / 0.12)) }
    }
    return 1
  }

  private static func tilt(at time: Double) -> Double {
    func ease(_ x: Double) -> Double { let t = min(1, max(0, x)); return t * t * (3 - 2 * t) }
    if time < 3 { return 4 * ease((time - 1.2) / 0.6) }
    if time < 4.2 { return 4 * (1 - ease((time - 3) / 0.5)) }
    return -3 * ease((time - 4.2) / 0.6) * (1 - ease((time - 4.8) / 0.8))
  }

  private func canvas(_ drawing: MemoraFaceDrawing, isOpen: Bool, eyes: CGFloat = 1) -> some View {
    // On a coloured surface the face is the surface itself, not a white disc.
    let paper = ink?.surface ?? MemoraPalette.card
    let pen = ink?.text ?? MemoraPalette.textPrimary
    return Canvas { context, canvasSize in
      let scale = min(canvasSize.width, canvasSize.height) / MemoraFace.unit
      context.scaleBy(x: scale, y: scale)
      // The last two ink layers are the eyes.
      let firstEye = drawing.layers.count - 2
      for (index, layer) in drawing.layers.enumerated() {
        var part = context
        if eyes < 1, index >= firstEye {
          let middle = layer.path.boundingRect.midY
          part.translateBy(x: 0, y: middle)
          part.scaleBy(x: 1, y: eyes)
          part.translateBy(x: 0, y: -middle)
        }
        part.fill(layer.path, with: .color(layer.isInk ? pen : paper),
                     style: FillStyle(eoFill: true))
      }
      context.fill(isOpen ? drawing.open : drawing.closed, with: .color(pen),
                   style: FillStyle(eoFill: true))
    }
  }
}

/// Parsed once per face and kept, so a long transcript does not read the
/// numbers again for every line.
struct MemoraFaceDrawing: Sendable {
  struct Layer: Sendable {
    var isInk: Bool
    var path: Path
  }

  var layers: [Layer]
  var closed: Path
  var open: Path

  @MainActor private static var cache: [MemoraFace: MemoraFaceDrawing] = [:]

  @MainActor
  static func of(_ face: MemoraFace) -> MemoraFaceDrawing {
    if let drawing = cache[face] { return drawing }
    let numbers = MemoraFacePaths.all[face.rawValue]
    let drawing = MemoraFaceDrawing(
      layers: numbers.layers.map { Layer(isInk: $0.isInk, path: Path(MemoraHandPath.cgPath($0.numbers))) },
      closed: Path(MemoraHandPath.cgPath(numbers.closed)),
      open: Path(MemoraHandPath.cgPath(numbers.open))
    )
    cache[face] = drawing
    return drawing
  }
}
