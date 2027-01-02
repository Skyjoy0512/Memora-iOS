import CoreGraphics
import Foundation

/// Reads the compact path text used by every Memora drawing: absolute
/// `M`, `L`, `C` and `Z` only.
enum MemoraHandPath {
  /// Glyph numbers sit on a 1200-unit square (24 points x 50).
  static let grid: CGFloat = 1_200

  static func cgPath<S: StringProtocol>(_ text: S, scale: CGFloat = 1) -> CGPath {
    let path = CGMutablePath()
    var numbers: [CGFloat] = []
    var command: UInt8 = 0
    var value: Double = 0
    var fraction: Double = 0
    var isNegative = false
    var hasDigits = false

    func finishNumber() {
      guard hasDigits else { return }
      numbers.append(CGFloat(isNegative ? -value : value) * scale)
      value = 0
      fraction = 0
      isNegative = false
      hasDigits = false
    }

    func finishCommand() {
      finishNumber()
      switch command {
      case UInt8(ascii: "M"):
        if numbers.count >= 2 { path.move(to: CGPoint(x: numbers[0], y: numbers[1])) }
      case UInt8(ascii: "L"):
        if numbers.count >= 2 { path.addLine(to: CGPoint(x: numbers[0], y: numbers[1])) }
      case UInt8(ascii: "C"):
        if numbers.count >= 6 {
          path.addCurve(to: CGPoint(x: numbers[4], y: numbers[5]),
                        control1: CGPoint(x: numbers[0], y: numbers[1]),
                        control2: CGPoint(x: numbers[2], y: numbers[3]))
        }
      case UInt8(ascii: "Z"):
        path.closeSubpath()
      default:
        break
      }
      numbers.removeAll(keepingCapacity: true)
    }

    for byte in text.utf8 {
      switch byte {
      case UInt8(ascii: "M"), UInt8(ascii: "L"), UInt8(ascii: "C"), UInt8(ascii: "Z"):
        finishCommand()
        command = byte
      case UInt8(ascii: "0")...UInt8(ascii: "9"):
        let digit = Double(byte - UInt8(ascii: "0"))
        if fraction > 0 {
          value += digit * fraction
          fraction /= 10
        } else {
          value = value * 10 + digit
        }
        hasDigits = true
      case UInt8(ascii: "."):
        fraction = 0.1
      case UInt8(ascii: "-"):
        finishNumber()
        isNegative = true
      default:
        finishNumber()
      }
    }
    finishCommand()
    return path
  }
}
