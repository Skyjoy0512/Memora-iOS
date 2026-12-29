import Foundation

/// The colour of a folder's surface. The same folder shows the same colour on
/// every screen, in widgets, on the Lock Screen and in exported pages.
/// `suna` is not a folder colour: it marks the person's own things (notes,
/// questions, today, work in progress) and records that have no folder yet.
/// Raw values are stored with a folder, so they never change.
enum MemoraTone: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
  case sora, tsuchi, ha, ai, wakaba, nendo, sakura, suna

  var id: String { rawValue }

  /// The seven colours a person can give a folder, in picker order.
  static let folderCases: [MemoraTone] = [.sora, .tsuchi, .ha, .ai, .wakaba, .nendo, .sakura]

  /// The order new folders receive colours, so neighbours never look alike.
  static let assignmentOrder: [MemoraTone] = [.tsuchi, .sora, .ha, .wakaba, .ai, .nendo, .sakura]

  var name: String {
    switch self {
    case .sora: "空"
    case .tsuchi: "土"
    case .ha: "葉"
    case .ai: "藍"
    case .wakaba: "若葉"
    case .nendo: "粘土"
    case .sakura: "灰桜"
    case .suna: "砂"
    }
  }

  /// The only place the numbers live: surface, text, quiet text, and the mark
  /// used on the ordinary page.
  func values(isDark: Bool) -> (surface: UInt32, text: UInt32, sub: UInt32, mark: UInt32) {
    switch (self, isDark) {
    case (.sora, false): (0xB9D1E2, 0x1A1A1A, 0x2E3B45, 0x86AAC2)
    case (.sora, true): (0x3B5F73, 0xF7F3EC, 0xC9DAE4, 0x8DB4CC)
    case (.tsuchi, false): (0x33261B, 0xF7F3EC, 0xD3C8BA, 0x4A3728)
    case (.tsuchi, true): (0x5C4431, 0xF7F3EC, 0xDFD2C3, 0xBD967A)
    case (.ha, false): (0x33492C, 0xF7F3EC, 0xCBD6C4, 0x3F5E36)
    case (.ha, true): (0x426039, 0xF7F3EC, 0xD0DEC8, 0x8AB381)
    case (.ai, false): (0x26384E, 0xF7F3EC, 0xC3CDDA, 0x3B5878)
    case (.ai, true): (0x3A4A72, 0xF7F3EC, 0xCDD5E8, 0x8E9FD0)
    case (.wakaba, false): (0xC9D3A4, 0x1A1A1A, 0x434A2A, 0x93A353)
    case (.wakaba, true): (0x56612F, 0xF7F3EC, 0xDDE4C2, 0xB3C275)
    case (.nendo, false): (0x9E5037, 0xFFF8F2, 0xFBE9E0, 0xA8583E)
    case (.nendo, true): (0x85492F, 0xF7F3EC, 0xF3DCD0, 0xDE9074)
    case (.sakura, false): (0xE4C5BB, 0x1A1A1A, 0x5A3F37, 0xC08F81)
    case (.sakura, true): (0x76504C, 0xF7F3EC, 0xEED6CF, 0xD9A79E)
    case (.suna, false): (0xDDD2BE, 0x1A1A1A, 0x5A5040, 0xA8976F)
    case (.suna, true): (0x5B5240, 0xF7F3EC, 0xD8CDB8, 0xBFB08C)
    }
  }
}
