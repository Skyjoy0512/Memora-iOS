import SwiftUI

/// 最近削除した項目の、残りの日数。動かさない。
struct MemoraDaysRing: View {
  var remaining: Int
  /// Pass the app's own retention period. Never a number of its own.
  var total: Int
  var size: CGFloat = 26

  /// 残り3日からは注意の色。文字の色も合わせる。
  static func isUrgent(_ remaining: Int) -> Bool { remaining <= 3 }

  var body: some View {
    let fraction = total > 0 ? min(1, max(0, Double(remaining) / Double(total))) : 0
    ZStack {
      Circle().stroke(MemoraPalette.border, lineWidth: 2.4)
      Circle()
        .trim(from: 0, to: fraction)
        .stroke(Self.isUrgent(remaining) ? MemoraPalette.danger : MemoraPalette.textPrimary,
                style: StrokeStyle(lineWidth: 2.8, lineCap: .round))
        .rotationEffect(.degrees(-90))
    }
    .frame(width: size, height: size)
    .accessibilityHidden(true)
  }
}
